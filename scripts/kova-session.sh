#!/usr/bin/env bash
# KOVA session launcher — starts Hyprland or Niri with crash-guard and logging.
# Does NOT exec directly; pipes stderr to journald via systemd-cat.
# On compositor crash: stops respawning, shows exit status + logs, drops to interactive Zsh.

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

user_config() {
    local user_path="$1" system_path="$2"
    if [ -n "${HOME:-}" ] && [ -f "$HOME/$user_path" ]; then
        printf '%s\n' "$HOME/$user_path"
    else
        printf '%s\n' "$system_path"
    fi
}

if [ "$(id -u)" -eq 0 ]; then
    printf 'kova-session: refusing to start the Wayland desktop as root; log in as a regular user.\n' >&2
    exit 1
fi

is_virtual_machine() {
    if command -v systemd-detect-virt >/dev/null 2>&1; then
        local virt="$(systemd-detect-virt 2>/dev/null || true)"
        [ "$virt" != "none" ] && [ -n "$virt" ] && return 0
    fi
    return 1
}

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
software_mode=0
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
    export AQ_NO_ATOMIC=1
    export KOVA_ECO_MODE=1
    software_mode=1
fi

# Without a KMS device neither Hyprland nor Niri can create an output. Fail
# with an actionable message so the tty1 launcher can return to a shell.
# In practice, many VM environments (VirtualBox, WSL, etc.) have no /dev/dri
# but still run fine with Mesa's software rasterizer (llvmpipe). If software
# rendering flags have been exported (see WLR_RENDERER_ALLOW_SOFTWARE above),
# we proceed; otherwise we exit with a helpful message.
if ! compgen -G '/dev/dri/card*' >/dev/null; then
    if [ "${KOVA_SOFTWARE_RENDER:-}" = "0" ]; then
        # User explicitly disabled software render; exit with error
        printf 'kova-session: no DRM/KMS device (/dev/dri/card*) found.\n' >&2
        printf 'kova-session: Add "WLR_RENDERER_ALLOW_SOFTWARE=1" and retry, or\n' >&2
        printf 'kova-session: create /dev/dri/card0 for full hardware acceleration.\n' >&2
        exit 1
    fi
    # Software render mode (default in VMs): proceed with llvmpipe initialization
    printf 'kova-session: no DRM/KMS device detected; proceeding with software rendering.\n' >&2
fi

export XDG_CURRENT_DESKTOP="KOVA"
export XDG_SESSION_DESKTOP="kova"
export XDG_SESSION_TYPE="wayland"
export QT_QPA_PLATFORM="wayland"
export QT_QPA_PLATFORMTHEME="${QT_QPA_PLATFORMTHEME:-qt6ct}"
export GTK_THEME="${GTK_THEME:-Adwaita-dark}"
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
    # Start a permissive BlueZ pairing agent for headset/mouse/keyboard setup
    bluetoothctl --agent NoInputNoOutput >/dev/null 2>&1 &
}
start_bluetooth_agent

# Plymouth holds DRM/KMS master while the splash is visible. Release it and
# wait for plymouthd to drop the display immediately before exec so the Wayland
# compositor can take over the DRM device; keeping the splash alive until
# Quickshell loads would deadlock compositor startup.
release_plymouth
trap - EXIT

# Build the compositor command (without exec) so we can wrap it with systemd-cat
build_compositor_cmd() {
    case "$compositor" in
        niri)
            printf 'niri -c %s' "$(user_config .config/niri/config.kdl /usr/share/kova/compositor/niri.kdl)"
            ;;
        hyprland|*)
            local hyprland_config="$(user_config .config/hypr/hyprland.lua /usr/share/kova/compositor/hyprland.lua)"
            if [ "$software_mode" -eq 1 ] && [ -x /usr/local/bin/start-hyprland ]; then
                # VM/software path: KOVA wrapper runs kova-scan and applies safe
                # software rendering defaults before delegating to Hyprland's
                # official start-hyprland launcher.
                printf '/usr/local/bin/start-hyprland -- -c %s' "$hyprland_config"
            else
                printf '/usr/bin/start-hyprland -- -c %s' "$hyprland_config"
            fi
            ;;
    esac
}

COMPOSITOR_CMD="$(build_compositor_cmd)"

# Run compositor + Quickshell under systemd-cat so stderr goes to journald
# with the kova-session identifier. If compositor exits non-zero, we catch it,
# print diagnostics, and drop to an interactive shell.
run_session() {
    # Start Quickshell in background, also under systemd-cat
    if command -v qs >/dev/null 2>&1; then
        # shellcheck disable=SC2086
        systemd-cat --identifier=kova-session --stderr-priority=info \
            qs -c "$(user_config .config/quickshell/shell.qml /usr/share/kova/shell/shell.qml)" &
        QS_PID=$!
    fi

    # Run compositor under systemd-cat; this is the main process we wait on
    # shellcheck disable=SC2086
    systemd-cat --identifier=kova-session --stderr-priority=info \
        bash -c "$COMPOSITOR_CMD"
    COMPOSITOR_EXIT=$?

    # Compositor exited; kill Quickshell if we started it
    if [ -n "${QS_PID:-}" ] && kill -0 "$QS_PID" 2>/dev/null; then
        kill "$QS_PID" 2>/dev/null || true
        wait "$QS_PID" 2>/dev/null || true
    fi

    return $COMPOSITOR_EXIT
}

# Run the session with crash-guard
run_session
SESSION_EXIT=$?

# If we get here, compositor crashed or exited cleanly.
# Non-zero = crash; zero = intentional logout (we still drop to shell for consistency).
if [ "$SESSION_EXIT" -ne 0 ]; then
    printf '\n\033[1;31m[KOVA] Compositor exited with status %d.\033[0m\n' "$SESSION_EXIT"
else
    printf '\n\033[1;33m[KOVA] Compositor exited cleanly (status 0).\033[0m\n'
fi

# Print last 25 lines from kova-session journal
printf '\n\033[1;36m=== Last 25 lines from journalctl -b -t kova-session ===\033[0m\n'
journalctl -b -t kova-session -n 25 --no-pager 2>/dev/null || true

# Print recent kernel DRM warnings
printf '\n\033[1;36m=== Recent kernel DRM warnings (journalctl -b -k -p warning -n 10) ===\033[0m\n'
journalctl -b -k -p warning -n 10 --no-pager 2>/dev/null | grep -i drm || true

# Helpful hint
printf '\n\033[1;32mHint:\033[0m Run \033[1mkova doctor\033[0m to diagnose, or \033[1mkova logs\033[0m for full session logs.\n'
printf 'Dropping to interactive Zsh. Type \033[1mexit\033[0m to return to TTY login.\n\n'

# Drop to interactive Zsh
exec zsh -i