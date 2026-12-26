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

# 1. Brand ISO as KOVA & use high-ratio zstd compression for smaller download size
sed -i 's/iso_name="archlinux"/iso_name="kova"/' "$PROFILE_DIR/profiledef.sh"
sed -i 's/iso_label="ARCH_/iso_label="KOVA_/' "$PROFILE_DIR/profiledef.sh"
sed -i "s/airootfs_image_tool_options=(.*)/airootfs_image_tool_options=('-zstd' '-Xcompression-level' '15' '-E' 'ztailpacking')/" "$PROFILE_DIR/profiledef.sh"

# 2. Append lean KOVA packages (dropped heavy base-devel from live ISO to save ~300MB)
cat << 'EOF' >> "$PROFILE_DIR/packages.x86_64"
linux
linux-firmware-intel
linux-firmware-amdgpu
linux-firmware-realtek
linux-firmware-atheros
hyprland
niri
quickshell
kitty
zsh
git
zram-generator
pacman-contrib
ttf-jetbrains-mono-nerd
seatd
polkit
networkmanager
EOF

# 3. Compile & pre-install native C++ telemetry and kova CLI globally
echo "[KOVA] Compiling kova-telemetry & kova CLI..."
g++ -O2 -std=c++17 "$REPO_DIR/core/telemetry.cpp" -o "$REPO_DIR/core/kova-telemetry"
mkdir -p "$PROFILE_DIR/airootfs/usr/local/bin"
g++ -O2 -std=c++17 "$REPO_DIR/core/kova.cpp" -o "$PROFILE_DIR/airootfs/usr/local/bin/kova"
chmod +x "$PROFILE_DIR/airootfs/usr/local/bin/kova"

# 4. Inject KOVA repo into /etc/skel/kova for every user
SKEL_DIR="$PROFILE_DIR/airootfs/etc/skel"
mkdir -p "$SKEL_DIR/kova"
cp -r "$REPO_DIR"/{core,shell,compositor,scripts,README.md} "$SKEL_DIR/kova/"

# 5. Auto-start Hyprland + KOVA Shell on TTY1 login
cat << 'EOF' > "$SKEL_DIR/.zprofile"
if [ -z "$DISPLAY" ] && [ -z "$WAYLAND_DISPLAY" ] && [ "${XDG_VTNR:-0}" -eq 1 ]; then
    exec Hyprland -c "$HOME/kova/compositor/hyprland.conf"
fi
EOF

# 6. Build the bootable .iso
echo "[KOVA] Building KOVA ISO..."
sudo mkarchiso -v -w "$WORK_DIR" -o "$OUT_DIR" "$PROFILE_DIR"

# 7. Clean up temporary build files
sudo rm -rf "$WORK_DIR" "$PROFILE_DIR"

echo "[KOVA] Done! Bootable ISO ready at:"
ls -lh "$OUT_DIR"
