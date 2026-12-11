#!/bin/zsh
set -euo pipefail

SCRIPT_DIR=${0:A:h}
ROOT=${SCRIPT_DIR:h}
BUILD_DIR=${BUILD_DIR:-"$ROOT/.build-no-xcode"}
PKG_DIR="$BUILD_DIR/package"
RELEASE_DIR="$PKG_DIR/.build/release"
DONOR_APP=${DONOR_APP:-/tmp/MonitorControl-orig.app}
OUT_APP=${OUT_APP:-"$ROOT/build-no-xcode/MonitorControl.app"}

if [[ ! -x "$RELEASE_DIR/MonitorControl" ]]; then
  echo "missing built executable: $RELEASE_DIR/MonitorControl" >&2
  exit 1
fi
if [[ ! -d "$DONOR_APP" ]]; then
  echo "missing donor app for compiled IB/asset resources: $DONOR_APP" >&2
  echo "set DONOR_APP to an unmodified MonitorControl.app" >&2
  exit 1
fi

mkdir -p "${OUT_APP:h}"
if [[ -e "$OUT_APP" ]]; then
  rm -rf -- "$OUT_APP"
fi
ditto "$DONOR_APP" "$OUT_APP"
cp "$RELEASE_DIR/MonitorControl" "$OUT_APP/Contents/MacOS/MonitorControl"

if [[ -x "$RELEASE_DIR/MonitorControlHelper" && -d "$OUT_APP/Contents/Library/LoginItems/MonitorControlHelper.app/Contents/MacOS" ]]; then
  cp "$RELEASE_DIR/MonitorControlHelper" "$OUT_APP/Contents/Library/LoginItems/MonitorControlHelper.app/Contents/MacOS/MonitorControlHelper"
fi

for bundle in "$RELEASE_DIR"/*.bundle(N); do
  if [[ -e "$OUT_APP/Contents/Resources/${bundle:t}" ]]; then
    rm -rf -- "$OUT_APP/Contents/Resources/${bundle:t}"
  fi
  ditto "$bundle" "$OUT_APP/Contents/Resources/${bundle:t}"
done

if [[ -d "$RELEASE_DIR/Sparkle.framework" ]]; then
  mkdir -p "$OUT_APP/Contents/Frameworks"
  if [[ -e "$OUT_APP/Contents/Frameworks/Sparkle.framework" ]]; then
    rm -rf -- "$OUT_APP/Contents/Frameworks/Sparkle.framework"
  fi
  ditto "$RELEASE_DIR/Sparkle.framework" "$OUT_APP/Contents/Frameworks/Sparkle.framework"
fi

/usr/libexec/PlistBuddy -c 'Delete :SUFeedURL' "$OUT_APP/Contents/Info.plist" >/dev/null 2>&1 || true
/usr/libexec/PlistBuddy -c 'Delete :SUPublicEDKey' "$OUT_APP/Contents/Info.plist" >/dev/null 2>&1 || true

xattr -cr "$OUT_APP" 2>/dev/null || true
if [[ -d "$OUT_APP/Contents/Frameworks/Sparkle.framework" ]]; then
  codesign --force --sign - "$OUT_APP/Contents/Frameworks/Sparkle.framework" >/dev/null
fi
if [[ -d "$OUT_APP/Contents/Library/LoginItems/MonitorControlHelper.app" ]]; then
  codesign --force --sign - "$OUT_APP/Contents/Library/LoginItems/MonitorControlHelper.app" >/dev/null
fi
codesign --force --sign - "$OUT_APP" >/dev/null
codesign --verify --deep --strict --verbose=2 "$OUT_APP" >/dev/null

echo "$OUT_APP"
