#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CACHE_DIR="${KOVA_BUILD_DIR:-$HOME/.cache/kova-iso}"
STAGE_DIR="$CACHE_DIR/profile"
WORK_DIR="$CACHE_DIR/work"
OUT_DIR="$REPO_DIR/iso/out"
VERSION="${KOVA_VERSION:-$(tr -d '[:space:]' < "$REPO_DIR/VERSION")}"
VERSION_DEFINE="-DKOVA_VERSION=\"$VERSION\""

echo "[KOVA] Staging archiso profile (v$VERSION)..."
rm -rf "$STAGE_DIR" "$WORK_DIR"
mkdir -p "$CACHE_DIR" "$OUT_DIR"
cp -a "$REPO_DIR/iso/profile" "$STAGE_DIR"

# Stamp the release version into the archiso profile used for this build.
sed -i "s/^iso_version=.*/iso_version=\"$VERSION\"/" "$STAGE_DIR/profiledef.sh"

AIROOT="$STAGE_DIR/airootfs"
mkdir -p \
    "$AIROOT/usr/libexec/kova" \
    "$AIROOT/usr/local/bin" \
    "$AIROOT/usr/share/kova" \
    "$AIROOT/usr/share/plymouth/themes" \
    "$AIROOT/etc/plymouth" \
    "$AIROOT/etc/skel/.config/hypr" \
    "$AIROOT/etc/skel/.config/niri" \
    "$AIROOT/etc/skel/.config/kitty" \
    "$AIROOT/etc/sddm.conf.d"

echo "[KOVA] Compiling native C++ telemetry and kova CLI..."
g++ -O2 -std=c++17 $VERSION_DEFINE "$REPO_DIR/core/telemetry.cpp" \
    -o "$AIROOT/usr/libexec/kova/kova-telemetry"
g++ -O2 -std=c++17 $VERSION_DEFINE "$REPO_DIR/core/kova.cpp" \
    -o "$AIROOT/usr/local/bin/kova"
chmod 755 "$AIROOT/usr/libexec/kova/kova-telemetry" \
          "$AIROOT/usr/local/bin/kova"

# Fail early if the preinstalled CLI cannot run on the build host.
"$AIROOT/usr/local/bin/kova" --version | grep -q "$VERSION"
test -x "$AIROOT/usr/libexec/kova/kova-telemetry"

echo "[KOVA] Installing shell, compositor configs, branding, and scripts..."
rm -rf "$AIROOT/usr/share/kova/shell" "$AIROOT/usr/share/kova/compositor" \
       "$AIROOT/usr/share/kova/branding" "$AIROOT/usr/share/kova/licenses"
cp -a "$REPO_DIR/shell" "$AIROOT/usr/share/kova/shell"
cp -a "$REPO_DIR/compositor" "$AIROOT/usr/share/kova/compositor"
cp -a "$REPO_DIR/branding" "$AIROOT/usr/share/kova/branding"
install -Dm644 "$REPO_DIR/branding/icons/kova.svg" \
    "$AIROOT/usr/share/icons/hicolor/scalable/apps/kova.svg"
cp "$REPO_DIR/branding/packages-installed.txt" \
   "$AIROOT/usr/share/kova/packages-installed.txt"
rm -rf "$AIROOT/usr/share/plymouth/themes/kova"
cp -a "$REPO_DIR/branding/boot/plymouth/kova" \
    "$AIROOT/usr/share/plymouth/themes/kova"
install -Dm644 "$REPO_DIR/branding/boot/plymouth/plymouthd.conf" \
    "$AIROOT/etc/plymouth/plymouthd.conf"
printf '%s\n' "$VERSION" > "$AIROOT/usr/share/kova/version"
if [ -d "$REPO_DIR/licenses" ]; then
    cp -a "$REPO_DIR/licenses" "$AIROOT/usr/share/kova/licenses"
fi
if [ -f "$REPO_DIR/THIRD_PARTY_NOTICES.md" ]; then
    cp "$REPO_DIR/THIRD_PARTY_NOTICES.md" "$AIROOT/usr/share/kova/"
fi

cp "$REPO_DIR/compositor/hyprland.conf" "$AIROOT/etc/skel/.config/hypr/hyprland.conf"
cp "$REPO_DIR/compositor/niri.kdl" "$AIROOT/etc/skel/.config/niri/config.kdl"
cp "$REPO_DIR/compositor/kitty.conf" "$AIROOT/etc/skel/.config/kitty/kitty.conf"

install -Dm644 "$REPO_DIR/branding/bluetooth-main.conf" "$AIROOT/etc/bluetooth/main.conf"
install -Dm644 "$REPO_DIR/branding/kova-radio-init.service" \
    "$AIROOT/etc/systemd/system/kova-radio-init.service"
mkdir -p "$AIROOT/etc/systemd/system/multi-user.target.wants"
ln -sf ../kova-radio-init.service \
    "$AIROOT/etc/systemd/system/multi-user.target.wants/kova-radio-init.service"

install -Dm644 "$REPO_DIR/branding/update.conf" "$AIROOT/etc/kova/update.conf"
cp "$REPO_DIR/branding/os-release" "$AIROOT/etc/os-release"
cp "$REPO_DIR/branding/issue" "$AIROOT/etc/issue"
cp "$REPO_DIR/branding/motd" "$AIROOT/etc/motd"
sed -i "s/^VERSION_ID=.*/VERSION_ID=\"$VERSION\"/" "$AIROOT/etc/os-release"

install -Dm755 "$REPO_DIR/scripts/kova-session.sh" "$AIROOT/usr/local/bin/kova-session"
install -Dm755 "$REPO_DIR/scripts/kova-postinstall.sh" "$AIROOT/usr/local/bin/kova-postinstall"
install -Dm755 "$REPO_DIR/scripts/kova-install.sh" "$AIROOT/usr/local/bin/kova-install"
install -Dm755 "$REPO_DIR/scripts/kova-screenshot.sh" "$AIROOT/usr/local/bin/kova-screenshot"
install -Dm755 "$REPO_DIR/scripts/install-helium.sh" "$AIROOT/usr/local/bin/kova-install-helium"
install -Dm644 "$REPO_DIR/iso/profile/airootfs/etc/xdg/mimeapps.list" "$AIROOT/etc/xdg/mimeapps.list"
install -Dm644 "$REPO_DIR/iso/profile/airootfs/etc/skel/.zshrc" "$AIROOT/etc/skel/.zshrc"

# Install the pinned Helium browser into the live image so it is the default
# browser out of the box. Set KOVA_SKIP_HELIUM=1 for offline local builds.
if [ "${KOVA_SKIP_HELIUM:-0}" != "1" ]; then
    echo "[KOVA] Installing Helium into live image..."
    KOVA_KEEP_HELIUM_CACHE=1 \
    KOVA_HELIUM_CACHE="${KOVA_HELIUM_CACHE:-$CACHE_DIR/helium-cache}" \
        "$AIROOT/usr/local/bin/kova-install-helium" "$AIROOT"
else
    echo "[KOVA] Skipping Helium install (KOVA_SKIP_HELIUM=1)."
fi

echo "[KOVA] Building embedded platform update bundle..."
UPDATE_OUT="$CACHE_DIR/update-out"
rm -rf "$UPDATE_OUT"
KOVA_OUT_DIR="$UPDATE_OUT" KOVA_NO_ISO_LOOKUP=1 \
    "$REPO_DIR/scripts/build-update.sh"
UPDATE_BUNDLE="$UPDATE_OUT/kova-update-$VERSION.tar.gz"
[ -f "$UPDATE_BUNDLE" ] || {
    echo "[KOVA] error: update bundle was not produced" >&2
    exit 1
}
mkdir -p "$AIROOT/usr/share/kova/update"
cp "$UPDATE_BUNDLE" "$AIROOT/usr/share/kova/update/"
(
    cd "$AIROOT/usr/share/kova/update"
    sha256sum "kova-update-$VERSION.tar.gz" > "kova-update-$VERSION.tar.gz.sha256"
)

echo "[KOVA] Building ISO with mkarchiso..."
sudo mkarchiso -v -w "$WORK_DIR" -o "$OUT_DIR" "$STAGE_DIR"

rm -rf "$WORK_DIR" "$STAGE_DIR"
echo "[KOVA] Done! Bootable ISO ready at:"
ls -lh "$OUT_DIR"
