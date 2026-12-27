#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "[KOVA] Applying 8GB RAM & 128GB SSD optimizations..."

# 1. Install ZRAM generator & pacman-contrib
sudo pacman -S --needed --noconfirm zram-generator pacman-contrib

# 2. Ensure native kova CLI & telemetry are compiled & installed globally
VERSION="$(tr -d '[:space:]' < "$REPO_DIR/VERSION")"
if [ -f "$REPO_DIR/core/kova.cpp" ] && command -v g++ >/dev/null 2>&1; then
    g++ -O2 -std=c++17 -DKOVA_VERSION="\"$VERSION\"" \
        "$REPO_DIR/core/kova.cpp" -o "$REPO_DIR/core/kova"
    g++ -O2 -std=c++17 -DKOVA_VERSION="\"$VERSION\"" \
        "$REPO_DIR/core/telemetry.cpp" -o "$REPO_DIR/core/kova-telemetry"
    sudo install -Dm755 "$REPO_DIR/core/kova" /usr/local/bin/kova
    sudo install -Dm755 "$REPO_DIR/core/kova-telemetry" /usr/libexec/kova/kova-telemetry
fi

# 3. Configure ZRAM (RAM-sized up to 8 GiB, compressed with zstd)
sudo mkdir -p /etc/systemd
cat << 'EOF' | sudo tee /etc/systemd/zram-generator.conf > /dev/null
[zram0]
zram-size = min(ram, 8192)
compression-algorithm = zstd
swap-priority = 100
fs-type = swap
EOF

# 4. Tune kernel virtual memory for ZRAM efficiency
cat << 'EOF' | sudo tee /etc/sysctl.d/99-kova-mem.conf > /dev/null
vm.swappiness = 180
vm.watermark_boost_factor = 0
vm.watermark_scale_factor = 125
vm.page-cluster = 0
EOF

# 5. Reload systemd & activate ZRAM immediately
sudo sysctl --system > /dev/null
sudo systemctl daemon-reload
sudo systemctl start systemd-zram-setup@zram0.service

# 6. Enable weekly automated pacman cache cleanup
sudo systemctl enable --now paccache.timer

echo "[KOVA] Optimization complete. Active ZRAM status:"
zramctl
