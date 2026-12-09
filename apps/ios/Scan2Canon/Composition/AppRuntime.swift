import Scan2CanonCore
import Scan2CanonStorage
import Foundation

/// The only iOS composition root. Implementations are selected here, never on import.
@MainActor
struct AppRuntime {
    let registration: ScanCoordinator
    let assets: (any AssetRepository)?
    let capture: (any CaptureService)?
    let reconstruction: (any ReconstructionService)?
    let semantics: (any SemanticService)?
    let referenceBuilder: (any TrackingReferenceBuilder)?
    let tracking: (any TrackingService)?

    static func make() -> AppRuntime {
        let store = LocalScanStore(root: URL.documentsDirectory.appendingPathComponent("Scans"))
        let capture = AppleCaptureController(store: store)
        let reconstruction = AppleReconstructionService(store: store)
        let registration = ScanCoordinator(capture: capture, reconstruction: reconstruction, store: store)
        return AppRuntime(
            registration: registration,
            assets: nil, capture: capture, reconstruction: reconstruction, semantics: nil,
            referenceBuilder: nil, tracking: nil
        )
    }
}
