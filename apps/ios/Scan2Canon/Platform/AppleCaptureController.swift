import AVFoundation
import Observation
import RealityKit
import SwiftUI
import Scan2CanonCore
import Scan2CanonStorage

enum ScanError: Error, LocalizedError {
    case unsupported, cameraPermission, captureIncomplete, reconstructionIncomplete, alreadyRunning

    var errorDescription: String? {
        switch self {
        case .unsupported: "当前设备不支持原生物体采集或重建。请使用支持的真机；模拟器只能查看界面。"
        case .cameraPermission: "需要相机权限。请在系统设置中允许 Scan2Canon 使用相机。"
        case .captureIncomplete: "采集没有完整结束，照片已保留。请重新扫描。"
        case .reconstructionIncomplete: "重建没有输出完整模型。照片已保留，可以重试。"
        case .alreadyRunning: "已有扫描正在进行。"
        }
    }
}

@MainActor @Observable
final class AppleCaptureController: CaptureService {
    private(set) var session: ObjectCaptureSession?
    private(set) var state: ObjectCaptureSession.CaptureState = .initializing
    private(set) var shots = 0
    private(set) var maximumShots = 0
    private(set) var canRequestShot = false
    private(set) var completedPass = false
    private(set) var passGuide = ScanPassGuide()
    private(set) var feedback: Set<ObjectCaptureSession.Feedback> = []
    private(set) var activeCaptureId: String?
    private let store: LocalScanStore

    init(store: LocalScanStore) { self.store = store }

    static var isSupported: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        ObjectCaptureSession.isSupported && PhotogrammetrySession.isSupported
        #endif
    }

    func capture() async throws -> CaptureBundle {
        guard Self.isSupported else { throw ScanError.unsupported }
        guard session == nil else { throw ScanError.alreadyRunning }
        let allowed = await AVCaptureDevice.requestAccess(for: .video)
        try Task.checkCancellation()
        guard allowed else { throw ScanError.cameraPermission }
        activeCaptureId = nil
        let bundle = try await store.createCapture(
            name: "物体 \(Date().formatted(date: .abbreviated, time: .shortened))",
            producerVersion: "Scan2Canon 0.1.0 / ObjectCaptureSession / \(ProcessInfo.processInfo.operatingSystemVersionString)"
        )
        activeCaptureId = bundle.captureId
        shots = 0
        passGuide = ScanPassGuide()
        completedPass = false
        feedback = []
        let native = ObjectCaptureSession()
        session = native
        maximumShots = native.maximumNumberOfInputImages
        canRequestShot = false
        var config = ObjectCaptureSession.Configuration()
        config.checkpointDirectory = bundle.directory.appendingPathComponent("Checkpoints")
        native.start(imagesDirectory: bundle.directory.appendingPathComponent("Images"), configuration: config)
        state = native.state
        let observations = [
            Task { for await value in native.numberOfShotsTakenUpdates { self.shots = value } },
            Task {
                for await _ in native.userCompletedScanPassUpdates {
                    self.completedPass = native.userCompletedScanPass
                }
            },
            Task { for await value in native.feedbackUpdates { self.feedback = value } },
            Task { for await value in native.canRequestImageCaptureUpdates { self.canRequestShot = value } }
        ]
        defer {
            observations.forEach { $0.cancel() }
            session = nil // Release camera/AR resources before starting reconstruction.
        }
        do {
            if case .failed(let error) = native.state { throw error }
            for await update in native.stateUpdates {
                try Task.checkCancellation()
                state = update
                switch update {
                case .completed:
                    shots = native.numberOfShotsTaken
                    try await store.finishCapture(id: bundle.captureId, photoCount: shots)
                    return bundle
                case .failed(let error): throw error
                default: break
                }
            }
            throw CancellationError()
        } catch {
            native.cancel()
            do {
                try await store.markFailure(
                    id: bundle.captureId, message: error.localizedDescription,
                    interrupted: error is CancellationError
                )
            } catch let storageError { throw storageError }
            throw error
        }
    }

    func detect() {
        guard let session, session.state == .ready else { return }
        _ = session.startDetecting()
    }

    func startCapturing() {
        guard let session, session.state == .detecting else { return }
        session.startCapturing()
    }

    func resetDetection() { _ = session?.resetDetection() }
    var passAction: ScanPassGuide.Action {
        passGuide.action(completed: completedPass, shots: shots, limit: maximumShots)
    }

    func anotherPass() {
        guard let session, session.state == .capturing,
              passGuide.advance(completed: session.userCompletedScanPass,
                                shots: session.numberOfShotsTaken, limit: maximumShots) else { return }
        completedPass = false
        session.beginNewScanPass()
    }

    func requestShot() {
        guard let session, session.state == .capturing, session.canRequestImageCapture else { return }
        session.requestImageCapture()
    }

    func finish() {
        guard let session, session.state == .capturing,
              passGuide.action(completed: session.userCompletedScanPass,
                               shots: session.numberOfShotsTaken, limit: maximumShots) == .finish else { return }
        session.finish()
    }

    func cancel() { session?.cancel() }
    func pause() { session?.pause() }
    func resume() { if session?.isPaused == true { session?.resume() } }

    var feedbackText: String {
        let messages: [(ObjectCaptureSession.Feedback, String)] = [
            (.environmentTooDark, "环境太暗，请增加光照。"),
            (.environmentLowLight, "光线不足，请尽量使用均匀明亮的光照。"),
            (.movingTooFast, "请放慢移动速度。"),
            (.objectTooClose, "距离太近，请稍微后退。"),
            (.objectTooFar, "距离太远，请靠近一点。"),
            (.outOfFieldOfView, "请让整个物体留在画面中。"),
            (.objectNotDetected, "尚未检测到物体，请调整距离和取景。")
        ]
        return messages.first(where: { feedback.contains($0.0) })?.1
            ?? "保持物体静止，缓慢绕物体移动手机。"
    }
}
