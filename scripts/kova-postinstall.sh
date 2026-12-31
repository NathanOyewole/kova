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
warn() { printf 'warning: %s\n' "$*" >&2; }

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
    rm -rf "$TARGET/usr/share/kova/local"
    copy_item "usr/libexec/kova"
    copy_item "usr/local/bin/kova"
    copy_item "usr/local/bin/kova-session"
    copy_item "usr/local/bin/kova-wallpaper"
    copy_item "usr/local/bin/kova-apply"
    copy_item "usr/local/bin/kova-wall"
    copy_item "usr/local/bin/kova-theme"
    copy_item "usr/local/bin/kova-pack"
    copy_item "usr/local/bin/kova-pkg"
    copy_item "usr/local/bin/kova-welcome-check"
    copy_item "usr/local/bin/kova-hello"
    copy_item "usr/local/bin/kova-doctor"
    copy_item "usr/local/bin/start-hyprland"
    copy_item "usr/local/bin/kova-install"
    copy_item "usr/local/bin/kova-postinstall"
    copy_item "usr/local/bin/kova-screenshot"
    copy_item "usr/local/bin/kova-install-helium"
    copy_item "usr/local/bin/kova-scan"
    copy_item "usr/share/glib-2.0/schemas/99_kova.gschema.override"
    if [ ! -x "$TARGET/opt/helium-browser-bin/helium-wrapper" ]; then
        copy_item "opt/helium-browser-bin"
        copy_item "usr/bin/helium-browser"
        copy_item "usr/share/applications/helium.desktop"
        copy_item "usr/share/icons/hicolor/256x256/apps/helium-browser.png"
        copy_item "usr/share/pixmaps/helium-browser.png"
    fi
    copy_item "etc/sddm.conf.d/10-kova.conf"
    copy_item "etc/systemd/zram-generator.conf"
    copy_item "etc/sysctl.d/99-kova-mem.conf"
    copy_item "usr/share/wayland-sessions/kova-hyprland.desktop"
    copy_item "usr/share/wayland-sessions/kova-niri.desktop"
    copy_item "usr/share/applications/kova-install.desktop"
    copy_item "usr/share/applications/kova-welcome.desktop"
    copy_item "usr/share/icons/hicolor/scalable/apps/kova.svg"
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
        || say "Helium install failed; run kova-install-helium later."
fi

say "Writing KOVA identity..."
# os-release, issue, motd, mimeapps.list, pacman repo config, and desktop
# defaults are installed from versioned templates by kova-system-sync below so
# administrator edits are preserved with .kova-new candidates on updates.
HOSTNAME_VALUE="${KOVA_HOSTNAME:-}"
if [ -z "$HOSTNAME_VALUE" ] && [ -f "$TARGET/etc/hostname" ]; then
    HOSTNAME_VALUE="$(tr -d '[:space:]' < "$TARGET/etc/hostname")"
fi
HOSTNAME_VALUE="${HOSTNAME_VALUE:-kova}"
printf '%s\n' "$HOSTNAME_VALUE" > "$TARGET/etc/hostname"
cat > "$TARGET/etc/hosts" <<EOF
127.0.0.1 localhost
::1 localhost
127.0.1.1 ${HOSTNAME_VALUE}.localdomain ${HOSTNAME_VALUE}
EOF

say "Configuring Plymouth startup splash..."
PLYMOUTH_SRC="$BRAND_SRC/boot/plymouth/kova"
PLYMOUTH_DST="$TARGET/usr/share/plymouth/themes/kova"
if [ -d "$PLYMOUTH_SRC" ]; then
    mkdir -p "$TARGET/usr/share/plymouth/themes"
    rm -rf "$PLYMOUTH_DST"
    cp -a "$PLYMOUTH_SRC" "$PLYMOUTH_DST"
else
    warn "Plymouth theme assets missing from $BRAND_SRC"
fi

# Live images mask the stock Plymouth quit units so only kova-session controls
# the handoff; installed systems must use the stock handoff into SDDM instead.
for unit in plymouth-quit.service plymouth-quit-wait.service; do
    if [ -L "$TARGET/etc/systemd/system/$unit" ] \
        && [ "$(readlink "$TARGET/etc/systemd/system/$unit")" = "/dev/null" ]; then
        rm -f "$TARGET/etc/systemd/system/$unit"
    fi
done

if [ -f "$TARGET/etc/mkinitcpio.conf" ]; then
    if ! grep -qE '^HOOKS=\(.*\bplymouth\b' "$TARGET/etc/mkinitcpio.conf"; then
        if grep -qE '^HOOKS=\(.*\budev\b' "$TARGET/etc/mkinitcpio.conf"; then
            sed -i -E '/^HOOKS=\(/ s/\budev\b/udev plymouth/' \
                "$TARGET/etc/mkinitcpio.conf"
        elif grep -qE '^HOOKS=\(.*\bsystemd\b' "$TARGET/etc/mkinitcpio.conf"; then
            sed -i -E '/^HOOKS=\(/ s/\bsystemd\b/systemd plymouth/' \
                "$TARGET/etc/mkinitcpio.conf"
        else
            sed -i -E '/^HOOKS=\(/ s/^HOOKS=\(/HOOKS=(plymouth /' \
                "$TARGET/etc/mkinitcpio.conf"
        fi
    fi
else
    warn "mkinitcpio.conf not found; Plymouth hook not added"
fi

say "Synchronizing KOVA configuration templates..."
if [ -x "$TARGET/usr/libexec/kova/kova-system-sync" ]; then
    if [ "$TARGET" = "/" ]; then
        /usr/libexec/kova/kova-system-sync --config-only || warn "template sync reported issues"
    else
        KOVA_SYNC_ROOT="$TARGET" \
            "$TARGET/usr/libexec/kova/kova-system-sync" --config-only \
            || warn "template sync reported issues"
    fi
fi

# Compile dconf/GSettings defaults for target roots; the live root path is
# refreshed directly by kova-system-sync.
if [ "$TARGET" != "/" ]; then
    if command -v arch-chroot >/dev/null 2>&1; then
        arch-chroot "$TARGET" sh -c '
            if command -v dconf >/dev/null 2>&1 && [ -d /etc/dconf/db/local.d ]; then
                dconf update || true
            fi
            if command -v glib-compile-schemas >/dev/null 2>&1 && [ -d /usr/share/glib-2.0/schemas ]; then
                glib-compile-schemas /usr/share/glib-2.0/schemas || true
            fi
        ' 2>/dev/null || warn "could not refresh target desktop caches"
    fi
fi

# Make sure the installer delivered every file the desktop session needs.
for required in \
    usr/share/kova/shell/shell.qml \
    usr/share/kova/compositor/hyprland.lua \
    usr/share/kova/compositor/niri.kdl \
    usr/local/bin/kova \
    usr/local/bin/kova-session \
    usr/local/bin/kova-wallpaper \
    usr/local/bin/kova-apply \
    usr/local/bin/kova-wall \
    usr/local/bin/kova-theme \
    usr/local/bin/kova-pack \
    usr/local/bin/kova-pkg \
    usr/local/bin/kova-welcome-check \
    usr/local/bin/kova-hello \
    usr/local/bin/kova-doctor \
    usr/share/kova/bundles/starter.json \
    usr/share/applications/kova-welcome.desktop \
    usr/local/bin/start-hyprland \
    usr/local/bin/kova-screenshot \
    usr/local/bin/kova-install-helium \
    usr/libexec/kova/kova-telemetry \
    usr/libexec/kova/kova-system-sync \
    usr/libexec/kova/kova-radio-init \
    usr/libexec/kova/kova-config-validator \
    usr/local/bin/kova-scan \
    usr/share/kova/templates/etc/os-release \
    usr/share/kova/templates/etc/skel/.config/hypr/hyprland.lua \
    usr/share/kova/templates/etc/skel/.config/niri/config.kdl \
    usr/share/kova/templates/etc/skel/.config/fastfetch/config.jsonc \
    etc/pacman.d/kova-repo.conf \
    etc/gtk-3.0/settings.ini \
    etc/gtk-4.0/settings.ini \
    etc/xdg/gtk-3.0/settings.ini \
    etc/xdg/gtk-4.0/settings.ini \
    etc/xdg/qt6ct/qt6ct.conf \
    etc/xdg/qt6ct/colors/kova-dark.conf \
    etc/pam.d/quickshell \
    etc/dconf/profile/user \
    etc/dconf/db/local.d/00-kova \
    usr/share/glib-2.0/schemas/99_kova.gschema.override \
    usr/share/wayland-sessions/kova-hyprland.desktop \
    usr/share/wayland-sessions/kova-niri.desktop \
    usr/share/icons/hicolor/scalable/apps/kova.svg \
    usr/share/plymouth/themes/kova/kova.plymouth \
    usr/share/plymouth/themes/kova/kova.script \
    usr/share/plymouth/themes/kova/mark.png \
    usr/share/plymouth/themes/kova/wordmark.png \
    usr/share/plymouth/themes/kova/descriptor.png \
    usr/share/plymouth/themes/kova/track.png \
    usr/share/plymouth/themes/kova/progress.png \
    etc/plymouth/plymouthd.conf \
    etc/xdg/mimeapps.list \
    etc/skel/.zshrc \
    etc/skel/.config/fastfetch/config.jsonc; do
    [ -e "$TARGET/$required" ] || {
        echo "kova-postinstall: missing $required after copy" >&2
        exit 1
    }
done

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
    local svc="$1" rc=0
    if [ "$TARGET" = "/" ]; then
        if [ -f "/usr/lib/systemd/system/$svc" ] || [ -f "/etc/systemd/system/$svc" ]; then
            systemctl enable "$svc" >/dev/null 2>&1 || rc=$?
        else
            warn "service unit not found: $svc"
            return 0
        fi
    else
        if [ -f "$TARGET/usr/lib/systemd/system/$svc" ] || [ -f "$TARGET/etc/systemd/system/$svc" ]; then
            arch-chroot "$TARGET" systemctl enable "$svc" >/dev/null 2>&1 || rc=$?
        else
            warn "service unit not found: $svc"
            return 0
        fi
    fi
    [ "$rc" -eq 0 ] || warn "could not enable $svc"
}

say "Enabling system services..."
for svc in NetworkManager.service bluetooth.service kova-radio-init.service \
           paccache.timer fstrim.timer systemd-timesyncd.service \
           systemd-resolved.service sddm.service; do
    enable_service "$svc"
done

# OpenSSH is installed for on-demand use, but sshd must remain disabled on
# installed targets. Never add sshd.service to the enable list above.
for svc in sshd.service sshd.socket; do
    if [ "$TARGET" = "/" ]; then
        systemctl disable "$svc" >/dev/null 2>&1 || true
    else
        arch-chroot "$TARGET" systemctl disable "$svc" >/dev/null 2>&1 || true
        rm -f "$TARGET/etc/systemd/system/multi-user.target.wants/$svc" \
              "$TARGET/etc/systemd/system/sockets.target.wants/$svc"
    fi
done

# Keep resolv.conf pointing at systemd-resolved (used by NetworkManager).
if [ "$TARGET" != "/" ] || [ -L "$TARGET/etc/resolv.conf" ] || [ ! -e "$TARGET/etc/resolv.conf" ]; then
    rm -f "$TARGET/etc/resolv.conf"
    ln -sf /run/systemd/resolve/stub-resolv.conf "$TARGET/etc/resolv.conf"
fi

append_grub_cmdline_param() {
    local param="$1" file="$2" line
    line="$(grep -E '^GRUB_CMDLINE_LINUX_DEFAULT=' "$file" | tail -n 1 || true)"
    if printf '%s\n' "$line" | grep -qE "(^|[[:space:]\"=])${param}([[:space:]\"=]|$)"; then
        return 0
    fi
    if [ -n "$line" ]; then
        sed -i -E "s|^(GRUB_CMDLINE_LINUX_DEFAULT=\")([^\"]*)(\")|\1\2 ${param}\3|" "$file"
    else
        printf 'GRUB_CMDLINE_LINUX_DEFAULT="%s"\n' "$param" >> "$file"
    fi
}

if [ -f "$TARGET/etc/default/grub" ]; then
    say "Branding GRUB defaults..."
    sed -i 's/^GRUB_DISTRIBUTOR=.*/GRUB_DISTRIBUTOR="KOVA"/' "$TARGET/etc/default/grub"
    sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=3/' "$TARGET/etc/default/grub"
    append_grub_cmdline_param quiet "$TARGET/etc/default/grub"
    append_grub_cmdline_param splash "$TARGET/etc/default/grub"
    GRUB_THEME_PATH="/usr/share/kova/branding/boot/grub/kova/theme.txt"
    if [ -f "$TARGET$GRUB_THEME_PATH" ]; then
        if grep -q '^GRUB_THEME=' "$TARGET/etc/default/grub"; then
            sed -i "s|^GRUB_THEME=.*|GRUB_THEME=\"$GRUB_THEME_PATH\"|" "$TARGET/etc/default/grub"
        else
            printf '\nGRUB_THEME="%s"\n' "$GRUB_THEME_PATH" >> "$TARGET/etc/default/grub"
        fi
    else
        warn "GRUB theme missing at $GRUB_THEME_PATH; keeping default GRUB appearance"
    fi
fi

say "KOVA post-install complete."
