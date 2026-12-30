# RadioBridge

RadioBridge 0.3.0 is a native SwiftUI/AppKit macOS application for inspecting USB radio inputs and mapping controls. The default FRC preview presents WPILib XboxController axes, buttons and POV; robot/Driver Station interoperability remains unverified.

## Build and run

Requires macOS 13 or later, Xcode command-line tools and Bun for build orchestration/icon generation.

```sh
bun install --frozen-lockfile
bun run build
bun start
```

The build produces an ad-hoc signed, unnotarized Apple Silicon app, ZIP and DMG under `native/artifacts`; `runtime.json` identifies the temporary app location. `bun run package` rebuilds these artifacts. `bun run test` runs Swift tests and Bun process-tool tests; `bun run verify` runs the full native verification suite after building and requires a logged-in macOS desktop for synthetic packaged-window checks.

Swift application code lives in `native/Sources`, Swift tests in `native/Tests`, icon source in `assets`. TypeScript is build/verification tooling only. The former Electron/React application is available through Git history.

See [data recovery and verification limits](native/README.md).
