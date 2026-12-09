import Foundation
import RealityKit
import Scan2CanonCore
import Scan2CanonStorage

@MainActor
final class AppleReconstructionService: ReconstructionService {
    private let store: LocalScanStore
    private var session: PhotogrammetrySession?

    init(store: LocalScanStore) { self.store = store }

    func reconstruct(
        _ capture: CaptureBundle, progress: @escaping @Sendable (Double) async -> Void
    ) async throws -> ReconstructionResult {
        guard PhotogrammetrySession.isSupported else { throw ScanError.unsupported }
        guard session == nil else { throw ScanError.alreadyRunning }
        let attempt = try await store.beginReconstruction(id: capture.captureId)
        var warnings: [String] = []
        defer { session = nil }
        do {
            try Task.checkCancellation()
            var config = PhotogrammetrySession.Configuration()
            config.checkpointDirectory = capture.directory.appendingPathComponent("Checkpoints")
            config.isObjectMaskingEnabled = true
            config.ignoreBoundingBox = false
            let native = try PhotogrammetrySession(
                input: capture.directory.appendingPathComponent("Images"), configuration: config
            )
            session = native
            let request = PhotogrammetrySession.Request.modelFile(url: attempt.modelURL, detail: .reduced)
            try native.process(requests: [request])
            var modelProduced = false
            for try await output in native.outputs {
                try Task.checkCancellation()
                switch output {
                case .requestProgress(_, let value): await progress(value)
                case .requestError(_, let error): throw error
                case .requestComplete(_, let result):
                    if case .modelFile(let url) = result, url == attempt.modelURL { modelProduced = true }
                case .processingComplete:
                    guard modelProduced else { throw ScanError.reconstructionIncomplete }
                    try Task.checkCancellation()
                    let report = ReconstructionReport(
                        producer: "PhotogrammetrySession / \(ProcessInfo.processInfo.operatingSystemVersionString)",
                        warnings: warnings
                    )
                    return try await store.finishReconstruction(attempt, report: JSONEncoder().encode(report))
                case .processingCancelled: throw CancellationError()
                case .invalidSample(let id, let reason): warnings.append("invalidSample \(id): \(reason)")
                case .skippedSample(let id): warnings.append("skippedSample \(id)")
                case .automaticDownsampling: warnings.append("automaticDownsampling")
                case .stitchingIncomplete: warnings.append("stitchingIncomplete")
                default: break
                }
            }
            throw ScanError.reconstructionIncomplete
        } catch {
            session?.cancel()
            try await store.markFailure(
                id: capture.captureId, message: error.localizedDescription,
                interrupted: error is CancellationError
            )
            throw error
        }
    }

    func cancel() async { session?.cancel() }
}

private struct ReconstructionReport: Encodable {
    let producer: String
    let warnings: [String]
    let objectMaskingRequested = true
    let detail = "reduced"
    let backgroundRemovalVerified = false
    let bottomCoverageVerified = false
    let metricAccuracyVerified = false
    let canonicalPoseEstablished = false
}
