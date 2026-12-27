#!/usr/bin/env bash
# Apply the KOVA layer to an installed system.
# Usage: kova-postinstall [TARGET_ROOT]   (default: /)
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "kova-postinstall: must be run as root" >&2
    exit 1
fi

TARGET_ARG="${1:-/}"
if [ "$TARGET_ARG" = "/" ]; then
    TARGET="/"
else
    TARGET="$(realpath -m "$TARGET_ARG")"
    if [ ! -d "$TARGET/etc" ] || [ ! -d "$TARGET/usr" ]; then
        echo "kova-postinstall: $TARGET does not look like a Linux root" >&2
        exit 1
    fi
fi

say() { printf '[KOVA] %s\n' "$*"; }

copy_item() {
    local rel="$1"
    [ "$TARGET" = "/" ] && return 0
    local src="/$rel" dst="$TARGET/$rel"
    [ -e "$src" ] || return 0
    mkdir -p "$(dirname "$dst")"
    rm -rf "$dst"
    cp -a "$src" "$dst"
}

if [ "$TARGET" != "/" ]; then
    say "Installing KOVA runtime into $TARGET..."
    copy_item "usr/share/kova"
    copy_item "usr/libexec/kova"
    copy_item "usr/local/bin/kova"
    copy_item "usr/local/bin/kova-session"
    copy_item "usr/local/bin/kova-install"
    copy_item "usr/local/bin/kova-postinstall"
    copy_item "usr/local/bin/kova-screenshot"
    copy_item "usr/local/bin/kova-install-helium"
    copy_item "etc/skel/.config"
    copy_item "etc/skel/.zshrc"
    copy_item "etc/xdg/mimeapps.list"
    copy_item "opt/helium-browser-bin"
    copy_item "usr/bin/helium-browser"
    copy_item "usr/share/applications/helium.desktop"
    copy_item "usr/share/icons/hicolor/256x256/apps/helium-browser.png"
    copy_item "usr/share/pixmaps/helium-browser.png"
    copy_item "etc/sddm.conf.d/10-kova.conf"
    copy_item "etc/systemd/zram-generator.conf"
    copy_item "etc/sysctl.d/99-kova-mem.conf"
    copy_item "usr/share/wayland-sessions/kova-hyprland.desktop"
    copy_item "usr/share/wayland-sessions/kova-niri.desktop"
    copy_item "usr/share/applications/kova-install.desktop"
fi

BRAND_SRC="/usr/share/kova/branding"
if [ ! -d "$BRAND_SRC" ]; then
    echo "kova-postinstall: missing $BRAND_SRC" >&2
    exit 1
fi

if [ ! -x "$TARGET/opt/helium-browser-bin/helium-wrapper" ] \
    && [ -x "$TARGET/usr/local/bin/kova-install-helium" ]; then
    say "Ensuring Helium browser is installed..."
    KOVA_HELIUM_CACHE="${KOVA_HELIUM_CACHE:-$TARGET/var/cache/kova}" \
        "$TARGET/usr/local/bin/kova-install-helium" "$TARGET" \
        || say "Helium install failed; Firefox remains available as fallback."
fi

say "Writing KOVA branding..."
mkdir -p "$TARGET/etc"
rm -f "$TARGET/etc/os-release"
cp "$BRAND_SRC/os-release" "$TARGET/etc/os-release"
KOVA_VERSION="$(tr -d '[:space:]' < "$TARGET/usr/share/kova/version" 2>/dev/null || true)"
if [ -n "$KOVA_VERSION" ]; then
    sed -i "s/^VERSION_ID=.*/VERSION_ID=\"$KOVA_VERSION\"/" "$TARGET/etc/os-release"
fi
cp "$BRAND_SRC/issue" "$TARGET/etc/issue"
cp "$BRAND_SRC/motd" "$TARGET/etc/motd"
mkdir -p "$TARGET/etc/kova"
if [ ! -e "$TARGET/etc/kova/update.conf" ]; then
    install -m 644 "$BRAND_SRC/update.conf" "$TARGET/etc/kova/update.conf"
fi
printf 'kova\n' > "$TARGET/etc/hostname"
cat > "$TARGET/etc/hosts" <<'EOF'
127.0.0.1 localhost
::1 localhost
127.0.1.1 kova.localdomain kova
EOF

say "Configuring automatic Wi-Fi and Bluetooth..."
mkdir -p "$TARGET/etc/bluetooth" "$TARGET/etc/systemd/system"
if [ -f "$BRAND_SRC/bluetooth-main.conf" ]; then
    install -m 644 "$BRAND_SRC/bluetooth-main.conf" "$TARGET/etc/bluetooth/main.conf"
fi
if [ -f "$BRAND_SRC/kova-radio-init.service" ]; then
    install -m 644 "$BRAND_SRC/kova-radio-init.service" \
        "$TARGET/etc/systemd/system/kova-radio-init.service"
fi

say "Configuring ZRAM and sysctl defaults..."
mkdir -p "$TARGET/etc/systemd" "$TARGET/etc/sysctl.d"
cat > "$TARGET/etc/systemd/zram-generator.conf" <<'EOF'
[zram0]
# Scale ZRAM with RAM on low-end machines, cap at 8 GiB on large hosts.
zram-size = min(ram, 8192)
compression-algorithm = zstd
swap-priority = 100
fs-type = swap
EOF
cat > "$TARGET/etc/sysctl.d/99-kova-mem.conf" <<'EOF'
vm.swappiness = 180
vm.watermark_boost_factor = 0
vm.watermark_scale_factor = 125
vm.page-cluster = 0
EOF

say "Configuring SDDM default session..."
mkdir -p "$TARGET/var/lib/sddm"
cat > "$TARGET/var/lib/sddm/state.conf" <<'EOF'
[Last]
Session=kova-hyprland.desktop
EOF
chmod 644 "$TARGET/var/lib/sddm/state.conf"
if [ "$TARGET" != "/" ] && command -v arch-chroot >/dev/null 2>&1; then
    arch-chroot "$TARGET" sh -c 'id sddm >/dev/null 2>&1 && chown -R sddm:sddm /var/lib/sddm' 2>/dev/null || true
fi

enable_service() {
    local svc="$1"
    if [ "$TARGET" = "/" ]; then
        if [ -f "/usr/lib/systemd/system/$svc" ] || [ -f "/etc/systemd/system/$svc" ]; then
            systemctl enable "$svc" >/dev/null 2>&1 || true
        fi
    else
        if [ -f "$TARGET/usr/lib/systemd/system/$svc" ] || [ -f "$TARGET/etc/systemd/system/$svc" ]; then
            arch-chroot "$TARGET" systemctl enable "$svc" >/dev/null 2>&1 || true
        fi
    fi
}

say "Enabling system services..."
for svc in NetworkManager.service bluetooth.service kova-radio-init.service \
           paccache.timer fstrim.timer systemd-timesyncd.service \
           systemd-resolved.service sddm.service; do
    enable_service "$svc"
done

# Keep resolv.conf pointing at systemd-resolved (used by NetworkManager).
if [ "$TARGET" != "/" ] || [ -L "$TARGET/etc/resolv.conf" ] || [ ! -e "$TARGET/etc/resolv.conf" ]; then
    rm -f "$TARGET/etc/resolv.conf"
    ln -sf /run/systemd/resolve/stub-resolv.conf "$TARGET/etc/resolv.conf"
fi

if [ -f "$TARGET/etc/default/grub" ]; then
    say "Branding GRUB defaults..."
    sed -i 's/^GRUB_DISTRIBUTOR=.*/GRUB_DISTRIBUTOR="KOVA"/' "$TARGET/etc/default/grub"
    sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=3/' "$TARGET/etc/default/grub"
fi

say "KOVA post-install complete."
