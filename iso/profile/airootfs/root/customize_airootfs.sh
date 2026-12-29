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

# Compile KOVA's dconf and GSettings dark-theme defaults so GTK3/GTK4 and
# libadwaita apps see them immediately in the live session and offline target.
if command -v dconf >/dev/null 2>&1 && [ -d /etc/dconf/db/local.d ]; then
    dconf update >/dev/null 2>&1 || true
fi
if command -v glib-compile-schemas >/dev/null 2>&1 \
    && [ -f /usr/share/glib-2.0/schemas/99_kova.gschema.override ]; then
    glib-compile-schemas /usr/share/glib-2.0/schemas >/dev/null 2>&1 || true
fi

# Trim non-runtime files before mkarchiso builds the EROFS image. Hardware
# firmware, locale-generation data (/usr/share/i18n), licenses, and package
# databases stay intact for the offline installer. Because the offline clone
# copies this root, the installed system inherits the same lean footprint.
echo "[KOVA] Pruning live root docs, headers, static libs, and non-English locales..."
for path in \
    /usr/share/man \
    /usr/share/doc \
    /usr/share/info \
    /usr/share/gtk-doc \
    /usr/share/help \
    /usr/share/gir-1.0 \
    /usr/share/vala \
    /usr/include; do
    rm -rf -- "$path"
done

if [ -d /usr/share/locale ]; then
    find /usr/share/locale -mindepth 1 -maxdepth 1 -type d \
        ! -name 'en*' ! -name 'C*' -exec rm -rf -- {} +
fi
# Qt gets built-in English strings when translation packs are absent.
rm -rf -- /usr/share/qt6/translations

for libdir in /usr/lib /usr/lib64; do
    [ -d "$libdir" ] || continue
    find "$libdir" -type f -name '*.a' -delete
done
for pydir in /usr/lib/python*; do
    [ -d "$pydir" ] || continue
    rm -rf -- "$pydir"/config-* "$pydir/idlelib" "$pydir/turtledemo"
done

for root in /usr/lib /usr/share; do
    [ -d "$root" ] || continue
    find "$root" -type d -name __pycache__ -prune -exec rm -rf -- {} +
    find "$root" -type f \( -name '*.pyc' -o -name '*.pyo' \) -delete
done
