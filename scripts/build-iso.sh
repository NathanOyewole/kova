#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="$HOME/.cache/kova-archiso-work"
PROFILE_DIR="$HOME/.cache/kova-archiso-profile"
OUT_DIR="$REPO_DIR/iso/out"

echo "[KOVA] Preparing lean baseline archiso profile..."
sudo rm -rf "$WORK_DIR" "$PROFILE_DIR"
mkdir -p "$OUT_DIR" "$HOME/.cache"
cp -r /usr/share/archiso/configs/baseline "$PROFILE_DIR"

# 1. Brand the ISO as KOVA & switch to fast/low-RAM lz4hc compression
sed -i 's/iso_name="archlinux"/iso_name="kova"/' "$PROFILE_DIR/profiledef.sh"
sed -i 's/iso_label="ARCH_/iso_label="KOVA_/' "$PROFILE_DIR/profiledef.sh"
sed -i "s/airootfs_image_tool_options=(.*)/airootfs_image_tool_options=('-zlz4hc,1' '-E' 'ztailpacking')/" "$PROFILE_DIR/profiledef.sh"

# 2. Append KOVA packages (reuses cached packages in /var/cache/pacman/pkg)
cat <<'EOF' >>"$PROFILE_DIR/packages.x86_64"
linux
linux-firmware
hyprland
niri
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

# 3. Compile latest C++ telemetry binary
echo "[KOVA] Compiling kova-telemetry..."
g++ -O2 -std=c++17 "$REPO_DIR/core/telemetry.cpp" -o "$REPO_DIR/core/kova-telemetry"

# 4. Inject KOVA repo into /etc/skel/kova for every user
SKEL_DIR="$PROFILE_DIR/airootfs/etc/skel"
mkdir -p "$SKEL_DIR/kova"
cp -r "$REPO_DIR"/{core,shell,compositor,scripts,README.md} "$SKEL_DIR/kova/"

# 5. Auto-start Hyprland + KOVA Shell on TTY1 login
cat <<'EOF' >"$SKEL_DIR/.zprofile"
if [ -z "$DISPLAY" ] && [ -z "$WAYLAND_DISPLAY" ] && [ "${XDG_VTNR:-0}" -eq 1 ]; then
    exec Hyprland -c "$HOME/kova/compositor/hyprland.conf"
fi
EOF

# 6. Build the bootable .iso
echo "[KOVA] Building KOVA ISO..."
sudo mkarchiso -v -w "$WORK_DIR" -o "$OUT_DIR" "$PROFILE_DIR"

# 7. Clean up temporary build files immediately to free SSD space
sudo rm -rf "$WORK_DIR" "$PROFILE_DIR"

echo "[KOVA] Done! Bootable ISO ready at:"
ls -lh "$OUT_DIR"
