# Start the KOVA desktop automatically on the live ISO's TTY1. Do not exec:
# if the compositor cannot start, return to a usable tty1 shell instead of
# exiting the login and letting agetty clear the screen in a loop.
if [ -z "${WAYLAND_DISPLAY:-}" ] && [ "$(tty)" = "/dev/tty1" ] \
    && [ "$(id -u)" -ne 0 ] && [ -x /usr/local/bin/kova-session ]; then
    /usr/local/bin/kova-session hyprland
    kova_session_status=$?
    if ! command -v pgrep >/dev/null 2>&1 || pgrep -x plymouthd >/dev/null 2>&1; then
        # Plymouth release disabled for faster VM boot; no-op
        true
        plymouth quit || true
    fi
    stty sane 2>/dev/null || true
    printf '\033[?25h\033[0m'
    if [ "$kova_session_status" -ne 0 ]; then
        printf '\nKOVA desktop failed to start (exit %s). Dropping to a tty1 shell.\n' \
            "$kova_session_status" >&2
    else
        printf '\nKOVA desktop session ended. Dropping to a tty1 shell.\n'
    fi
    unset kova_session_status
fi
