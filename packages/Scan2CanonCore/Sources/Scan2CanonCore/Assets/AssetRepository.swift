import Foundation

/// Member 1 owns persistence. Local storage comes first; no server is assumed.
/// Implementations must preserve capture files and reject inconsistent artifact revisions.
public protocol AssetRepository: Sendable {
    func list() async throws -> [RegisteredObject]
    func load(assetId: String) async throws -> RegisteredObject?
    func save(_ object: RegisteredObject) async throws
}
