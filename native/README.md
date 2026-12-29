# RadioBridge Swift preview

This branch contains the native SwiftUI/AppKit implementation for version 0.3.0. Original Electron/TypeScript source remains available in this repository.

## Build and verify

Use macOS with Xcode command-line tools and Bun installed:

```sh
bun install --frozen-lockfile
bun native/build.ts
bun native/verify.ts
```

The builder produces the native application in a temporary build directory and DMG/ZIP previews under `native/artifacts`. Preview signing is ad hoc and unnotarized. Normal app runtime uses system frameworks; Bun is a build/test dependency. The deployment target is macOS13, and the preview distribution is Apple Silicon. Intel cross-compilation passed locally; Intel hardware and older-macOS runtime remain untested.

## Data and recovery

Quit the Electron app before normal adoption. Retain the original application and its data backup. Native stores use a separate versioned location; synthetic import, interrupted-write/restart and recovery checks were run. Actual private-data adoption and original permission prompts have not been tested. Original data formats and compatible recovery/export paths are preserved.

Verification tools use disposable synthetic roots and guarded fixture-only applications. Never point fixture tools at private stores or open a normal distributable for a synthetic GUI review. The original physical-HID smoke/probe commands are outside the synthetic verification path; do not use them as isolated fixture checks. Real output remains explicitly opt-in.

See [verification scope](VERIFICATION.md), [parity scope](PARITY.md) and the [source binding](PUBLIC-SOURCE.json). Machine-local audit records and private execution history are intentionally not part of this public branch.
