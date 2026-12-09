import Foundation

public struct CaptureBundle: Sendable {
    public let captureId: String
    public let directory: URL
    public let manifest: URL

    public init(captureId: String, directory: URL, manifest: URL) {
        self.captureId = captureId
        self.directory = directory
        self.manifest = manifest
    }
}

/// Member 1: native guided acquisition. Retain the original capture on failure/cancel.
@MainActor
public protocol CaptureService {
    func capture() async throws -> CaptureBundle
    func cancel()
}
