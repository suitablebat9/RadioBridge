# RadioBridge Swift migration

This migration branch includes the native SwiftUI/AppKit 0.3.0 preview. See the [native build and recovery guide](native/README.md) and [verification limits](native/VERIFICATION.md). The implementation and test bytes match the tested local Swift snapshot; private workstation audit records are excluded.

The preserved Electron project documentation follows. Its existing release/download links refer to the original Electron distribution.

---

# RadioBridge

A local macOS desktop app for inspecting RadioMaster USB joystick inputs as Xbox-style controls, including a read-only FRC/WPILib translation preview.

## FRC preview

The default FRC preview shows the proposed values for WPILib `XboxController`: axes 0/1/2/3/4/5 map to left X/left Y/left trigger/right trigger/right X/right Y. Sticks use -1 to 1, triggers use 0 to 1, buttons use indices 1 through 10, and POV uses clockwise degrees from up or -1 when released.

Select your radio and choose **Use FRC Xbox preset**, then change source assignments to match your controls. The first four radio axes are initially assigned to the two sticks, the next two to triggers, and up to ten buttons to Xbox buttons. Your radio model determines the physical channel assignments. This preview requires neither Accessibility permission nor virtual HID creation.

The preview does not send inputs to Driver Station or the robot. Keeping existing robot code unchanged requires matching the actual Driver Station USB slot, input indices, ranges and directions. That end-to-end compatibility has not been verified with a team's robot code. No robot code is included or changed here. See the [WPILib XboxController contract](https://github.wpilib.org/allwpilib/docs/release/java/edu/wpi/first/wpilibj/XboxController.html).

## Run from source

Requires Apple Silicon macOS, Bun and a RadioMaster in USB Joystick (HID) mode.

```sh
bun install
bun run dev
```

## Build and verify

```sh
bun run typecheck
bun test tests
bun run native:probe
bun run smoke
bun run package
bun scripts/verify-package.ts
```

The archive includes the Bun runtime. No development tools are needed to use the packaged app.

## Use

1. Connect a data-capable USB cable to the radio's data port and select USB Joystick (HID).
2. Select the device. Live inputs show the HID axes and buttons exposed by the radio model.
3. Use a preset or add mappings. Learn assigns a mapping by detecting a moved channel. Radio channel order is model-dependent; presets are starting configurations.
4. Set dead zones, inversion, response curves and activation thresholds. To calibrate, add mappings, choose Calibrate, sweep each mapped axis through its range, then return to its desired center and finish. Triggers can be used without centered calibration.
5. Save the profile. Import and export use JSON with strict validation. Loading never activates output.
6. Grant Accessibility in Setup & compatibility, then Start output. Output targets the currently focused app. Stop releases held keys and mouse buttons. The emergency shortcut is Command–Shift–Escape.

Simulation emits no system events. Editing configuration, changing mode, disconnecting, loss of the main-process heartbeat, stopping, and quitting disarm output. A force-killed native process cannot run its release routine; normal shutdown is recommended.

## macOS limitations

Keyboard/mouse output needs macOS Accessibility approval for the app's responsible process. If macOS identifies the bundled runtime separately, its path is `RadioBridge.app/Contents/Resources/bun`. Input Monitoring may also be needed on some systems. The app does not grant these permissions automatically.

Gamepad mappings provide an Xbox-style logical layout. The native probe attempts a generic virtual HID gamepad, not a guaranteed Xbox device. The current Mac refused virtual HID creation. Some games filter virtual devices even if creation succeeds. A failed capability probe disables gamepad output; keyboard/mouse mapping and previews remain available. Direct radio support in a simulator or game can be preferable.

The build is locally ad-hoc signed, not Developer ID signed or notarized. It is a local build, not a published release. The archive preserves the signature from file-provider metadata changes.

## Design

The app uses a medium slate canvas, restrained teal interactions, system typography, readable technical values, visible save progress and clear unavailable/recovery states.

## Architecture

The sandboxed Electron renderer talks through an allowlisted preload API. The main process validates profiles, handles files and runs a local child process over standard input/output. The TypeScript/Bun native process uses CoreFoundation/IOKit to read HID elements and Quartz to emit keyboard and mouse events. There is no production network listener, telemetry, account, cloud storage or background startup.

Tests cover transforms, mapping aggregation, digital thresholds, profile validation, report encoding, latch release and safety conditions. Electron smoke checks exercise the actual renderer, native service, simulation, preset creation and profile persistence. Real system-input emission has not been verified while Accessibility is denied.
