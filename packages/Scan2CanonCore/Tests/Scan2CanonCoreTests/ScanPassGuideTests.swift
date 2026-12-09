import XCTest
@testable import Scan2CanonCore

final class ScanPassGuideTests: XCTestCase {
    func testThreeCompletedPassesFinishWithoutAFourthPass() {
        var guide = ScanPassGuide()
        XCTAssertEqual(guide.height, .normal)
        XCTAssertTrue(guide.advance(completed: true, shots: 30, limit: 300))
        XCTAssertEqual(guide.height, .high)
        XCTAssertTrue(guide.advance(completed: true, shots: 60, limit: 300))
        XCTAssertEqual(guide.height, .low)
        XCTAssertEqual(guide.action(completed: true, shots: 90, limit: 300), .finish)
        XCTAssertFalse(guide.advance(completed: true, shots: 90, limit: 300))
    }

    func testIncompleteAndStaleCompletionCannotSkipAHeight() {
        var guide = ScanPassGuide()
        XCTAssertFalse(guide.advance(completed: true, shots: 0, limit: 300))
        XCTAssertFalse(guide.advance(completed: false, shots: 10, limit: 300))
        XCTAssertTrue(guide.advance(completed: true, shots: 30, limit: 300))
        XCTAssertFalse(guide.advance(completed: true, shots: 30, limit: 300))
        XCTAssertFalse(guide.advance(completed: false, shots: 35, limit: 300))
        XCTAssertEqual(guide.height, .high)
    }

    func testPhotoLimitAllowsEarlyFinishWithoutPretendingThreePassesCompleted() {
        var guide = ScanPassGuide()
        XCTAssertEqual(guide.action(completed: false, shots: 300, limit: 300), .finish)
        XCTAssertFalse(guide.advance(completed: true, shots: 300, limit: 300))
        XCTAssertEqual(guide.height, .normal)
        XCTAssertEqual(guide.action(completed: false, shots: 1, limit: 0), .wait)
        XCTAssertEqual(ScanPassGuide().height, .normal)
    }
}
