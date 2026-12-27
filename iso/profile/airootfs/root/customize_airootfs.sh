#!/usr/bin/env bash
# Create an unprivileged live user. Hyprland refuses to run as root.
set -euo pipefail

LIVE_USER="kova"
LIVE_GROUPS=""
for group in wheel video audio input storage bluetooth seat render; do
    if getent group "$group" >/dev/null 2>&1; then
        LIVE_GROUPS="${LIVE_GROUPS:+$LIVE_GROUPS,}$group"
    fi
done

if ! id "$LIVE_USER" >/dev/null 2>&1; then
    useradd --create-home \
        ${LIVE_GROUPS:+--groups "$LIVE_GROUPS"} \
        --shell /usr/bin/zsh "$LIVE_USER"
fi
# Documented live-session password so the lock screen can authenticate.
printf '%s:%s\n' "$LIVE_USER" "kova" | chpasswd >/dev/null

install -d -m 0750 /etc/sudoers.d
printf '%s ALL=(ALL:ALL) NOPASSWD: ALL\n' "$LIVE_USER" \
    > /etc/sudoers.d/90-kova-live
chmod 0440 /etc/sudoers.d/90-kova-live
