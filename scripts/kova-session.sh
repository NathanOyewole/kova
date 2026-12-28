#!/usr/bin/env bash
# KOVA session launcher — starts Hyprland or Niri with the KOVA configuration.
set -euo pipefail

compositor="${1:-hyprland}"

release_plymouth() {
    if command -v pgrep >/dev/null 2>&1; then
        pgrep -x plymouthd >/dev/null 2>&1 || return 0
    fi
    command -v plymouth >/dev/null 2>&1 || return 0
    if plymouth quit >/dev/null 2>&1; then
        if command -v timeout >/dev/null 2>&1; then
            timeout 5 plymouth --wait >/dev/null 2>&1 || true
        else
            plymouth --wait >/dev/null 2>&1 || true
        fi
        return 0
    fi
    if command -v sudo >/dev/null 2>&1; then
        sudo -n /usr/bin/plymouth quit >/dev/null 2>&1 || true
        if command -v timeout >/dev/null 2>&1; then
            timeout 5 sudo -n /usr/bin/plymouth --wait >/dev/null 2>&1 || true
        else
            sudo -n /usr/bin/plymouth --wait >/dev/null 2>&1 || true
        fi
    fi
}

# Never leave the graphical splash covering the tty if early setup exits.
trap release_plymouth EXIT

# Resolve the adaptive hardware profile before the compositor and shell start.
# Environment override wins, then ~/.config/kova/profile, then /etc/kova/profile.
resolve_profile() {
    local value="${KOVA_PROFILE:-}"
    if [ -z "$value" ] && [ -n "${HOME:-}" ] && [ -r "$HOME/.config/kova/profile" ]; then
        value="$(head -n 1 "$HOME/.config/kova/profile" | tr -d '[:space:]')"
    fi
    if [ -z "$value" ] && [ -r /etc/kova/profile ]; then
        value="$(head -n 1 /etc/kova/profile | tr -d '[:space:]')"
    fi
    case "$value" in
        eco|balanced|performance|auto) printf '%s\n' "$value" ;;
        *) printf 'auto\n' ;;
    esac
}
export KOVA_PROFILE="$(resolve_profile)"

if [ "$(id -u)" -eq 0 ]; then
    printf 'kova-session: refusing to start the Wayland desktop as root; log in as a regular user.\n' >&2
    exit 1
fi

is_virtualbox() {
    if command -v systemd-detect-virt >/dev/null 2>&1; then
        [ "$(systemd-detect-virt 2>/dev/null || true)" = "oracle" ] && return 0
    fi
    grep -qi 'virtualbox' /sys/class/dmi/id/product_name /sys/class/dmi/id/sys_vendor 2>/dev/null
}

# VirtualBox's VMSVGA 3D path is unreliable with Wayland/Hyprland. Prefer
# Mesa's software rasterizer there, and respect the Settings panel toggle
# (~/.config/kova/software-render). KOVA_SOFTWARE_RENDER=0 disables forcing.
software_requested=0
if [ -n "${HOME:-}" ] && [ -f "$HOME/.config/kova/software-render" ]; then
    software_requested=1
fi
if [ "${KOVA_SOFTWARE_RENDER:-auto}" != "0" ] \
    && { is_virtualbox || [ "$software_requested" -eq 1 ]; }; then
    export LIBGL_ALWAYS_SOFTWARE=1
    export GALLIUM_DRIVER=llvmpipe
    export QT_QUICK_BACKEND=software
    export WLR_RENDERER_ALLOW_SOFTWARE=1
    export WLR_NO_HARDWARE_CURSORS=1
    # Use start-hyprland wrapper for VM compatibility; it handles environment
    # setup and error reporting before invoking Hyprland.
    exec /usr/local/bin/start-hyprland "$(user_config .config/hypr/hyprland.conf /usr/share/kova/compositor/hyprland.conf)"
fi

# Without a KMS device neither Hyprland nor Niri can create an output. Fail
# with an actionable message so the tty1 launcher can return to a shell.
if ! compgen -G '/dev/dri/card*' >/dev/null; then
    printf 'kova-session: no DRM/KMS device (/dev/dri/card*) found.\n' >&2
    if is_virtualbox; then
        printf 'kova-session: VirtualBox VMSVGA may have failed to initialize; set Graphics Controller to VBoxSVGA (3D Acceleration off) and reboot, or use this TTY shell.\n' >&2
    fi
    exit 1
fi

export XDG_CURRENT_DESKTOP="KOVA"
export XDG_SESSION_DESKTOP="kova"
export XDG_SESSION_TYPE="wayland"
export QT_QPA_PLATFORM="wayland"
export MOZ_ENABLE_WAYLAND="1"
export ELECTRON_OZONE_PLATFORM_HINT="auto"

if [ -z "${XDG_RUNTIME_DIR:-}" ]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
    mkdir -p "$XDG_RUNTIME_DIR"
    chmod 700 "$XDG_RUNTIME_DIR" 2>/dev/null || true
fi

# Ensure a session D-Bus bus exists when launched from a TTY.
if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -z "${KOVA_DBUS_WRAPPED:-}" ] \
    && command -v dbus-run-session >/dev/null 2>&1; then
    export KOVA_DBUS_WRAPPED=1
    exec dbus-run-session -- "$0" "$@"
fi

start_bluetooth_agent() {
    command -v bluetoothctl >/dev/null 2>&1 || return 0
    if pgrep -f '[b]luetoothctl --agent NoInputNoOutput' >/dev/null 2>&1; then
        return 0
    fi
    # Keep a permissive BlueZ pairing agent alive for the desktop session so
    # headless devices (headsets, mice, keyboards) can be paired from the shell.
    (
        while true; do
            tail -f /dev/null | bluetoothctl --agent NoInputNoOutput >/dev/null 2>&1
            sleep 3
        done
    ) &
}
start_bluetooth_agent

user_config() {
    # Prefer the user's copy so edits in ~/.config work, falling back to the
    # system config shipped in /usr/share/kova.
    local user_path="$1" system_path="$2"
    if [ -n "${HOME:-}" ] && [ -f "$HOME/$user_path" ]; then
        printf '%s\n' "$HOME/$user_path"
    else
        printf '%s\n' "$system_path"
    fi
}

# Plymouth holds DRM/KMS master while the splash is visible. Release it and
# wait for plymouthd to drop the display immediately before exec so the Wayland
# compositor can take over the DRM device; keeping the splash alive until
# Quickshell loads would deadlock compositor startup. The tty fallback in
# .zprofile remains visible if exec fails.
release_plymouth
trap - EXIT

case "$compositor" in
    niri)
        exec niri -c "$(user_config .config/niri/config.kdl /usr/share/kova/compositor/niri.kdl)"
        ;;
    hyprland|*)
        exec Hyprland -c "$(user_config .config/hypr/hyprland.conf /usr/share/kova/compositor/hyprland.conf)"
        ;;
esac
