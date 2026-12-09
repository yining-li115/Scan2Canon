import Foundation

/// A specific physical instance and an immutable mesh revision, not a category template.
public struct Asset: Codable, Sendable {
    public let assetId: String
    public let revision: String
    public let meshUri: String
    public let textureUris: [String]
    public let evidenceUris: [String]
    public let metersPerUnit: Double?

    public init(
        assetId: String, revision: String, meshUri: String,
        textureUris: [String] = [], evidenceUris: [String] = [], metersPerUnit: Double? = nil
    ) {
        self.assetId = assetId
        self.revision = revision
        self.meshUri = meshUri
        self.textureUris = textureUris
        self.evidenceUris = evidenceUris
        self.metersPerUnit = metersPerUnit
    }

    public func validate() throws {
        guard [assetId, revision, meshUri].allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }),
              metersPerUnit.map({ $0.isFinite && $0 > 0 }) ?? true else {
            throw ContractError.invalidAsset
        }
    }
}

public enum ContractError: Error, Equatable {
    case unsupportedVersion
    case assetMismatch
    case invalidTransform
    case invalidLabels
    case unconfirmedSemantics
    case missingTrackingReference
    case invalidAsset
}

/// Shared JSON uses snake_case. The fixtures in /contracts are consumed by both languages.
public enum ContractJSON {
    public static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }

    public static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}
