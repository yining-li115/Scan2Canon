import Foundation
import Observation
import UIKit
import Scan2CanonCore
import Scan2CanonStorage

enum ScanPhase { case preparing, capturing, reconstructing, saved, failed }

@MainActor @Observable
final class ScanCoordinator {
    let capture: AppleCaptureController
    private let reconstruction: any ReconstructionService
    let store: LocalScanStore
    private(set) var records: [ScanRecord] = []
    private(set) var phase: ScanPhase = .preparing
    private(set) var progress = 0.0
    private(set) var message: String?
    private(set) var savedRecord: ScanRecord?
    private(set) var busy = false
    var showingFlow = false
    var libraryError: String?
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var loaded = false

    init(capture: AppleCaptureController, reconstruction: any ReconstructionService, store: LocalScanStore) {
        self.capture = capture
        self.reconstruction = reconstruction
        self.store = store
    }

    func loadLibrary() async {
        do {
            if !loaded {
                try await store.recoverInterruptedScans()
                loaded = true
            }
            records = try await store.list()
            libraryError = nil
        } catch { libraryError = error.localizedDescription }
    }

    func start() { run(existingCaptureId: nil) }
    func retry(_ record: ScanRecord) { run(existingCaptureId: record.id) }

    private func run(existingCaptureId: String?) {
        guard !busy else { return }
        busy = true
        UIApplication.shared.isIdleTimerDisabled = true
        phase = .preparing
        message = nil
        savedRecord = nil
        progress = 0
        showingFlow = true
        task = Task {
            defer {
                busy = false
                task = nil
                UIApplication.shared.isIdleTimerDisabled = false
            }
            do {
                let bundle: CaptureBundle
                if let existingCaptureId {
                    bundle = try await store.captureBundle(id: existingCaptureId)
                } else {
                    phase = .capturing
                    bundle = try await capture.capture()
                }
                try Task.checkCancellation()
                phase = .reconstructing
                _ = try await reconstruction.reconstruct(bundle) { [weak self] value in
                    await self?.updateProgress(value)
                }
                savedRecord = try await store.record(id: bundle.captureId)
                phase = .saved
            } catch {
                phase = .failed
                message = error is CancellationError
                    ? "处理已停止，已有采集资料仍保存在手机中。已完成采集的物体可以重试重建。"
                    : error.localizedDescription
            }
            await loadLibrary()
        }
    }

    private func updateProgress(_ value: Double) { progress = min(1, max(0, value)) }

    func cancel() {
        task?.cancel()
        capture.cancel()
        Task { await reconstruction.cancel() }
    }

    func enteredBackground() {
        switch phase {
        case .capturing: capture.pause()
        case .reconstructing: cancel()
        default: break
        }
    }

    func becameActive() { if phase == .capturing { capture.resume() } }
}
