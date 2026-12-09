import Foundation
import XCTest
@testable import Scan2CanonCore

final class BoundaryTests: XCTestCase {
    private var fixtures: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("contracts/fixtures")
    }

    private func request() throws -> SemanticRequest {
        try ContractJSON.decoder().decode(
            SemanticRequest.self,
            from: Data(contentsOf: fixtures.appendingPathComponent("semantic-request.json"))
        )
    }

    private func result(overrides: [String: Any] = [:]) throws -> SemanticResult {
        let data = try Data(contentsOf: fixtures.appendingPathComponent("semantic-result.json"))
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.merge(overrides) { _, value in value }
        return try ContractJSON.decoder().decode(
            SemanticResult.self, from: JSONSerialization.data(withJSONObject: object)
        )
    }

    func testSharedContractRoundTrip() throws {
        let asset = try request().asset
        let semantics = try result()
        try semantics.validate(for: asset)
        let encoded = try ContractJSON.encoder().encode(semantics)
        let decoded = try ContractJSON.decoder().decode(SemanticResult.self, from: encoded)
        try decoded.validate(for: asset)
        XCTAssertEqual(decoded.pose.status, .proposed)
    }

    func testWrongModelRevisionIsRejected() throws {
        let asset = try request().asset
        let semantics = try result(overrides: ["asset_revision": "different-mesh"])
        XCTAssertThrowsError(try semantics.validate(for: asset)) {
            XCTAssertEqual($0 as? ContractError, .assetMismatch)
        }
    }

    func testUnknownVersionIsRejected() throws {
        let asset = try request().asset
        let semantics = try result(overrides: ["schema_version": 2])
        XCTAssertThrowsError(try semantics.validate(for: asset)) {
            XCTAssertEqual($0 as? ContractError, .unsupportedVersion)
        }
    }

    func testProposalDoesNotBecomeReadyForFullOverlay() throws {
        let object = RegisteredObject(
            asset: try request().asset, semantics: try result(), trackingReference: nil
        )
        XCTAssertThrowsError(try object.validateForFullOverlay()) {
            XCTAssertEqual($0 as? ContractError, .unconfirmedSemantics)
        }
    }

    func testLostTrackingHidesStalePoseAndRecoveryRestoresIt() throws {
        let pose = try XCTUnwrap(result().pose.sourceToCanonical)
        let lost = TrackingUpdate(timestamp: 1, state: .lost, sourceToCamera: pose)
        XCTAssertNil(lost.sourceToCamera)
        XCTAssertFalse(lost.canDisplayOverlay)
        let recovered = TrackingUpdate(timestamp: 2, state: .tracking, sourceToCamera: pose)
        XCTAssertTrue(recovered.canDisplayOverlay)
    }

    func testScaleAndReflectionCannotBePassedAsRigidPose() {
        for value in [2.0, -1.0, Double.nan] {
            XCTAssertThrowsError(try RigidTransform(rows: [
                [value, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]
            ]))
        }
    }

    func testConfirmedResultStillNeedsMatchingTrackingReference() throws {
        let asset = try request().asset
        let proposal = try result()
        let transform = try XCTUnwrap(proposal.pose.sourceToCanonical)
        let confirmed = SemanticResult(
            assetId: asset.assetId, assetRevision: asset.revision,
            displayName: proposal.displayName, categoryId: proposal.categoryId,
            ruleId: proposal.ruleId, ruleVersion: proposal.ruleVersion,
            producerVersion: proposal.producerVersion,
            pose: CanonicalPose(status: .confirmed, sourceToCanonical: transform, symmetry: "none")
        )
        let missing = RegisteredObject(asset: asset, semantics: confirmed, trackingReference: nil)
        XCTAssertThrowsError(try missing.validateForFullOverlay()) {
            XCTAssertEqual($0 as? ContractError, .missingTrackingReference)
        }
        for revision in ["different-mesh", asset.revision] {
            let reference = TrackingReference(
                assetId: asset.assetId, assetRevision: revision, resourceUri: "fixture-only/reference",
                producerVersion: "test", referenceToSource: transform
            )
            let object = RegisteredObject(asset: asset, semantics: confirmed, trackingReference: reference)
            if revision == asset.revision {
                XCTAssertNoThrow(try object.validateForFullOverlay())
            } else {
                XCTAssertThrowsError(try object.validateForFullOverlay()) {
                    XCTAssertEqual($0 as? ContractError, .assetMismatch)
                }
            }
        }
    }
}
