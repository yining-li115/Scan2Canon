import Foundation

public struct RegisteredObject: Sendable {
    public let asset: Asset
    public let semantics: SemanticResult?
    public let trackingReference: TrackingReference?

    public init(asset: Asset, semantics: SemanticResult?, trackingReference: TrackingReference?) {
        self.asset = asset
        self.semantics = semantics
        self.trackingReference = trackingReference
    }

    /// Readiness is derived from matching artifacts, never a manually toggled success flag.
    public func validateForFullOverlay() throws {
        guard let semantics else { throw ContractError.unconfirmedSemantics }
        try semantics.validate(for: asset)
        guard semantics.pose.status == .confirmed else {
            throw ContractError.unconfirmedSemantics
        }
        guard let trackingReference else { throw ContractError.missingTrackingReference }
        guard trackingReference.assetId == asset.assetId,
              trackingReference.assetRevision == asset.revision else {
            throw ContractError.assetMismatch
        }
    }
}
