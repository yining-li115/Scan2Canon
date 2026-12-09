"""Regenerate the language-neutral JSON schemas from the semantic contracts."""

import json
from pathlib import Path

from pydantic import BaseModel
from scan2canon.contracts import SemanticRequest, SemanticResult


def main() -> None:
    directory = Path(__file__).resolve().parents[1] / "contracts"
    contracts: list[tuple[str, type[BaseModel]]] = [
        ("semantic-request", SemanticRequest),
        ("semantic-result", SemanticResult),
    ]
    for name, contract in contracts:
        schema = contract.model_json_schema()
        schema["$schema"] = "https://json-schema.org/draft/2020-12/schema"
        (directory / f"{name}.schema.json").write_text(
            json.dumps(schema, ensure_ascii=False, indent=2) + "\n"
        )


if __name__ == "__main__":
    main()
