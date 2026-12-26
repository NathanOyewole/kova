# Start the KOVA desktop automatically on the live ISO's TTY1.
if [ -z "${WAYLAND_DISPLAY:-}" ] && [ "$(tty)" = "/dev/tty1" ] \
    && [ "$(id -u)" -ne 0 ] && [ -x /usr/local/bin/kova-session ]; then
    exec /usr/local/bin/kova-session hyprland
fi
