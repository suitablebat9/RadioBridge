# Frozen legacy compatibility regression

`Fixtures/legacy-parity.json` preserves 785 synthetic input/expected-output pairs captured from the former TypeScript engine before its removal: 700 evaluations and 85 parser cases. Provenance records the source commit and SHA256 of each original oracle file. Fixtures contain synthetic data only.

`bun native/parity.ts` replays the entire set through the built Swift RadioProbe and checks normalized values, deduplicated key/button outputs, mouse/gamepad axes, FRC indices/ranges/buttons/POV, report bytes and parser acceptance/stripping. Numeric tolerance is 1e-10. This is a frozen golden regression, not a live cross-language comparison; no removed implementation is retained in the runner. Swift unit tests additionally exercise mapping, safety, storage and UI-control contracts.

Physical HID/output and Driver Station interoperability are not established by these fixtures.
