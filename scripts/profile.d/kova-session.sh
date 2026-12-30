#!/usr/bin/env bash
# KOVA desktop auto-start on TTY login (TTY1-tty3).
# Pipes compositor + Quickshell stderr to journald via systemd-cat.
# On compositor crash: stops respawning, shows exit status + logs, drops to Zsh.
# VM software rendering fallbacks (WLR_RENDERER_ALLOW_SOFTWARE, etc.) scoped to VirtualBox.

set -euo pipefail

# Only run once per TTY
if [ -n "${KOVA_SESSION_STARTED:-}" ]; then
    return 0
fi
export KOVA_SESSION_STARTED=1

# VM detection: export software rendering flags if inside VirtualBox
if command -v systemd-detect-virt >/dev/null 2>&1; then
    VIRT="$(systemd-detect-virt 2>/dev/null || true)"
    if [ "$VIRT" = "oracle" ] || grep -qi 'virtualbox' /sys/class/dmi/id/product_name /sys/class/dmi/id/sys_vendor 2>/dev/null; then
        export LIBGL_ALWAYS_SOFTWARE=1
        export GALLIUM_DRIVER=llvmpipe
        export QT_QUICK_BACKEND=software
        export WLR_RENDERER_ALLOW_SOFTWARE=1
        export WLR_NO_HARDWARE_CURSORS=1
        export AQ_NO_ATOMIC=1
    fi
fi

# Launch KOVA session on TTY1-tty3 if no Wayland display yet
TTY="$(tty)"
if [ -z "${WAYLAND_DISPLAY:-}" ] && { [ "$TTY" = "/dev/tty1" ] || [ "$TTY" = "/dev/tty2" ] || [ "$TTY" = "/dev/tty3" ]; }; then
    /usr/local/bin/kova-session hyprland
fi