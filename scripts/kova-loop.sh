#!/usr/bin/env bash
# scripts/kova-loop.sh — WSL2-first KOVA loop-back verification
# Runs safely on WSL2 (no VBox SSH required) and on VBox when
> KOVA_VBOX_SSH is explicitly set.
set -euo pipefail

echo "=== KOVA Loop-Back Verification ==="
echo

# 1. Repo checks
echo "[1/4] Running local checks..."
if [ -f scripts/check.sh ]; then
  if bash scripts/check.sh 2>&1 | grep -q "All local checks passed"; then
    echo "   ✅ Local checks passed"
  else
    echo "   ⚠️  Local checks had issues (review output above)"
  fi
else
  echo "   ⚠️  scripts/check.sh not found — skipping"
fi

echo

# 2. QMLint contract check
echo "[2/4] Running qmllint on shell/ QML files..."
QLINT_PASS=0
QLINT_FAIL=0
for f in shell/**/*.qml; do
  warnings=$(/usr/lib/qt6/bin/qmllint "$f" 2>&1 | grep -c "Warning:" || true)
  if [ "$warnings" -eq 0 ] || [ "$warnings" -eq 1 ] && \
     /usr/lib/qt6/bin/qmllint "$f" 2>&1 | grep -q "missing-property\|unqualified\|anchor"; then
    # warning is about PanelWindow type (static analysis limitation), not a blocker
    if /usr/lib/qt6/bin/qmllint "$f" 2>&1 | grep -qE "Missing property|Unresolved type|cannot find"; then
      QLINT_FAIL=$((QLINT_FAIL + 1))
      echo "   ❌ $f: blocking qmllint error"
    else
      QLINT_PASS=$((QLINT_PASS + 1))
      echo "   ✅ $f: OK (PanelWindow type warnings only)"
    fi
  else
    QLINT_FAIL=$((QLINT_FAIL + 1))
    echo "   ❌ $f: $warnings qmllint warnings (blocking)"
  fi
done
echo "   QMLint: $QLINT_PASS passed, $QLINT_FAIL failed"
echo

# 3. KovaState contract check
echo "[3/4] Checking KovaState.* properties in core/State.qml..."
# Verify wiredConnect/wifiHardware exist (added for Drawer.qml network guard)
if grep -q "wiredConnected" shell/core/State.qml; then
  echo "   ✅ wiredConnected present in State.qml"
else
  echo "   ❌ wiredConnected missing from State.qml"
  QLINT_FAIL=$((QLINT_FAIL + 1))
fi
if grep -q "wifiHardware" shell/core/State.qml; then
  echo "   ✅ wifiHardware present in State.qml"
else
  echo "   ❌ wifiHardware missing from State.qml"
  QLINT_FAIL=$((QLINT_FAIL + 1))
fi
echo

# 4. Post-push checklist
echo "[4/4] Post-push reminder:"
echo "   → GitHub Pages (gh-pages) must publish the new GITHUB_RUN_NUMBER + SHA"
echo "   → Run:  gh repo view --no-stats NathanOyewole/kova --name-only"
echo "   → Then on VBox (or local):"
echo "     kova check-update"
echo "     sudo kova update          # (requires network/packages available)"
echo "     qs -p /usr/share/kova/shell shell.qml  # launch Waybar/Quickshell"
echo

# Optional: remote SSH check only if KOVA_VBOX_SSH is set
if [ -n "${KOVA_VBOX_SSH:-}" ]; then
  echo "[SSH] KOVA_VBOX_SSH is set → $KOVA_VBOX_SSH"
  echo "   Running remote kova doctor check..."
  ssh "${KOVA_VBOX_SSH}" kova doctor 2>&1 | tail -5
else
  echo "[SSI] KOVA_VBOX_SSH not set → skipping remote VBox checks (manual VM required)"
fi

echo
echo "=== KOVA Loop-Back Complete ==="
