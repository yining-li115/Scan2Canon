from typing import Protocol

from scan2canon.contracts import SemanticRequest, SemanticResult


class SemanticService(Protocol):
    """Boundary consumed by iOS; transport and model choice are deliberately undecided."""

    def analyze(self, request: SemanticRequest) -> SemanticResult:
        """Return a proposal or unresolved result; never imply user confirmation."""
        ...
