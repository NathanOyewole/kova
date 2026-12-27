#!/usr/bin/env bash
# Local KOVA QA gate. Runs fast static/smoke checks without building an ISO.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_DIR"

VERSION="$(tr -d '[:space:]' < VERSION)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

pass() { printf '\033[1;32m[OK]\033[0m %s\n' "$*"; }
fail() { printf '\033[1;31m[FAIL]\033[0m %s\n' "$*" >&2; exit 1; }

echo "[KOVA] Checking shell syntax..."
while IFS= read -r -d '' script; do
    bash -n "$script"
done < <(find scripts -type f -name '*.sh' -print0)
pass "bash syntax"

echo "[KOVA] Checking package manifests..."
mapfile -t LIVE_PKGS < <(grep -vE '^[[:space:]]*(#|$)' iso/profile/packages.x86_64)
mapfile -t INSTALLED_PKGS < <(grep -vE '^[[:space:]]*(#|$)' branding/packages-installed.txt)
[ "${#LIVE_PKGS[@]}" -gt 0 ] || fail "live package manifest is empty"
[ "${#INSTALLED_PKGS[@]}" -gt 0 ] || fail "installed package manifest is empty"
if [ "$(printf '%s\n' "${LIVE_PKGS[@]}" | sort | uniq -d)" ]; then
    fail "duplicate entries in iso/profile/packages.x86_64"
fi
if [ "$(printf '%s\n' "${INSTALLED_PKGS[@]}" | sort | uniq -d)" ]; then
    fail "duplicate entries in branding/packages-installed.txt"
fi
INSTALLED_ONLY="$(comm -23 \
    <(printf '%s\n' "${INSTALLED_PKGS[@]}" | sort -u) \
    <(printf '%s\n' "${LIVE_PKGS[@]}" | sort -u))"
if [ -n "$INSTALLED_ONLY" ]; then
    fail "installed packages missing from live manifest: $INSTALLED_ONLY"
fi
EXPECTED_LIVE_ONLY="$(printf '%s\n' \
    arch-install-scripts mkinitcpio-archiso rsync syslinux | sort)"
LIVE_ONLY="$(comm -23 \
    <(printf '%s\n' "${LIVE_PKGS[@]}" | sort -u) \
    <(printf '%s\n' "${INSTALLED_PKGS[@]}" | sort -u))"
if [ "$LIVE_ONLY" != "$EXPECTED_LIVE_ONLY" ]; then
    fail "unexpected live-only packages (installer removes a fixed set): $LIVE_ONLY"
fi
for pkg in linux hyprland niri quickshell firefox kitty sddm grub mkinitcpio rsync; do
    printf '%s\n' "${LIVE_PKGS[@]}" | grep -Fxq "$pkg" \
        || fail "required live package missing: $pkg"
done
grep -Fq 'INSTALL_MODE="${KOVA_INSTALL_MODE:-local}"' scripts/kova-install.sh \
    || fail "installer default mode must be the offline local clone"
grep -Fq 'for pkg in arch-install-scripts mkinitcpio-archiso syslinux rsync; do' \
    scripts/kova-install.sh \
    || fail "installer live-only package removal list drifted from manifests"
grep -Fq 'find /mnt/var/cache/pacman/pkg -mindepth 1 -maxdepth 1' \
    scripts/kova-install.sh \
    || fail "installer must clear the target package cache"
if grep -q 'paccache -r' scripts/kova-install.sh; then
    fail "installer must not retain paccache copies in the target"
fi
if command -v pacman >/dev/null 2>&1 \
    && compgen -G '/var/lib/pacman/sync/*.db' >/dev/null; then
    mkdir -p "$TMP/pacdb/local"
    cp -a /var/lib/pacman/sync "$TMP/pacdb/sync"
    pacman -Sp --dbpath "$TMP/pacdb" --print-format '%n' \
        "${LIVE_PKGS[@]}" >/dev/null \
        || fail "live package manifest contains packages unavailable in sync repos"
fi
pass "package manifests"

if command -v zsh >/dev/null 2>&1; then
    while IFS= read -r -d '' profile; do
        zsh -n "$profile"
    done < <(find iso/profile/airootfs/etc/skel -type f -name '.z*' -print0 2>/dev/null || true)
    pass "zsh syntax"
fi

if command -v shellcheck >/dev/null 2>&1; then
    shellcheck -S error scripts/*.sh
    pass "shellcheck"
fi

echo "[KOVA] Compiling native C++ components..."
if ! command -v g++ >/dev/null 2>&1; then
    fail "g++ is required for local checks"
fi
g++ -O2 -std=c++17 -Wall -Wextra -DKOVA_VERSION="\"$VERSION\"" \
    core/kova.cpp -o "$TMP/kova"
g++ -O2 -std=c++17 -Wall -Wextra -DKOVA_VERSION="\"$VERSION\"" \
    core/telemetry.cpp -o "$TMP/kova-telemetry"
"$TMP/kova" --version | grep -q "$VERSION" || fail "kova --version mismatch"
pass "C++ compile and CLI version"

echo "[KOVA] Checking QML syntax..."
QMLFORMAT="$(command -v qmlformat || true)"
if [ -z "$QMLFORMAT" ] && [ -x /usr/lib/qt6/bin/qmlformat ]; then
    QMLFORMAT="/usr/lib/qt6/bin/qmlformat"
fi
if [ -n "$QMLFORMAT" ]; then
    while IFS= read -r -d '' qml; do
        "$QMLFORMAT" --ignore-settings "$qml" >/dev/null 2>"$TMP/qml.err" \
            || { cat "$TMP/qml.err" >&2; fail "QML syntax: $qml"; }
    done < <(find shell -type f -name '*.qml' -print0)
    pass "QML syntax"
else
    echo "  (skipped: qmlformat not installed)"
fi

echo "[KOVA] Verifying update bundle..."
KOVA_ISO="$TMP/no.iso" KOVA_BUILD_DIR="$TMP/update-build" \
    ./scripts/build-update.sh >/dev/null
BUNDLE="$REPO_DIR/dist/kova-update-$VERSION.tar.gz"
[ -f "$BUNDLE" ] || fail "missing update bundle"
mkdir -p "$TMP/root"
tar -xzf "$BUNDLE" -C "$TMP/root"
"$TMP/root/usr/local/bin/kova" --version | grep -q "$VERSION" \
    || fail "bundled CLI version mismatch"
test -x "$TMP/root/usr/libexec/kova/kova-telemetry" \
    || fail "bundled telemetry missing"
test -f "$TMP/root/usr/share/kova/shell/shell.qml" \
    || fail "bundled shell missing"
test -x "$TMP/root/usr/local/bin/kova-session" \
    || fail "bundled kova-session missing"
test -x "$TMP/root/usr/local/bin/kova-install" \
    || fail "bundled kova-install missing"
test -x "$TMP/root/usr/local/bin/kova-install-helium" \
    || fail "bundled kova-install-helium missing"
test -f "$TMP/root/etc/xdg/mimeapps.list" \
    || fail "bundled mimeapps.list missing"
test -f "$TMP/root/etc/skel/.zshrc" \
    || fail "bundled skel zshrc missing"
python3 - "$REPO_DIR/dist/latest.json" "$VERSION" <<'PY'
import json, sys
manifest = json.load(open(sys.argv[1]))
if manifest.get("version") != sys.argv[2]:
    raise SystemExit("latest.json version mismatch")
if not manifest.get("bundle") or not manifest.get("sha256"):
    raise SystemExit("latest.json missing bundle/checksum")
PY
pass "update bundle smoke test"

echo "[KOVA] Checking shell IPC invocations..."
if grep -RIn --exclude-dir=.git --exclude=check.sh 'qs ipc' compositor scripts shell core; then
    fail "qs ipc without -p /usr/share/kova/shell breaks keybind IPC"
fi
pass "shell IPC path"

echo "[KOVA] Checking working tree whitespace..."
git diff --check
pass "git diff --check"

echo "[KOVA] All local checks passed (v$VERSION)."
