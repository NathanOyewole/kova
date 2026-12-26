#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="$HOME/.cache/kova-archiso-work"
PROFILE_DIR="$HOME/.cache/kova-archiso-profile"
OUT_DIR="$REPO_DIR/iso/out"

echo "[KOVA] Preparing archiso profile..."
sudo rm -rf "$WORK_DIR" "$PROFILE_DIR"
mkdir -p "$OUT_DIR"

cp -r /usr/share/archiso/configs/baseline "$PROFILE_DIR"

# 1. Append KOVA packages to the live ISO
cat <<'EOF' >>"$PROFILE_DIR/packages.x86_64"
linux
linux-firmware
hyprland
quickshell
kitty
zsh
git
base-devel
zram-generator
pacman-contrib
ttf-jetbrains-mono-nerd
seatd
polkit
networkmanager
EOF

# 2. Compile latest C++ telemetry binary
echo "[KOVA] Compiling kova-telemetry..."
g++ -O2 -std=c++17 "$REPO_DIR/core/telemetry.cpp" -o "$REPO_DIR/core/kova-telemetry"

# 3. Inject KOVA repo into /etc/skel/kova for every user
SKEL_DIR="$PROFILE_DIR/airootfs/etc/skel"
mkdir -p "$SKEL_DIR/kova"
cp -r "$REPO_DIR"/{core,shell,compositor,scripts,README.md} "$SKEL_DIR/kova/"

# 4. Auto-start Hyprland + KOVA Shell on TTY1 login
cat <<'EOF' >"$SKEL_DIR/.zprofile"
if [ -z "$DISPLAY" ] && [ "$XDG_VTNR" = 1 ]; then
    exec Hyprland -c "$HOME/kova/compositor/hyprland.conf"
fi
EOF

# 5. Build the bootable .iso
echo "[KOVA] Building ISO (this takes a few minutes)..."
sudo mkarchiso -v -w "$WORK_DIR" -o "$OUT_DIR" "$PROFILE_DIR"

echo "[KOVA] Done! ISO saved to: $OUT_DIR"
ls -lh "$OUT_DIR"
