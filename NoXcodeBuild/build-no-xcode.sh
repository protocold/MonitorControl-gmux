#!/bin/zsh
set -euo pipefail

SCRIPT_DIR=${0:A:h}
ROOT=${SCRIPT_DIR:h}
BUILD_DIR=${BUILD_DIR:-"$ROOT/.build-no-xcode"}
PKG_DIR="$BUILD_DIR/package"
SRC_DIR="$PKG_DIR/Sources"

mkdir -p "$SRC_DIR/MonitorControl" "$SRC_DIR/MonitorControlHelper" "$SRC_DIR/CPrivate/include"
cp "$ROOT/NoXcodeBuild/Package.swift" "$PKG_DIR/Package.swift"
rm -rf "$PKG_DIR/Vendor"
ditto "$ROOT/NoXcodeBuild/Vendor" "$PKG_DIR/Vendor"

find "$ROOT/MonitorControl" -name '*.swift' -type f -exec cp {} "$SRC_DIR/MonitorControl/" \;
cp "$ROOT/MonitorControlHelper/main.swift" "$SRC_DIR/MonitorControlHelper/main.swift"
cp "$ROOT/MonitorControl/Support/Bridging-Header.h" "$SRC_DIR/CPrivate/include/CPrivate.h"
cat > "$SRC_DIR/CPrivate/dummy.m" <<'DUMMY'
#import "CPrivate.h"

void MonitorControlCPrivateDummy(void) {}
DUMMY

cd "$PKG_DIR"
swift build -c release --arch x86_64 "$@"
