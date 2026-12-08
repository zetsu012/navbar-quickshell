#!/usr/bin/env bash
# Build and install Quickshell from source on Debian / Ubuntu (no official package).
# Needs Qt >= 6.6 (Ubuntu 24.04+, Debian 13+).
#
#   scripts/build-quickshell.sh                 latest upstream
#   QS_REF=v0.3.0 scripts/build-quickshell.sh   a specific tag or commit
#   PREFIX=/usr/local (default)
set -Eeuo pipefail

QS_REPO="${QS_REPO:-https://git.outfoxxed.me/quickshell/quickshell}"
QS_MIRROR="https://github.com/quickshell-mirror/quickshell"
QS_REF="${QS_REF:-}"
PREFIX="${PREFIX:-/usr/local}"
WORK="${WORK:-${XDG_CACHE_HOME:-$HOME/.cache}/navbar-quickshell/quickshell-src}"

command -v apt-get >/dev/null || { echo "This script is for Debian/Ubuntu (apt)." >&2; exit 1; }

BUILD_DEPS=(
    build-essential git cmake ninja-build pkg-config spirv-tools
    qt6-base-dev qt6-base-private-dev qt6-declarative-dev qt6-declarative-private-dev
    qt6-shadertools-dev qt6-wayland-dev qt6-wayland-private-dev qt6-svg-dev
    libwayland-dev wayland-protocols libdrm-dev libgbm-dev libvulkan-dev
    libpipewire-0.3-dev libpam0g-dev libglib2.0-dev
    libpolkit-gobject-1-dev libpolkit-agent-1-dev
    libjemalloc-dev libxcb1-dev libcli11-dev
)
# QML modules the bar needs at runtime
RUNTIME_DEPS=(
    qml6-module-qtquick qml6-module-qtquick-layouts qml6-module-qtquick-controls
    qml6-module-qtquick-templates qml6-module-qtquick-window qml6-module-qtqml-workerscript
    qml6-module-qtquick-effects qml6-module-qtquick-shapes qt6-wayland
)

echo "==> Installing build dependencies (sudo)"
sudo apt-get update -qq
# Skip names this release doesn't have (private-dev packages were split out in 24.04).
avail=()
for p in "${BUILD_DEPS[@]}" "${RUNTIME_DEPS[@]}"; do
    if apt-cache show "$p" >/dev/null 2>&1; then avail+=("$p"); else echo "  (skipping $p: not in this release)"; fi
done
sudo apt-get install -y "${avail[@]}"

echo "==> Fetching source into $WORK"
rm -rf "$WORK"
mkdir -p "$(dirname "$WORK")"
git clone --depth=1 ${QS_REF:+--branch "$QS_REF"} "$QS_REPO" "$WORK" \
    || git clone --depth=1 ${QS_REF:+--branch "$QS_REF"} "$QS_MIRROR" "$WORK"

echo "==> Building"
cmake -S "$WORK" -B "$WORK/build" -GNinja \
    -DCMAKE_BUILD_TYPE=RelWithDebInfo \
    -DCMAKE_INSTALL_PREFIX="$PREFIX" \
    -DDISTRIBUTOR="navbar-quickshell build script" \
    -DCRASH_HANDLER=OFF
cmake --build "$WORK/build"

echo "==> Installing to $PREFIX (sudo)"
sudo cmake --install "$WORK/build"

if command -v qs >/dev/null; then
    echo "==> $(qs --version | head -1)"
else
    echo "Installed, but 'qs' is not on PATH. Add $PREFIX/bin to PATH." >&2
fi
