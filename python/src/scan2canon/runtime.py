"""The only place to select concrete semantic adapters once they exist."""

from scan2canon.semantic.service import SemanticService


class CapabilityUnavailable(RuntimeError):
    """A required capability has not been installed or implemented."""


def build_semantic_service() -> SemanticService:
    raise CapabilityUnavailable("Semantic recognition and canonicalization are not implemented")
