import Foundation

public enum ScanState: String, Codable, Sendable {
    case capturing, captured, reconstructing, ready, interrupted, failed
}

/// Capture/reconstruction status only. Ready never implies confirmed semantics or tracking.
public struct ScanRecord: Codable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let createdAt: Date
    public var state: ScanState
    public var captureComplete: Bool
    public var photoCount: Int
    public var asset: Asset?
    public var failure: String?
    public var activeRevision: String?
    public let producerVersion: String

    public init(id: String, name: String, producerVersion: String) {
        self.id = id
        self.name = name
        self.createdAt = Date()
        self.state = .capturing
        self.captureComplete = false
        self.photoCount = 0
        self.asset = nil
        self.failure = nil
        self.producerVersion = producerVersion
    }

    public var canRetryReconstruction: Bool {
        captureComplete && [.captured, .failed, .interrupted].contains(state)
    }
}
