# Start the KOVA desktop automatically on any TTY (tty1-tty3). Do not exec:
# if the compositor cannot start, return to a usable tty shell instead of
# exiting the login and letting agetty clear the screen in a loop.
if [ -z "${WAYLAND_DISPLAY:-}" ] && { [ "$(tty)" = "/dev/tty1" ] || [ "$(tty)" = "/dev/tty2" ] || [ "$(tty)" = "/dev/tty3" ]; } \
    && [ "$(id -u)" -ne 0 ] && [ -x /usr/local/bin/kova-session ]; then
    /usr/local/bin/kova-session hyprland
    kova_session_status=$?
    if ! command -v pgrep >/dev/null 2>&1 || pgrep -x plymouthd >/dev/null 2>&1; then
        if command -v plymouth >/dev/null 2>&1; then
            if plymouth quit >/dev/null 2>&1; then
                if command -v timeout >/dev/null 2>&1; then
                    timeout 5 plymouth --wait >/dev/null 2>&1 || true
                else
                    plymouth --wait >/dev/null 2>&1 || true
                fi
            elif command -v sudo >/dev/null 2>&1; then
                sudo -n /usr/bin/plymouth quit >/dev/null 2>&1 || true
                if command -v timeout >/dev/null 2>&1; then
                    timeout 5 sudo -n /usr/bin/plymouth --wait >/dev/null 2>&1 || true
                else
                    sudo -n /usr/bin/plymouth --wait >/dev/null 2>&1 || true
                fi
            fi
        fi
    fi
    stty sane 2>/dev/null || true
    printf '\033[?25h\033[0m'
    if [ "$kova_session_status" -ne 0 ]; then
        printf '\nKOVA desktop failed to start (exit %s). Dropping to a tty shell.\n' \
            "$kova_session_status" >&2
    else
        printf '\nKOVA desktop session ended. Dropping to a tty shell.\n'
    fi
    unset kova_session_status
fi
