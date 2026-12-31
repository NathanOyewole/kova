#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
cd "$REPO_ROOT"

echo "=== KOVA Loop-Back Verification ==="

echo "[1/4] Running local checks..."
if [[ -x scripts/check.sh ]]; then
  ./scripts/check.sh
else
  echo "   ⚠️  scripts/check.sh not found — skipping"
fi

echo "[2/4] Running qmllint on shell/ QML files..."
QMLLINT_BIN="${QMLLINT_BIN:-/usr/lib/qt6/bin/qmllint}"
lint_out="$(
  command find shell -name '*.qml' -print0 |
    sort -z |
    xargs -0 -n1 "$QMLLINT_BIN" -I shell 2>&1 || true
)"
blocking="$(
  printf '%s\n' "$lint_out" |
    grep -E 'Syntax error|cannot assign|Cannot assign|Could not find property "active"' || true
)"
warn_count="$(
  printf '%s\n' "$lint_out" |
    grep -cE 'missing-property|unqualified' || true
)"
if [[ -n "$blocking" ]]; then
  echo "   ❌ Blocking qmllint issues found:"
  printf '%s\n' "$blocking"
  exit 1
fi
echo "   ✅ shell/**/*.qml: no blocking syntax/assignment/active errors (${warn_count} non-blocking warnings)"

echo "[3/4] Checking KovaState.* properties in shell/core/State.qml..."
state_file="shell/core/State.qml"
if [[ ! -f "$state_file" ]]; then
  echo "   ❌ $state_file not found"
  exit 1
fi
for prop in wiredConnected wifiHardware settingsTab; do
  if ! grep -q "$prop" "$state_file"; then
    echo "   ❌ $prop missing from $state_file"
    exit 1
  fi
done
echo "   ✅ KovaState contract properties present"

echo "[4/4] Post-push reminder:"
echo "   → GitHub Pages (gh-pages) must publish the new GITHUB_RUN_NUMBER + SHA"
echo "   → On VBox: kova check-update && sudo kova update"
echo "   → Then launch: XDG_RUNTIME_DIR=/run/user/1000 WAYLAND_DISPLAY=wayland-1 QT_QPA_PLATFORM=wayland qs -d -p /usr/share/kova/shell/shell.qml"
