# Project boundaries

- Build two features: scan/register a rigid instance; track that registered instance with attached axes and labels.
- Keep scope, module ownership and handoff contracts in `docs/architecture.md` and `contracts/`.
- Do not add a service, workflow framework, model SDK or GPU dependency without an implemented use case.
- Domain contracts depend on neither persistence nor Apple/model SDKs. Validate external data at the boundary.
- Select iOS implementations only in `AppRuntime`; Python implementations only in `runtime.py`. No import-time initialization.
- Keep views thin. Native camera/tracking/rendering stays in iOS; semantic inference stays behind `SemanticService`.
- Missing capabilities fail explicitly. Never fabricate geometry, labels, measurements or successful tracking.
- Preserve raw captures and completed artifacts during normal operation. Bind results to immutable asset revisions and record producer/rule versions.
- Proposed and up-only directions are not a confirmed full canonical frame.
- Canonical coordinates are right-handed, +Y up, +Z reference front when established. Render labeled X/Y/Z using the actual pose and camera: X red, Y green, Z blue. Keep overlays separate from inference images.
- Use `uv.lock`; run Ruff, mypy, relevant pytest and Swift tests. Build the iOS app after changes to its sources or project.
- Test cross-module behavior, revision mismatches, tracking loss/recovery and failure paths rather than implementation details.
- Never include generator signatures, attribution footers or co-author trailers. Do not commit or push unless explicitly requested.
