#!/usr/bin/env bash
set -euo pipefail

echo "[KOVA] Applying 8GB RAM & 128GB optimizations..."

# 1. Install ZRAM generator & pacman-contrib (for paccache)
sudo pacman -S --needed --noconfirm zram-generator pacman-contrib

# 2. Configure ZRAM (100% of RAM compressed with zstd)
sudo mkdir -p /etc/systemd
cat <<'EOF' | sudo tee /etc/systemd/zram-generator.conf >/dev/null
[zram0]
zram-size = ram
compression-algorithm = zstd
swap-priority = 100
fs-type = swap
EOF

# 3. Tune kernel virtual memory for ZRAM efficiency
cat <<'EOF' | sudo tee /etc/sysctl.d/99-kova-mem.conf >/dev/null
vm.swappiness = 180
vm.watermark_boost_factor = 0
vm.watermark_scale_factor = 125
vm.page-cluster = 0
EOF

# 4. Reload systemd & activate ZRAM immediately
sudo sysctl --system >/dev/null
sudo systemctl daemon-reload
sudo systemctl start systemd-zram-setup@zram0.service

# 5. Enable weekly automated pacman cache cleanup (keeps only latest 1 version)
sudo mkdir -p /etc/systemd/system/paccache.timer.d
sudo systemctl enable --now paccache.timer

echo "[KOVA] Optimization complete. Active ZRAM status:"
zramctl
