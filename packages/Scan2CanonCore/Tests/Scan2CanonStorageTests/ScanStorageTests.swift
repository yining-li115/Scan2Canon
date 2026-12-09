import Foundation
import XCTest
import Scan2CanonCore
@testable import Scan2CanonStorage

final class ScanStorageTests: XCTestCase, @unchecked Sendable {
    private func temporaryRoot() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func testSavedModelSurvivesReopeningAndUsesRelativePaths() async throws {
        let root = try temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = LocalScanStore(root: root)
        let capture = try await store.createCapture(name: "Test only", producerVersion: "test")
        try await store.finishCapture(id: capture.captureId, photoCount: 30)
        let attempt = try await store.beginReconstruction(id: capture.captureId)
        // Storage fixture only; not a reconstructed model or a test of USDZ validity.
        try Data("storage fixture".utf8).write(to: attempt.modelURL)
        let output = try await store.finishReconstruction(attempt, report: Data("{}".utf8))
        XCTAssertFalse(output.asset.meshUri.hasPrefix("/"))
        XCTAssertNil(output.asset.metersPerUnit)
        let reopened = LocalScanStore(root: root)
        let records = try await reopened.list()
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records[0].state, .ready)
        let url = try await reopened.modelURL(id: capture.captureId)
        XCTAssertEqual(try Data(contentsOf: url), Data("storage fixture".utf8))
    }

    func testFailureAndRetryPreservePhotosAndPreviousAttempt() async throws {
        let root = try temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = LocalScanStore(root: root)
        let capture = try await store.createCapture(name: "Test", producerVersion: "test")
        let photo = capture.directory.appendingPathComponent("Images/original.heic")
        try Data("raw capture fixture".utf8).write(to: photo)
        try await store.finishCapture(id: capture.captureId, photoCount: 30)
        let first = try await store.beginReconstruction(id: capture.captureId)
        try Data("partial output".utf8).write(to: first.modelURL)
        try await store.markFailure(id: capture.captureId, message: "cancelled", interrupted: true)
        let record = try await store.record(id: capture.captureId)
        XCTAssertTrue(record.canRetryReconstruction)
        let second = try await store.beginReconstruction(id: capture.captureId)
        XCTAssertNotEqual(first.modelURL, second.modelURL)
        XCTAssertEqual(try Data(contentsOf: photo), Data("raw capture fixture".utf8))
        XCTAssertTrue(FileManager.default.fileExists(atPath: first.modelURL.path))
        do {
            _ = try await store.finishReconstruction(first, report: Data())
            XCTFail("Stale attempt must not complete the current reconstruction")
        } catch { XCTAssertTrue(error is ScanStoreError) }
    }

    func testMissingOutputCannotBecomeReady() async throws {
        let root = try temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = LocalScanStore(root: root)
        let capture = try await store.createCapture(name: "Test", producerVersion: "test")
        try await store.finishCapture(id: capture.captureId, photoCount: 30)
        let attempt = try await store.beginReconstruction(id: capture.captureId)
        do {
            _ = try await store.finishReconstruction(attempt, report: Data())
            XCTFail("Missing model must not be accepted")
        } catch { XCTAssertTrue(error is ScanStoreError) }
        let record = try await store.record(id: capture.captureId)
        XCTAssertNotEqual(record.state, .ready)
        XCTAssertNil(record.asset)
    }

    func testRelaunchRecoversInterruptedProcessingButNotIncompleteCapture() async throws {
        let root = try temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = LocalScanStore(root: root)
        let unfinished = try await store.createCapture(name: "Incomplete", producerVersion: "test")
        let complete = try await store.createCapture(name: "Complete", producerVersion: "test")
        try await store.finishCapture(id: complete.captureId, photoCount: 30)
        _ = try await store.beginReconstruction(id: complete.captureId)
        let reopened = LocalScanStore(root: root)
        try await reopened.recoverInterruptedScans()
        let first = try await reopened.record(id: unfinished.captureId)
        let second = try await reopened.record(id: complete.captureId)
        XCTAssertEqual(first.state, .interrupted)
        XCTAssertFalse(first.canRetryReconstruction)
        XCTAssertEqual(second.state, .interrupted)
        XCTAssertTrue(second.canRetryReconstruction)
    }

    func testInvalidIdentifierAndCorruptRecordAreReported() async throws {
        let root = try temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = LocalScanStore(root: root)
        do {
            _ = try await store.record(id: "../outside")
            XCTFail("Traversal must fail")
        } catch { XCTAssertTrue(error is ScanStoreError) }
        let capture = try await store.createCapture(name: "Test", producerVersion: "test")
        try Data("broken json".utf8).write(to: capture.manifest)
        do {
            _ = try await store.list()
            XCTFail("Corrupt records must not disappear silently")
        } catch { XCTAssertTrue(error is ScanStoreError) }
    }

    func testCoverUsesCapturePhotoAndIgnoresMetadata() async throws {
        let root = try temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = LocalScanStore(root: root)
        let capture = try await store.createCapture(name: "Test", producerVersion: "test")
        let empty = try await store.coverPhotoURL(id: capture.captureId)
        XCTAssertNil(empty)
        let image = capture.directory.appendingPathComponent("Images/001.HEIC")
        try Data("fixture only".utf8).write(to: image)
        try Data("{}".utf8).write(to: capture.directory.appendingPathComponent("Images/000.json"))
        let cover = try await store.coverPhotoURL(id: capture.captureId)
        XCTAssertEqual(cover?.resolvingSymlinksInPath(), image.resolvingSymlinksInPath())
    }
}
