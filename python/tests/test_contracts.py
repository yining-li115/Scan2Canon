import json
from pathlib import Path

import pytest
from pydantic import BaseModel, ValidationError
from scan2canon.contracts import SemanticRequest, SemanticResult
from scan2canon.runtime import CapabilityUnavailable, build_semantic_service

FIXTURES = Path(__file__).resolve().parents[2] / "contracts" / "fixtures"


def test_shared_handoff_fixtures() -> None:
    request = SemanticRequest.model_validate_json((FIXTURES / "semantic-request.json").read_text())
    result = SemanticResult.model_validate_json((FIXTURES / "semantic-result.json").read_text())
    assert result.asset_id == request.asset.asset_id
    assert result.asset_revision == request.asset.revision
    assert result.pose.status == "proposed"


@pytest.mark.parametrize("value", [2.0, -1.0, float("nan")])
def test_invalid_pose_is_rejected(value: float) -> None:
    payload = json.loads((FIXTURES / "semantic-result.json").read_text())
    payload["pose"]["source_to_canonical"][0][0] = value
    with pytest.raises(ValidationError):
        SemanticResult.model_validate(payload)


def test_unknown_contract_version_is_rejected() -> None:
    payload = json.loads((FIXTURES / "semantic-request.json").read_text())
    payload["schema_version"] = 2
    with pytest.raises(ValidationError):
        SemanticRequest.model_validate(payload)


def test_missing_adapter_fails_explicitly() -> None:
    with pytest.raises(CapabilityUnavailable, match="not implemented"):
        build_semantic_service()


def test_unresolved_pose_cannot_claim_a_transform() -> None:
    payload = json.loads((FIXTURES / "semantic-result.json").read_text())
    payload["pose"]["status"] = "unresolved"
    with pytest.raises(ValidationError):
        SemanticResult.model_validate(payload)
    payload["pose"]["source_to_canonical"] = None
    payload["labels"] = []
    assert SemanticResult.model_validate(payload).pose.status == "unresolved"


def test_published_schemas_match_contracts() -> None:
    contracts: list[tuple[str, type[BaseModel]]] = [
        ("semantic-request", SemanticRequest),
        ("semantic-result", SemanticResult),
    ]
    for name, contract in contracts:
        published = json.loads((FIXTURES.parent / f"{name}.schema.json").read_text())
        published.pop("$schema")
        assert published == contract.model_json_schema()
