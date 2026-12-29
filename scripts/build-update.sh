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

echo "[KOVA] Assembling platform update bundle (v$VERSION)..."
rm -rf "$STAGE_DIR"
mkdir -p "$CACHE_DIR" "$OUT_DIR"
rm -f "$BUNDLE_PATH" "$OUT_DIR/latest.json"

ROOT="$STAGE_DIR"
mkdir -p \
    "$ROOT/usr/libexec/kova" \
    "$ROOT/usr/local/bin" \
    "$ROOT/usr/share/kova" \
    "$ROOT/usr/share/plymouth/themes" \
    "$ROOT/etc/plymouth" \
    "$ROOT/etc/pacman.d" \
    "$ROOT/etc/skel/.config/hypr" \
    "$ROOT/etc/skel/.config/niri" \
    "$ROOT/etc/skel/.config/kitty" \
    "$ROOT/etc/xdg" \
    "$ROOT/usr/share/wayland-sessions" \
    "$ROOT/usr/share/applications" \
    "$ROOT/etc/bluetooth" \
    "$ROOT/etc/systemd/system/multi-user.target.wants"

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
install -Dm644 "$REPO_DIR/branding/icons/kova.svg" \
    "$ROOT/usr/share/icons/hicolor/scalable/apps/kova.svg"
cp "$REPO_DIR/branding/packages-installed.txt" \
   "$ROOT/usr/share/kova/packages-installed.txt"
rm -rf "$ROOT/usr/share/plymouth/themes/kova"
cp -a "$REPO_DIR/branding/boot/plymouth/kova" \
    "$ROOT/usr/share/plymouth/themes/kova"
install -Dm644 "$REPO_DIR/branding/boot/plymouth/plymouthd.conf" \
    "$ROOT/etc/plymouth/plymouthd.conf"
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
install -Dm755 "$REPO_DIR/scripts/install-helium.sh" "$ROOT/usr/local/bin/kova-install-helium"
install -Dm755 "$REPO_DIR/scripts/kova-system-sync.sh" "$ROOT/usr/libexec/kova/kova-system-sync"
install -Dm644 "$REPO_DIR/branding/kova-repo.conf" "$ROOT/etc/pacman.d/kova-repo.conf"
install -Dm644 "$REPO_DIR/iso/profile/airootfs/etc/xdg/mimeapps.list" "$ROOT/etc/xdg/mimeapps.list"
install -Dm644 "$REPO_DIR/iso/profile/airootfs/etc/xdg/mimeapps.list" "$ROOT/usr/share/kova/etc/mimeapps.list"
install -Dm644 "$REPO_DIR/iso/profile/airootfs/etc/skel/.zshrc" "$ROOT/etc/skel/.zshrc"

install -Dm644 "$REPO_DIR/branding/bluetooth-main.conf" "$ROOT/etc/bluetooth/main.conf"
install -Dm644 "$REPO_DIR/branding/kova-radio-init.service" \
    "$ROOT/etc/systemd/system/kova-radio-init.service"
mkdir -p "$ROOT/etc/systemd/system/multi-user.target.wants"
ln -sf ../kova-radio-init.service \
    "$ROOT/etc/systemd/system/multi-user.target.wants/kova-radio-init.service"

cp "$REPO_DIR/compositor/hyprland.lua" "$ROOT/etc/skel/.config/hypr/hyprland.lua"
cp "$REPO_DIR/compositor/niri.kdl" "$ROOT/etc/skel/.config/niri/config.kdl"
cp "$REPO_DIR/compositor/kitty.conf" "$ROOT/etc/skel/.config/kitty/kitty.conf"

cp "$REPO_DIR/branding/os-release" "$ROOT/etc/os-release"
sed -i "s/^VERSION_ID=.*/VERSION_ID=\"$VERSION\"/" "$ROOT/etc/os-release"
cp "$REPO_DIR/iso/profile/airootfs/usr/share/wayland-sessions/"*.desktop \
   "$ROOT/usr/share/wayland-sessions/"
cp "$REPO_DIR/iso/profile/airootfs/usr/share/applications/"*.desktop \
   "$ROOT/usr/share/applications/"

# Build a reproducible archive with root ownership.
tar --sort=name \
    --mtime='UTC 2024-01-01' \
    --owner=0 --group=0 --numeric-owner \
    -czf "$BUNDLE_PATH" -C "$ROOT" .

BUNDLE_SHA="$(sha256sum "$BUNDLE_PATH" | awk '{print $1}')"
BUNDLE_SIZE="$(stat -c%s "$BUNDLE_PATH")"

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
  "released": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "iso": "$ISO_NAME",
  "iso_sha256": "$ISO_SHA"
}
EOF

rm -rf "$STAGE_DIR"
echo "[KOVA] Update artifacts ready:"
ls -lh "$BUNDLE_PATH" "$OUT_DIR/latest.json"
echo "$BUNDLE_SHA  $BUNDLE_NAME"
