#!/usr/bin/env bash
# Build the KOVA platform update bundle and latest.json release manifest.
# Installed systems consume this through `kova update` without rebuilding an ISO.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CACHE_DIR="${KOVA_BUILD_DIR:-$HOME/.cache/kova-update}"
STAGE_DIR="$CACHE_DIR/root"
OUT_DIR="${KOVA_OUT_DIR:-$REPO_DIR/dist}"
VERSION="${KOVA_VERSION:-$(tr -d '[:space:]' < "$REPO_DIR/VERSION")}"
VERSION_DEFINE="-DKOVA_VERSION=\"$VERSION\""
BUNDLE_NAME="kova-update-$VERSION.tar.gz"
BUNDLE_PATH="$OUT_DIR/$BUNDLE_NAME"
SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-$(bash "$REPO_DIR/scripts/source-date-epoch.sh" "$REPO_DIR")}"
export SOURCE_DATE_EPOCH

echo "[KOVA] Assembling platform update bundle (v$VERSION)..."
rm -rf "$STAGE_DIR"
mkdir -p "$CACHE_DIR" "$OUT_DIR"
rm -f "$BUNDLE_PATH" "$OUT_DIR/latest.json"

ROOT="$STAGE_DIR"
mkdir -p \
    "$ROOT/usr/libexec/kova" \
    "$ROOT/usr/local/bin" \
    "$ROOT/usr/share/kova" \
    "$ROOT/usr/share/kova/licenses" \
    "$ROOT/usr/share/plymouth/themes" \
    "$ROOT/etc/pacman.d" \
    "$ROOT/usr/share/wayland-sessions" \
    "$ROOT/usr/share/applications"

echo "[KOVA] Compiling native C++ telemetry and kova CLI..."
g++ -O2 -std=c++17 $VERSION_DEFINE "$REPO_DIR/core/telemetry.cpp" \
    -o "$ROOT/usr/libexec/kova/kova-telemetry"
g++ -O2 -std=c++17 $VERSION_DEFINE "$REPO_DIR/core/kova.cpp" \
    -o "$ROOT/usr/local/bin/kova"
chmod 755 "$ROOT/usr/libexec/kova/kova-telemetry" \
          "$ROOT/usr/local/bin/kova"
"$ROOT/usr/local/bin/kova" --version | grep -q "$VERSION"

echo "[KOVA] Staging runtime, shell, compositor defaults, and branding..."
cp -a "$REPO_DIR/shell" "$ROOT/usr/share/kova/shell"
cp -a "$REPO_DIR/compositor" "$ROOT/usr/share/kova/compositor"
cp -a "$REPO_DIR/branding" "$ROOT/usr/share/kova/branding"
install -Dm644 "$REPO_DIR/LICENSE" \
    "$ROOT/usr/share/kova/licenses/MIT"
install -Dm644 "$REPO_DIR/branding/icons/kova.svg" \
    "$ROOT/usr/share/icons/hicolor/scalable/apps/kova.svg"
cp "$REPO_DIR/branding/packages-installed.txt" \
   "$ROOT/usr/share/kova/packages-installed.txt"
rm -rf "$ROOT/usr/share/plymouth/themes/kova"
cp -a "$REPO_DIR/branding/boot/plymouth/kova" \
    "$ROOT/usr/share/plymouth/themes/kova"
printf '%s\n' "$VERSION" > "$ROOT/usr/share/kova/version"
if [ -d "$REPO_DIR/licenses" ]; then
    cp -a "$REPO_DIR/licenses" "$ROOT/usr/share/kova/licenses"
fi
if [ -f "$REPO_DIR/THIRD_PARTY_NOTICES.md" ]; then
    cp "$REPO_DIR/THIRD_PARTY_NOTICES.md" "$ROOT/usr/share/kova/"
fi

install -Dm755 "$REPO_DIR/scripts/kova-session.sh" "$ROOT/usr/local/bin/kova-session"
install -Dm755 "$REPO_DIR/scripts/start-hyprland" "$ROOT/usr/local/bin/start-hyprland"
install -Dm755 "$REPO_DIR/scripts/kova-postinstall.sh" "$ROOT/usr/local/bin/kova-postinstall"
install -Dm755 "$REPO_DIR/scripts/kova-install.sh" "$ROOT/usr/local/bin/kova-install"
install -Dm755 "$REPO_DIR/scripts/kova-screenshot.sh" "$ROOT/usr/local/bin/kova-screenshot"
install -Dm755 "$REPO_DIR/scripts/kova-wallpaper" "$ROOT/usr/local/bin/kova-wallpaper"
install -Dm755 "$REPO_DIR/scripts/kova-apply" "$ROOT/usr/local/bin/kova-apply"
install -Dm755 "$REPO_DIR/scripts/kova-wall" "$ROOT/usr/local/bin/kova-wall"
install -Dm755 "$REPO_DIR/scripts/kova-theme" "$ROOT/usr/local/bin/kova-theme"
install -Dm755 "$REPO_DIR/scripts/kova-pack" "$ROOT/usr/local/bin/kova-pack"
install -Dm755 "$REPO_DIR/scripts/kova-pkg" "$ROOT/usr/local/bin/kova-pkg"
install -Dm755 "$REPO_DIR/scripts/kova-welcome-check" "$ROOT/usr/local/bin/kova-welcome-check"
install -Dm755 "$REPO_DIR/scripts/kova-hello" "$ROOT/usr/local/bin/kova-hello"
install -Dm755 "$REPO_DIR/scripts/kova-doctor" "$ROOT/usr/local/bin/kova-doctor"
install -Dm644 "$REPO_DIR/bundles/starter.json" "$ROOT/usr/share/kova/bundles/starter.json"
install -Dm755 "$REPO_DIR/scripts/install-helium.sh" "$ROOT/usr/local/bin/kova-install-helium"
install -Dm755 "$REPO_DIR/scripts/kova-system-sync.sh" "$ROOT/usr/libexec/kova/kova-system-sync"
install -Dm755 "$REPO_DIR/scripts/kova-radio-init.sh" "$ROOT/usr/libexec/kova/kova-radio-init"
install -Dm755 "$REPO_DIR/kova-config-validator/target/release/kova-config-validator" \
    "$ROOT/usr/libexec/kova/kova-config-validator"
install -Dm755 "$REPO_DIR/kova-scan/target/release/kova-scan" \
    "$ROOT/usr/local/bin/kova-scan"
# gschema override needed by glib-compile-schemas on target systems.
mkdir -p "$ROOT/usr/share/glib-2.0/schemas"
install -Dm644 "$REPO_DIR/branding/glib-2.0/schemas/99_kova.gschema.override" \
    "$ROOT/usr/share/glib-2.0/schemas/99_kova.gschema.override"
# System configuration is installed through kova-system-sync from the
# versioned templates (not raw /etc overwrites), so administrator edits are
# preserved across bundle updates.
bash "$REPO_DIR/scripts/kova-stage-config.sh" "$REPO_DIR" "$ROOT" --templates-only

cp "$REPO_DIR/iso/profile/airootfs/usr/share/wayland-sessions/"*.desktop \
   "$ROOT/usr/share/wayland-sessions/"
cp "$REPO_DIR/iso/profile/airootfs/usr/share/applications/"*.desktop \
   "$ROOT/usr/share/applications/"

# Build a reproducible archive with root ownership.
tar --sort=name \
    --mtime="@$SOURCE_DATE_EPOCH" \
    --owner=0 --group=0 --numeric-owner \
    --pax-option=delete=atime,delete=ctime \
    --use-compress-program='gzip -n -9' \
    -cf "$BUNDLE_PATH" -C "$ROOT" .

BUNDLE_SHA="$(sha256sum "$BUNDLE_PATH" | awk '{print $1}')"
BUNDLE_SIZE="$(stat -c%s "$BUNDLE_PATH")"
RELEASED_AT="$(date -u --date="@$SOURCE_DATE_EPOCH" +%Y-%m-%dT%H:%M:%SZ)"

ISO_NAME=""
ISO_PATH="${KOVA_ISO:-}"
if [ -z "$ISO_PATH" ] && [ -z "${KOVA_NO_ISO_LOOKUP:-}" ]; then
    shopt -s nullglob
    candidates=("$REPO_DIR"/iso/out/*.iso)
    if [ "${#candidates[@]}" -gt 0 ]; then
        ISO_PATH="${candidates[0]}"
    fi
fi
ISO_SHA=""
if [ -n "$ISO_PATH" ] && [ -f "$ISO_PATH" ]; then
    ISO_NAME="$(basename "$ISO_PATH")"
    ISO_SHA="$(sha256sum "$ISO_PATH" | awk '{print $1}')"
fi

cat > "$OUT_DIR/latest.json" <<EOF
{
  "version": "$VERSION",
  "tag": "${KOVA_RELEASE_TAG:-v$VERSION}",
  "bundle": "$BUNDLE_NAME",
  "sha256": "$BUNDLE_SHA",
  "size": $BUNDLE_SIZE,
  "released": "$RELEASED_AT",
  "iso": "$ISO_NAME",
  "iso_sha256": "$ISO_SHA"
}
EOF

rm -rf "$STAGE_DIR"
echo "[KOVA] Update artifacts ready:"
ls -lh "$BUNDLE_PATH" "$OUT_DIR/latest.json"
echo "$BUNDLE_SHA  $BUNDLE_NAME"
