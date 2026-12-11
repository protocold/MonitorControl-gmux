# No-Xcode SwiftPM build

This directory contains the validated build path for machines that have Xcode
Command Line Tools but not full Xcode. Full Xcode is normally needed for
`xcodebuild`, `ibtool`, and `actool`. The workaround is:

1. compile the Swift sources and dependencies with Swift Package Manager
2. copy the resulting executables and resource bundles into an unmodified
   MonitorControl application bundle used as a donor for compiled storyboards,
   asset catalogs, and other resources
3. remove Sparkle update-feed keys so the result cannot update itself back to
   an incompatible upstream build
4. ad-hoc sign the result

## Prerequisites

- macOS target with Xcode Command Line Tools providing `swift`, `clang`,
  `make`, `codesign`, and `git`
- an x86_64 target for the validated gmux machines
- an unmodified MonitorControl 4.3.3 `MonitorControl.app`, for example copied
  out of the upstream release dmg at
  <https://github.com/MonitorControl/MonitorControl/releases>
- TahoeGmuxBrightness installed and working; verify `gmuxbl` prints
  `brightness N / max M` before testing the app

## Build

From the repository root on the target Mac:

```sh
zsh NoXcodeBuild/build-no-xcode.sh
```

The generated SwiftPM package is placed in `.build-no-xcode/package` and the
release executables are produced below `.build-no-xcode/package/.build/release`.

## Package

Set `DONOR_APP` to the unmodified donor application and run:

```sh
DONOR_APP=/path/to/MonitorControl.app zsh NoXcodeBuild/stage-no-xcode.sh
```

The output defaults to:

```text
build-no-xcode/MonitorControl.app
```

Install it under a distinct name, for example:

```sh
mkdir -p "$HOME/Applications"
ditto build-no-xcode/MonitorControl.app "$HOME/Applications/MonitorControl-gmux.app"
open "$HOME/Applications/MonitorControl-gmux.app"
```

Then approve Accessibility access when prompted.

## Notes

- `Package.swift` pins the network dependencies by revision and uses the local
  vendored copies of `Settings` and `KeyboardShortcuts` in `Vendor/`.
- The vendored copies replace SwiftPM's fatal generated `Bundle.module` lookup
  with explicit resilient bundle lookup. This is required because resources are
  packaged into a donor application rather than through Xcode's normal SwiftPM
  integration.
- `stage-no-xcode.sh` removes existing dependency bundles before copying fresh
  ones. Do not merge old and new bundle layouts.
- Sparkle feed keys are removed deliberately. Do not re-enable automatic
  updates in this fork unless the update mechanism is pointed at gmux-aware
  builds.
