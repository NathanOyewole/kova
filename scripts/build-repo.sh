#!/usr/bin/env bash
# Build the split KOVA packages (kova-cli, kova-desktop, kova-system) and termwall,
# then add them to the KOVA pacman repository. The resulting directory contains
# kova-repo.db (a real copy for GitHub Pages), kova-repo.files, and all package
# archives ready to publish.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="${KOVA_VERSION:-$(tr -d '[:space:]' < "$REPO_DIR/VERSION")}"
SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-$(bash "$REPO_DIR/scripts/source-date-epoch.sh" "$REPO_DIR")}"
export SOURCE_DATE_EPOCH
ARCH="${KOVA_REPO_ARCH:-x86_64}"
CHANNEL="${KOVA_REPO_CHANNEL:-stable}"
OUT_DIR="${KOVA_REPO_DIR:-$REPO_DIR/dist/repo/$CHANNEL/$ARCH}"
BUILD_DIR="${KOVA_REPO_BUILD_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/kova-repo-build}"

die() { printf 'build-repo: %s\n' "$*" >&2; exit 1; }

if [ "$(id -u)" -eq 0 ]; then
    die "must run as a non-root user (makepkg refuses to run as root)"
fi
command -v makepkg >/dev/null 2>&1 || die "makepkg is required"
command -v repo-add >/dev/null 2>&1 || die "repo-add is required"
command -v fakeroot >/dev/null 2>&1 || die "fakeroot is required"

for binary in \
    "$REPO_DIR/kova-config-validator/target/release/kova-config-validator" \
    "$REPO_DIR/kova-scan/target/release/kova-scan"; do
    [ -x "$binary" ] || die "missing prebuilt Rust binary: $binary"
done

echo "[KOVA] Building split KOVA packages (v$VERSION)..."
rm -rf "$BUILD_DIR" "$OUT_DIR"
mkdir -p "$BUILD_DIR" "$OUT_DIR"

# Build termwall package first (standalone vendor package)
echo "[KOVA] Building TermWall package..."
cp -a "$REPO_DIR/packaging/termwall" "$BUILD_DIR/termwall"
(
    cd "$BUILD_DIR/termwall"
    PKGDEST="$OUT_DIR" \
    PKGEXT=".pkg.tar.zst" \
    makepkg --force --noconfirm --nodeps
)

# Build split KOVA packages
mkdir -p "$BUILD_DIR/kova-build"
cp "$REPO_DIR/packaging/PKGBUILD" "$BUILD_DIR/kova-build/PKGBUILD"
cp "$REPO_DIR/packaging/"*.install "$BUILD_DIR/kova-build/"
(
    cd "$BUILD_DIR/kova-build"
    KOVA_SOURCE_DIR="$REPO_DIR" \
    KOVA_VERSION="$VERSION" \
    KOVA_PKGREL="${KOVA_PKGREL:-1}" \
    KOVA_REPO_URL="${KOVA_REPO_URL:-https://nathanoyewole.github.io/kova/repo/stable/\$arch}" \
    KOVA_REPO_SIGLEVEL="${KOVA_REPO_SIGLEVEL:-Optional DatabaseOptional}" \
    PKGDEST="$OUT_DIR" \
    PKGEXT=".pkg.tar.zst" \
        makepkg --force --noconfirm --nodeps
)

mapfile -t PACKAGES < <(find "$OUT_DIR" -maxdepth 1 \( -name "kova-*.pkg.tar.zst" -o -name "termwall-*.pkg.tar.zst" \) -type f | sort)
[ "${#PACKAGES[@]}" -gt 0 ] || die "makepkg did not produce packages"
for component in kova-cli kova-desktop kova-system; do
    compgen -G "$OUT_DIR/${component}-${VERSION}-*.pkg.tar.zst" >/dev/null \
        || die "makepkg did not produce the $component package"
done

# Verify termwall package exists
compgen -G "$OUT_DIR/termwall-*.pkg.tar.zst" >/dev/null \
    || die "makepkg did not produce the termwall package"

echo "[KOVA] Updating KOVA repository database..."
repo-add --nocolor "$OUT_DIR/kova-repo.db.tar.gz" "${PACKAGES[@]}" >/dev/null
# GitHub Pages should serve real files rather than repository symlinks.
if [ -L "$OUT_DIR/kova-repo.db" ]; then
    rm -f "$OUT_DIR/kova-repo.db"
    cp "$OUT_DIR/kova-repo.db.tar.gz" "$OUT_DIR/kova-repo.db"
fi
if [ -L "$OUT_DIR/kova-repo.files" ]; then
    rm -f "$OUT_DIR/kova-repo.files"
    cp "$OUT_DIR/kova-repo.files.tar.gz" "$OUT_DIR/kova-repo.files"
fi

echo "[KOVA] Repository ready at $OUT_DIR:"
ls -lh "$OUT_DIR"
