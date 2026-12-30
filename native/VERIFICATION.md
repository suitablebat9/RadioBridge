# Verification

Build first with `bun run build`; then `bun run verify` runs: Bun process-tool tests, tooling typecheck, marked-native-clone negative guard, Swift tests, frozen compatibility replay, packaged synthetic system checks and package validation. This full integration command requires a logged-in macOS desktop; `bun run test` runs the Swift and process-tool suites separately. Logs and machine-local receipts are generated under ignored `native/evidence`. Results belong to the exact build under test, not to historical counts.

The system checks launch only explicit synthetic fixture mode and temporary stores; real adapter entry is prohibited there. They cover recovery interruptions/retry, writer exclusion, simulation/FRC preset/manual-save behavior and numeric/checkbox controls. Saved profiles are checked with the native schema; a live legacy parser is no longer present. Package checks validate signatures, identity, dependencies, checksums and containers.

The old paired Electron screenshot/geometry and performance harnesses are retired with the old application. No current source-comparison, performance or new rendered-appearance claim is made. Synthetic checks do not verify physical devices, actual event posting, private-profile adoption, robot compatibility, real permission prompts, menus, accessibility/display variants or runtime behavior on Intel/older macOS.
