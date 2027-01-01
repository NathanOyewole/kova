#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
    echo "Usage: $0 <bundle.tar.gz> <expected-version>" >&2
    exit 2
fi

BUNDLE="$(realpath "$1")"
VERSION="$2"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

if [ ! -s "$BUNDLE" ]; then
    echo "smoke-test-update-bundle: bundle is missing or empty: $BUNDLE" >&2
    exit 1
fi

tar -xzf "$BUNDLE" -C "$WORK"
"$WORK/usr/local/bin/kova" --version | grep -Fq "$VERSION"
for path in \
    usr/share/kova/shell/shell.qml \
    usr/share/kova/bundles/starter.json \
    usr/share/kova/branding/fastfetch/kova.txt \
    usr/share/kova/licenses/MIT \
    usr/share/kova/templates/etc/skel/.config/fastfetch/config.jsonc \
    usr/share/kova/templates/etc/skel/.config/hypr/hyprland.lua \
    usr/share/kova/templates/etc/pam.d/quickshell \
    usr/share/kova/templates/etc/xdg/qt6ct/qt6ct.conf \
    usr/share/plymouth/themes/kova/kova.plymouth; do
    test -f "$WORK/$path" || {
        echo "smoke-test-update-bundle: missing $path" >&2
        exit 1
    }
done
for path in \
    usr/libexec/kova/kova-telemetry \
    usr/libexec/kova/kova-system-sync \
    usr/libexec/kova/kova-radio-init \
    usr/libexec/kova/kova-config-validator \
    usr/local/bin/kova-scan \
    usr/local/bin/kova-session \
    usr/local/bin/kova-apply \
    usr/local/bin/kova-wall \
    usr/local/bin/kova-theme \
    usr/local/bin/kova-pack \
    usr/local/bin/kova-pkg \
    usr/local/bin/kova-welcome-check \
    usr/local/bin/kova-hello \
    usr/local/bin/kova-doctor; do
    test -x "$WORK/$path" || {
        echo "smoke-test-update-bundle: missing executable $path" >&2
        exit 1
    }
done
for path in etc/issue etc/skel/.zshrc etc/plymouth/plymouthd.conf; do
    test ! -e "$WORK/$path" || {
        echo "smoke-test-update-bundle: unsafe raw config path in bundle: $path" >&2
        exit 1
    }
done

echo "[KOVA] Update bundle smoke test passed ($VERSION)."
