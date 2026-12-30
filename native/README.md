# Native RadioBridge

The primary implementation is SwiftUI/AppKit 0.3.0; see the [root build commands](../README.md). Direct Swift tests: `swift test --package-path native --jobs 2`. Build/package: `bun native/build.ts`. Full verification after build: `bun native/verify.ts`.

## Data and safety

Native storage uses a separate `native-v1` directory. Legacy-format JSON import/export, interrupted adoption, backup preservation and writer exclusion remain implemented in RadioCore. Keep backups before importing existing configuration. Synthetic temporary stores verify recovery; private profiles have not been exercised. The app provides simulation and a read-only FRC preview. Actual keyboard/mouse posting, physical HID input, permission prompts and virtual-HID/Driver Station compatibility remain unverified.

The package is ad-hoc signed and unnotarized, targeting macOS 13 on Apple Silicon. Intel cross-compilation does not establish Intel hardware or older-macOS execution. No installer or release is published by these commands.

[Verification details](VERIFICATION.md) · [frozen compatibility cases](PARITY.md)
