#!/usr/bin/env bash
# Sync KOVA system templates that cannot be owned directly by the package
# (paths also managed by Arch packages or local administrator configuration)
# and refresh the KOVA Plymouth initramfs on installed systems.
# Runs from the KOVA pacman scriptlets, or against a test root via
# KOVA_SYNC_ROOT. Local edits are preserved and new templates are offered as
# <path>.kova-new (pacnew-style) instead of being overwritten.
set -euo pipefail

MODE="${1:---post-install}"
ROOT="${KOVA_SYNC_ROOT:-}"
ROOT="${ROOT%/}"
SRC="$ROOT/usr/share/kova"
ETC="$ROOT/etc"
TEMPLATES="$SRC/templates/etc"
STATE_FILE="$ROOT/var/lib/kova/etc-templates.sha256"

if [ ! -d "$SRC/branding" ]; then
    echo "kova-system-sync: missing $SRC/branding" >&2
    exit 1
fi

version=""
if [ -f "$SRC/version" ]; then
    version="$(tr -d '[:space:]' < "$SRC/version")"
fi

mkdir -p "$ETC"

state_hash() {
    local relative="$1"
    [ -f "$STATE_FILE" ] || return 1
    awk -v path="$relative" '$2 == path { print $1; exit }' "$STATE_FILE"
}

record_state() {
    local relative="$1" hash="$2" tmp
    mkdir -p "$(dirname "$STATE_FILE")"
    tmp="${STATE_FILE}.tmp"
    if [ -f "$STATE_FILE" ]; then
        awk -v path="$relative" '$2 != path' "$STATE_FILE" > "$tmp"
    else
        : > "$tmp"
    fi
    printf '%s  %s\n' "$hash" "$relative" >> "$tmp"
    mv "$tmp" "$STATE_FILE"
}

# Sync one template in a pacnew-style, non-destructive way:
# - missing destination: install the template
# - unchanged destination: no-op
# - destination still matches the previously shipped template: update it
# - locally modified destination: leave it alone and write <dest>.kova-new
# - os-release is an identity file regenerated from the template every time
sync_template() {
    local dest_rel="$1" legacy_rel="$2"
    local template="$TEMPLATES/$dest_rel"
    if [ ! -f "$template" ]; then
        template="$SRC/$legacy_rel"
    fi
    [ -f "$template" ] || return 0

    local dest="$ETC/$dest_rel"
    mkdir -p "$(dirname "$dest")"
    local template_hash dest_hash old_hash
    template_hash="$(sha256sum "$template" | awk '{print $1}')"

    if [ "$dest_rel" = "os-release" ]; then
        cp "$template" "$dest"
        if [ -n "$version" ]; then
            sed -i "s/^VERSION_ID=.*/VERSION_ID=\"$version\"/" "$dest"
        fi
        chmod 644 "$dest"
        return 0
    fi

    if [ "$dest_rel" = "pacman.d/kova-repo.conf" ]; then
        # Package upgrades track this file through pacman backup entries.
        # The bundle fallback only seeds it when missing and never replaces
        # administrator mirror/signing edits.
        if [ ! -e "$dest" ]; then
            install -m 644 "$template" "$dest"
        fi
        return 0
    fi

    if [ ! -e "$dest" ]; then
        install -m 644 "$template" "$dest"
        record_state "$dest_rel" "$template_hash"
        return 0
    fi

    dest_hash="$(sha256sum "$dest" | awk '{print $1}')"
    if [ "$dest_hash" = "$template_hash" ]; then
        record_state "$dest_rel" "$template_hash"
        rm -f "${dest}.kova-new"
        return 0
    fi

    old_hash="$(state_hash "$dest_rel" || true)"
    if [ -n "$old_hash" ] && [ "$old_hash" = "$dest_hash" ]; then
        install -m 644 "$template" "$dest"
        record_state "$dest_rel" "$template_hash"
        rm -f "${dest}.kova-new"
        return 0
    fi

    if [ ! -f "${dest}.kova-new" ] || ! cmp -s "$template" "${dest}.kova-new"; then
        install -m 644 "$template" "${dest}.kova-new"
    fi
    record_state "$dest_rel" "$template_hash"
}

sync_template "os-release" "branding/os-release"
sync_template "issue" "branding/issue"
sync_template "motd" "branding/motd"
sync_template "bluetooth/main.conf" "branding/bluetooth-main.conf"
sync_template "plymouth/plymouthd.conf" "branding/boot/plymouth/plymouthd.conf"
sync_template "xdg/mimeapps.list" "etc/mimeapps.list"
sync_template "kova/update.conf" "branding/update.conf"
sync_template "pacman.d/kova-repo.conf" "branding/kova-repo.conf"
for managed in \
    "skel/.zshrc" \
    "skel/.config/hypr/hyprland.lua" \
    "skel/.config/niri/config.kdl" \
    "skel/.config/kitty/kitty.conf" \
    "skel/.config/gtk-3.0/settings.ini" \
    "skel/.config/gtk-4.0/settings.ini" \
    "gtk-3.0/settings.ini" \
    "gtk-4.0/settings.ini" \
    "xdg/gtk-3.0/settings.ini" \
    "xdg/gtk-4.0/settings.ini" \
    "xdg/qt6ct/qt6ct.conf" \
    "xdg/qt6ct/colors/kova-dark.conf" \
    "pam.d/quickshell" \
    "dconf/profile/user" \
    "dconf/db/local.d/00-kova" \
    "systemd/system/kova-radio-init.service"; do
    sync_template "$managed" "$managed"
done
if [ -f "$ETC/systemd/system/kova-radio-init.service" ]; then
    mkdir -p "$ETC/systemd/system/multi-user.target.wants"
    ln -sf ../kova-radio-init.service \
        "$ETC/systemd/system/multi-user.target.wants/kova-radio-init.service"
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

refresh_desktop_caches() {
    # Only touch the live root, never a staging/test root.
    [ -z "$ROOT" ] || return 0
    if command -v dconf >/dev/null 2>&1 && [ -f "$ETC/dconf/db/local.d/00-kova" ]; then
        dconf update >/dev/null 2>&1 || true
    fi
    if command -v glib-compile-schemas >/dev/null 2>&1 \
        && [ -f /usr/share/glib-2.0/schemas/99_kova.gschema.override ]; then
        glib-compile-schemas /usr/share/glib-2.0/schemas >/dev/null 2>&1 || true
    fi
}
refresh_desktop_caches

if [ "$MODE" = "--post-install" ] || [ "$MODE" = "--refresh-initramfs" ]; then
    if [ -z "$ROOT" ] \
        && [ -f "$ETC/mkinitcpio.conf" ] \
        && [ ! -f "$ETC/mkinitcpio.conf.d/archiso.conf" ] \
        && command -v mkinitcpio >/dev/null 2>&1 \
        && grep -qE '^HOOKS=\(.*\bplymouth\b' "$ETC/mkinitcpio.conf"; then
        mkinitcpio -P || true
    fi
fi
