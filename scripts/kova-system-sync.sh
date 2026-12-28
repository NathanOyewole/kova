#!/usr/bin/env bash
# Sync KOVA system files that cannot be owned directly by the package
# (paths also managed by Arch packages or user configuration) and refresh the
# KOVA Plymouth initramfs on installed systems.
# Runs from the kova-system pacman scriptlets, or against a test root via
# KOVA_SYNC_ROOT.
set -euo pipefail

MODE="${1:---post-install}"
ROOT="${KOVA_SYNC_ROOT:-}"
ROOT="${ROOT%/}"
SRC="$ROOT/usr/share/kova"
ETC="$ROOT/etc"

if [ ! -d "$SRC/branding" ]; then
    echo "kova-system-sync: missing $SRC/branding" >&2
    exit 1
fi

version=""
if [ -f "$SRC/version" ]; then
    version="$(tr -d '[:space:]' < "$SRC/version")"
fi

mkdir -p "$ETC"
if [ -f "$SRC/branding/os-release" ]; then
    rm -f "$ETC/os-release"
    cp "$SRC/branding/os-release" "$ETC/os-release"
    if [ -n "$version" ]; then
        sed -i "s/^VERSION_ID=.*/VERSION_ID=\"$version\"/" "$ETC/os-release"
    fi
fi

sync_etc() {
    local dest="$1" source="$2"
    if [ ! -f "$SRC/$source" ]; then
        return 0
    fi
    mkdir -p "$(dirname "$ETC/$dest")"
    install -m 644 "$SRC/$source" "$ETC/$dest"
}

sync_etc "issue" "branding/issue"
sync_etc "motd" "branding/motd"
sync_etc "bluetooth/main.conf" "branding/bluetooth-main.conf"
sync_etc "plymouth/plymouthd.conf" "branding/boot/plymouth/plymouthd.conf"
sync_etc "xdg/mimeapps.list" "etc/mimeapps.list"

mkdir -p "$ETC/kova"
if [ ! -e "$ETC/kova/update.conf" ] && [ -f "$SRC/branding/update.conf" ]; then
    install -m 644 "$SRC/branding/update.conf" "$ETC/kova/update.conf"
fi

# Ensure the KOVA package repository is enabled in pacman.conf.
if [ -f "$ETC/pacman.d/kova-repo.conf" ] && [ -f "$ETC/pacman.conf" ]; then
    if ! grep -qE '^[[:space:]]*Include[[:space:]]*=[[:space:]]*/etc/pacman\.d/kova-repo\.conf[[:space:]]*$' \
        "$ETC/pacman.conf"; then
        # Avoid gluing the Include line to an existing final line.
        [ -z "$(tail -c 1 "$ETC/pacman.conf" 2>/dev/null || true)" ] || printf '\n' >> "$ETC/pacman.conf"
        printf '\nInclude = /etc/pacman.d/kova-repo.conf\n' >> "$ETC/pacman.conf"
    fi
fi

if [ "$MODE" = "--post-install" ] || [ "$MODE" = "--refresh-initramfs" ]; then
    if [ -z "$ROOT" ] \
        && [ -f "$ETC/mkinitcpio.conf" ] \
        && [ ! -f "$ETC/mkinitcpio.conf.d/archiso.conf" ] \
        && command -v mkinitcpio >/dev/null 2>&1 \
        && grep -qE '^HOOKS=\(.*\bplymouth\b' "$ETC/mkinitcpio.conf"; then
        mkinitcpio -P || true
    fi
fi
