#!/usr/bin/env bash
# Stage KOVA configuration templates and (optionally) package-owned defaults
# into a package root, live root, or update bundle root.
# Usage: kova-stage-config.sh REPO_ROOT TARGET_ROOT [--templates-only|--with-etc]
set -euo pipefail

REPO_ROOT="${1:?usage: kova-stage-config.sh REPO_ROOT TARGET_ROOT [--templates-only|--with-etc]}"
TARGET_ROOT="${2:?usage: kova-stage-config.sh REPO_ROOT TARGET_ROOT [--templates-only|--with-etc]}"
MODE="${3:---with-etc}"

case "$MODE" in
    --templates-only|--with-etc) ;;
    *)
        echo "kova-stage-config: unknown mode: $MODE" >&2
        exit 2
        ;;
esac

ETC_SRC="$REPO_ROOT/iso/profile/airootfs/etc"
TEMPLATES="$TARGET_ROOT/usr/share/kova/templates/etc"
mkdir -p "$TEMPLATES"

copy_template() {
    local relative="$1" source="$2"
    [ -f "$source" ] || {
        echo "kova-stage-config: missing source: $source" >&2
        exit 1
    }
    install -Dm644 "$source" "$TEMPLATES/$relative"
}

copy_template "os-release" "$REPO_ROOT/branding/os-release"
copy_template "issue" "$REPO_ROOT/branding/issue"
copy_template "motd" "$REPO_ROOT/branding/motd"
copy_template "bluetooth/main.conf" "$REPO_ROOT/branding/bluetooth-main.conf"
copy_template "plymouth/plymouthd.conf" "$REPO_ROOT/branding/boot/plymouth/plymouthd.conf"
copy_template "kova/update.conf" "$REPO_ROOT/branding/update.conf"
copy_template "pacman.d/kova-repo.conf" "$REPO_ROOT/branding/kova-repo.conf"
copy_template "xdg/mimeapps.list" "$ETC_SRC/xdg/mimeapps.list"
copy_template "skel/.zshrc" "$ETC_SRC/skel/.zshrc"
copy_template "skel/.config/hypr/hyprland.lua" "$REPO_ROOT/compositor/hyprland.lua"
copy_template "skel/.config/niri/config.kdl" "$REPO_ROOT/compositor/niri.kdl"
copy_template "skel/.config/kitty/kitty.conf" "$REPO_ROOT/compositor/kitty.conf"
copy_template "skel/.config/fastfetch/config.jsonc" "$ETC_SRC/skel/.config/fastfetch/config.jsonc"
copy_template "skel/.config/gtk-3.0/settings.ini" "$ETC_SRC/skel/.config/gtk-3.0/settings.ini"
copy_template "skel/.config/gtk-4.0/settings.ini" "$ETC_SRC/skel/.config/gtk-4.0/settings.ini"
copy_template "gtk-3.0/settings.ini" "$ETC_SRC/gtk-3.0/settings.ini"
copy_template "gtk-4.0/settings.ini" "$ETC_SRC/gtk-4.0/settings.ini"
copy_template "xdg/gtk-3.0/settings.ini" "$ETC_SRC/xdg/gtk-3.0/settings.ini"
copy_template "xdg/gtk-4.0/settings.ini" "$ETC_SRC/xdg/gtk-4.0/settings.ini"
copy_template "xdg/qt6ct/qt6ct.conf" "$ETC_SRC/xdg/qt6ct/qt6ct.conf"
copy_template "xdg/qt6ct/colors/kova-dark.conf" "$ETC_SRC/xdg/qt6ct/colors/kova-dark.conf"
copy_template "pam.d/quickshell" "$ETC_SRC/pam.d/quickshell"
copy_template "dconf/profile/user" "$ETC_SRC/dconf/profile/user"
copy_template "dconf/db/local.d/00-kova" "$ETC_SRC/dconf/db/local.d/00-kova"
copy_template "systemd/system/kova-radio-init.service" "$REPO_ROOT/branding/kova-radio-init.service"

# Non-/etc support assets that travel with the templates.
install -Dm644 "$ETC_SRC/xdg/mimeapps.list" "$TARGET_ROOT/usr/share/kova/etc/mimeapps.list"
# gschema override is installed to /usr/share/glib-2.0/schemas/ by build-iso.sh (ISO)
# and by kova-postinstall.sh/kova-system-sync.sh (installed systems).
# Do NOT install it here to avoid package file conflict with ISO build.

if [ "$MODE" = "--with-etc" ]; then
    # Package-owned defaults. Conflict-prone paths (os-release, issue, motd,
    # bluetooth/main.conf, plymouthd.conf, mimeapps.list, update.conf) remain
    # template-synced only so they never replace local admin edits.
    for rel in \
        skel/.zshrc \
        skel/.config/hypr/hyprland.lua \
        skel/.config/niri/config.kdl \
        skel/.config/kitty/kitty.conf \
        skel/.config/fastfetch/config.jsonc \
        skel/.config/gtk-3.0/settings.ini \
        skel/.config/gtk-4.0/settings.ini \
        gtk-3.0/settings.ini \
        gtk-4.0/settings.ini \
        xdg/gtk-3.0/settings.ini \
        xdg/gtk-4.0/settings.ini \
        xdg/qt6ct/qt6ct.conf \
        xdg/qt6ct/colors/kova-dark.conf \
        pam.d/quickshell \
        dconf/profile/user \
        dconf/db/local.d/00-kova \
        systemd/system/kova-radio-init.service; do
        install -Dm644 "$TEMPLATES/$rel" "$TARGET_ROOT/etc/$rel"
    done
    install -d "$TARGET_ROOT/etc/systemd/system/multi-user.target.wants"
    ln -sf ../kova-radio-init.service \
        "$TARGET_ROOT/etc/systemd/system/multi-user.target.wants/kova-radio-init.service"
fi
