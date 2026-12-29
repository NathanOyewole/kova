#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CACHE_DIR="${KOVA_BUILD_DIR:-$HOME/.cache/kova-iso}"
STAGE_DIR="$CACHE_DIR/profile"
WORK_DIR="$CACHE_DIR/work"
OUT_DIR="$REPO_DIR/iso/out"
VERSION="${KOVA_VERSION:-$(tr -d '[:space:]' < "$REPO_DIR/VERSION")}"
VERSION_DEFINE="-DKOVA_VERSION=\"$VERSION\""
TAG_SUFFIX="${KOVA_TAG_SUFFIX:-}"

echo "[KOVA] Staging archiso profile (v$VERSION)..."
sudo rm -rf "$STAGE_DIR" "$WORK_DIR"
mkdir -p "$CACHE_DIR" "$OUT_DIR"
cp -a "$REPO_DIR/iso/profile" "$STAGE_DIR"

# Stamp the release version into the archiso profile used for this build.
sed -i "s/^iso_version=.*/iso_version=\"$VERSION\"/" "$STAGE_DIR/profiledef.sh"

# Stamp the tag suffix into the iso name
if [ -n "$TAG_SUFFIX" ]; then
    sed -i "s/^iso_name=.*/iso_name=\"kova${TAG_SUFFIX}\"/" "$STAGE_DIR/profiledef.sh"
fi

# Build kova-system and add a local file:// repository for mkarchiso. The live
# image and offline-cloned target then own KOVA files through pacman.
LOCAL_REPO_DIR="$CACHE_DIR/local-repo/x86_64"
KOVA_REPO_DIR="$LOCAL_REPO_DIR" \
KOVA_REPO_BUILD_DIR="$CACHE_DIR/repo-build" \
KOVA_REPO_ARCH="x86_64" \
    "$REPO_DIR/scripts/build-repo.sh"
LOCAL_PKG="$(find "$LOCAL_REPO_DIR" -maxdepth 1 \
    -name 'kova-system-*.pkg.tar.zst' -type f | sort | tail -n 1)"
[ -n "$LOCAL_PKG" ] || {
    echo "[KOVA] error: build-repo did not produce kova-system" >&2
    exit 1
}
printf '\n[kova-repo]\nSigLevel = Optional DatabaseOptional\nServer = file://%s\n' \
    "$LOCAL_REPO_DIR" >> "$STAGE_DIR/pacman.conf"

AIROOT="$STAGE_DIR/airootfs"
mkdir -p \
    "$AIROOT/usr/libexec/kova" \
    "$AIROOT/usr/local/bin" \
    "$AIROOT/usr/share/kova" \
    "$AIROOT/usr/share/kova/local" \
    "$AIROOT/usr/share/plymouth/themes" \
    "$AIROOT/etc/pacman.d" \
    "$AIROOT/etc/plymouth" \
    "$AIROOT/etc/skel/.config/hypr" \
    "$AIROOT/etc/skel/.config/niri" \
    "$AIROOT/etc/skel/.config/kitty"

# Configure the live root's pacman and keep the local package for network
