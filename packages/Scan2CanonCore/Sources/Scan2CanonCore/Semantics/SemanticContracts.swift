import Foundation

public struct SemanticRequest: Codable, Sendable {
    public let schemaVersion: Int
    public let asset: Asset
    public let selectedCategoryId: String?

    public init(asset: Asset, selectedCategoryId: String? = nil) {
        self.schemaVersion = 1
        self.asset = asset
        self.selectedCategoryId = selectedCategoryId
    }

    public func validate() throws {
        guard schemaVersion == 1 else { throw ContractError.unsupportedVersion }
        try asset.validate()
    }
}

public enum PoseStatus: String, Codable, Sendable {
    case proposed
    case upOnly = "up_only"
    case confirmed
    case unresolved
}

public struct CanonicalPose: Codable, Sendable {
    public let status: PoseStatus
    public let sourceToCanonical: RigidTransform?
    public let symmetry: String

    public init(status: PoseStatus, sourceToCanonical: RigidTransform?, symmetry: String) {
        self.status = status
        self.sourceToCanonical = sourceToCanonical
        self.symmetry = symmetry
    }
}

public struct SemanticLabel: Codable, Sendable {
    public let labelId: String
    public let text: String
    public let anchorCanonical: [Double]

    public init(labelId: String, text: String, anchorCanonical: [Double]) {
        self.labelId = labelId
        self.text = text
        self.anchorCanonical = anchorCanonical
    }
}

public struct SemanticResult: Codable, Sendable {
    public let schemaVersion: Int
    public let assetId: String
    public let assetRevision: String
    public let displayName: String
    public let categoryId: String
    public let ruleId: String
    public let ruleVersion: String
    public let producerVersion: String
    public let pose: CanonicalPose
    public let labels: [SemanticLabel]

    public init(
        assetId: String, assetRevision: String, displayName: String, categoryId: String,
        ruleId: String, ruleVersion: String, producerVersion: String,
        pose: CanonicalPose, labels: [SemanticLabel] = []
    ) {
        self.schemaVersion = 1
        self.assetId = assetId
        self.assetRevision = assetRevision
        self.displayName = displayName
        self.categoryId = categoryId
        self.ruleId = ruleId
        self.ruleVersion = ruleVersion
        self.producerVersion = producerVersion
        self.pose = pose
        self.labels = labels
    }

    /// Validate at the handoff boundary before accepting a result into the asset library.
    public func validate(for asset: Asset) throws {
        try asset.validate()
        guard schemaVersion == 1 else { throw ContractError.unsupportedVersion }
        guard assetId == asset.assetId, assetRevision == asset.revision else {
            throw ContractError.assetMismatch
        }
        let isUnresolved = pose.status == .unresolved
        guard isUnresolved == (pose.sourceToCanonical == nil) else {
            throw ContractError.invalidTransform
        }
        guard !isUnresolved || labels.isEmpty,
              Set(labels.map(\.labelId)).count == labels.count,
              labels.allSatisfy({
                  !$0.labelId.isEmpty && !$0.text.isEmpty &&
                  $0.anchorCanonical.count == 3 && $0.anchorCanonical.allSatisfy(\.isFinite)
              }) else { throw ContractError.invalidLabels }
    }
}

/// Member 2 supplies the implementation; transport is a later adapter decision.
public protocol SemanticService: Sendable {
    func analyze(_ request: SemanticRequest) async throws -> SemanticResult
}
