# MonitorControl-gmux

This repository is a gmux-backlight adaptation of the Ausdauersportler
MonitorControl fork. It is intended for pre-retina dual-GPU MacBook Pros whose
backlight is controlled by the gmux but whose native brightness chain is broken
on macOS Tahoe, especially when running through OpenCore Legacy Patcher.

It is designed to work with the companion kernel extension and boot-persistence
tools in:

<https://github.com/protocold/TahoeGmuxBrightness>

The adaptation replaces the fork's ESP32/HTTP external-backlight backend with a
direct IOKit backend for the `GmuxBrightness` user client. MonitorControl does
not shell out to `gmuxbl`; smooth brightness changes go directly to the kernel
user client.

## What works

Validated on a MacBookPro8,2 running macOS 26.7.2 Tahoe with OCLP:

- menu-bar brightness slider controls the real panel backlight
- F1/F2 brightness keys work after Accessibility approval
- smooth brightness transitions work
- external `gmuxbl` changes are reflected in the MonitorControl slider
- MonitorControl Settings opens correctly
- brightness is persisted to `/usr/local/hd3000/brightness-level` and restored
  by the TahoeGmuxBrightness LaunchDaemon

The macOS Control Center/system brightness slider is not restored. That part of
the OS still uses the broken corebrightnessd/DisplayServices chain. The private
OSD framework links and MonitorControl's OSD path does not crash, but visual
bezel rendering on Tahoe should be verified on each OS build.

## Backend details

`MonitorControl/Model/GmuxBacklight.swift` implements the backend:

- opens the IOKit service named `GmuxBrightness`
- selector 0 reads current and maximum brightness as two scalar outputs
- selector 1 writes one scalar raw brightness value
- maps MonitorControl's normalized brightness through a perceptual cubic curve
- enforces a nonzero minimum raw output, defaulting to 2000
- debounces persistence writes to `/usr/local/hd3000/brightness-level`
- falls back to `DisplayServices` if the gmux service is unavailable

Optional defaults overrides:

```sh
defaults write app.monitorcontrol.MonitorControl gmuxPerceptualExponent -float 3.0
defaults write app.monitorcontrol.MonitorControl gmuxMinimumRawValue -integer 2000
defaults write app.monitorcontrol.MonitorControl gmuxPersistencePath -string /usr/local/hd3000/brightness-level
```

## Building

See [NoXcodeBuild/README.md](NoXcodeBuild/README.md). The validated build path
uses only Xcode Command Line Tools plus an unmodified MonitorControl 4.3.3
application bundle as a donor for compiled Interface Builder and asset catalog
resources.

## Permissions and signing

Accessibility approval is required for brightness media-key capture. If the app
is ad-hoc signed, macOS keys that approval to the exact cdhash. Rebuilding the
binary therefore invalidates the approval even when the bundle identifier and
path are unchanged. Use a stable signing identity if repeated rebuilds are
expected.

Do not run Karabiner-Elements brightness remapping at the same time. The old
`gmuxbl-step` Karabiner workaround is obsolete; keeping both key handlers can
double-step brightness changes.
