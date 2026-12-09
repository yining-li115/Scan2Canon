import Foundation

public struct ReconstructionResult: Sendable {
    public let asset: Asset
    /// Quality evidence must explicitly record missing surfaces and background residue.
    public let qualityReport: URL

    public init(asset: Asset, qualityReport: URL) {
        self.asset = asset
        self.qualityReport = qualityReport
    }
}

/// Member 1: reconstruction + foreground isolation, never invented surface completion.
public protocol ReconstructionService: Sendable {
    func reconstruct(
        _ capture: CaptureBundle,
        progress: @escaping @Sendable (Double) async -> Void
    ) async throws -> ReconstructionResult
    func cancel() async
}
