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
USER_STATE_FILE="$ROOT/var/lib/kova/user-templates.sha256"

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
    "skel/.config/fastfetch/config.jsonc" \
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

# Promote a newer .pacnew or .kova-new file (if present) for /etc/skel/.zshrc.
promote_pacnew_configs() {
    [ -z "$ROOT" ] || return 0
    local base="/etc/skel/.zshrc"
    local pacnew="/etc/skel/.zshrc.pacnew"
    local kovanew="/etc/skel/.zshrc.kova-new"

    if [ -f "$pacnew" ] && [ "$pacnew" -nt "$base" ]; then
        cp -f "$pacnew" "$base"
        echo "[KOVA] Promoted .zshrc.pacnew (newer)"
    fi
    if [ -f "$kovanew" ] && [ "$kovanew" -nt "$base" ]; then
        cp -f "$kovanew" "$base"
        echo "[KOVA] Promoted .zshrc.kova-new (newer)"
    fi
    # Clean up stale files
    [ -f "$pacnew" ] && rm -f "$pacnew"
    [ -f "$kovanew" ] && rm -f "$kovanew"
}

refresh_desktop_caches

# Sync user configs from /etc/skel templates to each user's home directory.
# Uses pacnew-style: creates <file>.kova-new if local edits exist.
sync_user_configs() {
    [ -z "$ROOT" ] || return 0
    [ -d "/etc/skel" ] || return 0

    local skel_root="/etc/skel"
    mkdir -p "$ROOT/var/lib/kova"

    # Iterate over user home directories
    for home in /home/* /root; do
        [ -d "$home" ] || continue
        local user=$(basename "$home")

        # Skip if home is not a regular user (system users often have /home but not 1000+ uid)
        if [ "$user" = "lost+found" ] || [ "$user" = "kova" ]; then
            continue
        fi

        # Find all template files in /etc/skel
        find "$skel_root" -type f | while IFS= read -r skel_file; do
            # Get relative path from /etc/skel
            local rel="${skel_file#$skel_root/}"
            local user_file="$home/${rel#/}"
            local user_dir=$(dirname "$user_file")

            mkdir -p "$user_dir"

            # Compute hashes
            local template_hash=$(sha256sum "$skel_file" 2>/dev/null | awk '{print $1}')
            local user_hash=""
            [ -f "$user_file" ] && user_hash=$(sha256sum "$user_file" 2>/dev/null | awk '{print $1}')

            if [ -z "$user_hash" ]; then
                # User doesn't have the file - install template
                install -m 644 "$skel_file" "$user_file"
                echo "[KOVA] Installed $rel for user $user"
            elif [ "$user_hash" = "$template_hash" ]; then
                # Already in sync
                :
            else
                # Check if user's file matches a previously shipped version
                local old_hash=""
                if [ -f "$USER_STATE_FILE" ]; then
                    old_hash=$(awk -v path="$user:$rel" '$2 == path { print $1; exit }' "$USER_STATE_FILE")
                fi

                if [ -n "$old_hash" ] && [ "$old_hash" = "$user_hash" ]; then
                    # User's file matches old template - update it
                    install -m 644 "$skel_file" "$user_file"
                    echo "[KOVA] Updated $rel for user $user (was matching old template)"
                else
                    # User has local modifications - create .kova-new
                    if [ ! -f "${user_file}.kova-new" ] || ! cmp -s "$skel_file" "${user_file}.kova-new"; then
                        install -m 644 "$skel_file" "${user_file}.kova-new"
                        echo "[KOVA] New template available for $rel (saved as $user_file.kova-new)"
                    fi
                fi
            fi
        done
    done
}

if [ "$MODE" = "--post-install" ] || [ "$MODE" = "--refresh-initramfs" ]; then
    promote_pacnew_configs
    if [ -z "$ROOT" ] \
        && [ -f "$ETC/mkinitcpio.conf" ] \
        && [ ! -f "$ETC/mkinitcpio.conf.d/archiso.conf" ] \
        && command -v mkinitcpio >/dev/null 2>&1 \
        && grep -qE '^HOOKS=\(.*\bplymouth\b' "$ETC/mkinitcpio.conf"; then
        mkinitcpio -P || true
    fi
    # Sync user configs for all existing users
    sync_user_configs
fi

if [ "$MODE" = "--sync-users" ]; then
    sync_user_configs
fi
