"""Versioned iOS ↔ semantic contracts; no model, database or HTTP dependencies.

Matrices are row-major, act on column vectors, and preserve the source asset's units.
source_to_canonical maps mesh coordinates to the right-handed canonical frame.
"""

from __future__ import annotations

from enum import StrEnum
from math import isclose
from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, Field, model_validator

Identifier = Annotated[str, Field(min_length=1, pattern=r".*\S.*")]
Vector3 = tuple[float, float, float]
Row4 = tuple[float, float, float, float]
Matrix4 = tuple[Row4, Row4, Row4, Row4]


class Contract(BaseModel):
    model_config = ConfigDict(extra="forbid", frozen=True, allow_inf_nan=False)


class Asset(Contract):
    asset_id: Identifier
    revision: Identifier
    mesh_uri: Identifier
    texture_uris: tuple[str, ...] = ()
    evidence_uris: tuple[str, ...] = ()
    meters_per_unit: Annotated[float, Field(gt=0)] | None = None


class SemanticRequest(Contract):
    schema_version: Literal[1] = 1
    asset: Asset
    # None means recognition/category confirmation is still required.
    selected_category_id: Identifier | None = None


class PoseStatus(StrEnum):
    PROPOSED = "proposed"
    UP_ONLY = "up_only"
    CONFIRMED = "confirmed"
    UNRESOLVED = "unresolved"


class Pose(Contract):
    status: PoseStatus
    source_to_canonical: Matrix4 | None = None
    symmetry: Identifier

    @model_validator(mode="after")
    def validate_transform(self) -> Pose:
        matrix = self.source_to_canonical
        if self.status == PoseStatus.UNRESOLVED:
            if matrix is not None:
                raise ValueError("An unresolved pose must not supply a transform")
            return self
        if matrix is None:
            raise ValueError("A resolved or proposed pose requires a transform")
        if any(
            not isclose(a, b, abs_tol=1e-6) for a, b in zip(matrix[3], (0, 0, 0, 1), strict=True)
        ):
            raise ValueError("Invalid homogeneous transform")
        r = [row[:3] for row in matrix[:3]]
        for i in range(3):
            for j in range(3):
                dot = sum(r[i][k] * r[j][k] for k in range(3))
                if not isclose(dot, float(i == j), abs_tol=1e-5):
                    raise ValueError("Rotation must be orthonormal; scale stays in the asset")
        determinant = (
            r[0][0] * (r[1][1] * r[2][2] - r[1][2] * r[2][1])
            - r[0][1] * (r[1][0] * r[2][2] - r[1][2] * r[2][0])
            + r[0][2] * (r[1][0] * r[2][1] - r[1][1] * r[2][0])
        )
        if not isclose(determinant, 1, abs_tol=1e-5):
            raise ValueError("Rotation must preserve handedness")
        return self


class Label(Contract):
    label_id: Identifier
    text: Identifier
    anchor_canonical: Vector3


class SemanticResult(Contract):
    schema_version: Literal[1] = 1
    asset_id: Identifier
    asset_revision: Identifier
    display_name: Identifier
    category_id: Identifier
    rule_id: Identifier
    rule_version: Identifier
    producer_version: Identifier
    pose: Pose
    labels: tuple[Label, ...] = ()

    @model_validator(mode="after")
    def validate_labels(self) -> SemanticResult:
        if self.pose.source_to_canonical is None and self.labels:
            raise ValueError("Canonical label anchors require a canonical transform")
        ids = [label.label_id for label in self.labels]
        if len(set(ids)) != len(ids):
            raise ValueError("Label IDs must be unique")
        return self
