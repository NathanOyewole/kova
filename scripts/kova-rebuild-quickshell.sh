#!/usr/bin/env zsh
set -euo pipefail

QT_VER="$(pacman -Q qt6-base 2>/dev/null | awk '{print $2}' | cut -d- -f1)"
QS_VER="$(pacman -Q quickshell 2>/dev/null | awk '{print $2}' || echo 'none')"
echo ":: qt6-base=${QT_VER:-unknown} | installed quickshell=${QS_VER}"

if pacman -Ql quickshell 2>/dev/null | grep -qE 'pamplugin.*\.so'; then
  echo ":: PAM plugin .so already present in quickshell"
else
  echo ":: WARNING: quickshell-service-pamplugin*.so missing"
fi

WORKDIR="${TMPDIR:-/tmp}/kova-quickshell-build"
rm -rf "$WORKDIR"
mkdir -p "$WORKDIR"
cd "$WORKDIR"

SRC_TYPE="official"
if command -v pkgctl >/dev/null 2>&1 && pkgctl repo clone --protocol https quickshell >/dev/null 2>&1; then
  [[ -d quickshell ]] && cd quickshell
else
  SRC_TYPE="aur-git"
  echo ":: pkgctl unavailable/failed, falling back to quickshell-git AUR"
  curl -fsSL "https://aur.archlinux.org/cgit/aur.git/snapshot/quickshell-git.tar.gz" -o qs.tar.gz
  tar -xzf qs.tar.gz
  cd quickshell-git
fi

echo ":: Source=${SRC_TYPE} | PKGBUILD=$(pwd)/PKGBUILD"
grep -nE 'cmake|PAM|pam|qt6|depends' PKGBUILD || true

# Flip explicit OFF flags if present, and print the actual build() block to confirm
sed -i -E 's/-D(ENABLE_)?PAM=(OFF|FALSE|0)/-D\1PAM=ON/gi' PKGBUILD

if ! grep -qiE 'pam' PKGBUILD; then
  echo ":: Note: no PAM flag in PKGBUILD (check upstream CMakeLists.txt / build deps)"
fi

makepkg -sfi --noconfirm

echo ":: Verifying package contents"
pacman -Ql quickshell | grep -iE 'pamplugin|Services/Pam|\.so' || true

echo ":: Verifying Qt private ABI & runtime startup"
if quickshell --help 2>&1 | grep -q 'private-check-compat'; then
  quickshell --private-check-compat
fi
