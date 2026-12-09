import Foundation

public struct TrackingReference: Codable, Sendable {
    public let assetId: String
    public let assetRevision: String
    public let resourceUri: String
    public let producerVersion: String
    /// Maps tracker reference coordinates to the mesh coordinates used by semantics.
    public let referenceToSource: RigidTransform

    public init(
        assetId: String, assetRevision: String, resourceUri: String,
        producerVersion: String, referenceToSource: RigidTransform
    ) {
        self.assetId = assetId
        self.assetRevision = assetRevision
        self.resourceUri = resourceUri
        self.producerVersion = producerVersion
        self.referenceToSource = referenceToSource
    }
}

public protocol TrackingReferenceBuilder: Sendable {
    func prepare(_ asset: Asset) async throws -> TrackingReference
}

public enum TrackingState: String, Sendable {
    case initializing, tracking, lost
}

public struct TrackingUpdate: Sendable {
    public let timestamp: TimeInterval
    public let state: TrackingState
    public let sourceToCamera: RigidTransform?

    public init(timestamp: TimeInterval, state: TrackingState, sourceToCamera: RigidTransform?) {
        self.timestamp = timestamp
        self.state = state
        // Never allow a stale pose to remain visible after tracking loss.
        self.sourceToCamera = state == .tracking ? sourceToCamera : nil
    }

    public var canDisplayOverlay: Bool { state == .tracking && sourceToCamera != nil }
}

/// Member 1: adapter owns native camera/session lifecycle. No Python in the frame loop.
@MainActor
public protocol TrackingService {
    func start(reference: TrackingReference) async throws
        -> AsyncThrowingStream<TrackingUpdate, Error>
    func stop()
}
