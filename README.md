# KOVA // Engineered Linux Environment

> A minimal, high-speed Arch Linux distribution and desktop component system built on **Engineered Minimalism** and **Dark Digital Futurism**.

Designed from the ground up to run fast on constrained hardware (**8GB RAM / 128GB SSD**) without sacrificing visual precision or developer velocity.

---

## 01. Core Philosophy

- **Function Over Decoration:** Every pixel has a purpose. No visual clutter, gratuitous gradients, or bloated background daemons.
- **Resource Discipline:** Engineered to idle under 700MB RAM using ZRAM, Btrfs (`zstd`) compression, and native C++/QML components.
- **Unified Workflow:** Instead of stitching together disconnected bars and scripts, Kova treats the desktop shell as a single cohesive instrument.

---

## 02. System Architecture

| Layer                | Technology               | Role                                                         |
| :------------------- | :----------------------- | :----------------------------------------------------------- |
| **Base**             | Arch Linux (`linux`) | Rolling, zero-bloat core with ZRAM & automated cache cleanup |
| **Compositor**       | Hyprland / Niri          | Dynamic & scrollable Wayland tiling                          |
| **Shell & UI**       | Quickshell (QML)         | Unified top strip, slide-out command drawer, and widgets     |
| **Telemetry Core**   | C++ / Bash               | Native `/proc` and Git repository state streamer             |
| **Terminal & Shell** | Kitty + Zsh              | GPU-accelerated terminal with low-latency prompt             |

---

## 03. Design System (`Tokens`)

Kova follows a strict monochromatic dark palette with high-contrast functional accents:

- **Background:** `#09090B`
- **Surface:** `#111114`
- **Elevated Surface:** `#18181B`
- **Border:** `#27272A` (`1px` subtle hairline)
- **Primary Text:** `#EDEDED`
- **Secondary Text:** `#85858D`
- **Accent:** `#A3E635` (Operational / Active states)
- **Typography:** `Geist` (UI) & `JetBrains Mono` (Telemetry / Technical data)
- **Geometry:** `6px–10px` radius · `120–200ms` transitions

---

## 04. V1 Widget Roadmap

- [ ] **`SYSTEM / TELEMETRY`** — Live CPU, ZRAM/Memory pressure, Disk, and Network throughput.
- [ ] **`WORKSPACES`** — Minimal Hyprland/Niri workspace indicator with active window state.
- [ ] **`CLOCK & CALENDAR`** — High-hierarchy monospace time and compact monthly grid.
- [ ] **`DEVELOPMENT / GIT`** — Active terminal directory watcher (branch, modified files, ahead/behind status).
- [ ] **`NOW PLAYING`** — Restrained MPRIS media controller.

---

## 05. Repository Structure

```text
kova/
├── core/               # C++ telemetry & git status engine + kova CLI
├── shell/
│   ├── theme/          # Tokens.qml (colors, typography, spacing)
│   └── modules/        # Bar.qml, Drawer.qml, and core widgets
├── compositor/         # Hyprland & Niri configurations
├── branding/           # os-release, motd, issue, installed package list
├── scripts/            # ISO build, installer, post-install, session, optimize
└── iso/
    ├── profile/        # Checked-in archiso profile (live image + boot configs)
    └── out/            # Built ISOs (gitignored)
```

---

## 06. Build & Install

### Build locally (Arch Linux)

```bash
sudo pacman -S --needed archiso syslinux grub gcc git sudo
git clone git@github.com:NathanOyewole/kova.git
cd kova
./scripts/build-iso.sh
# → iso/out/kova-<date>-x86_64.iso
```

### Build with GitHub Actions

Push a version tag (or run the workflow manually):

```bash
git tag v0.1.0
git push origin v0.1.0
```

The workflow builds the ISO, writes `SHA256SUMS`, uploads an artifact, and on
`v*` tags publishes a GitHub Release with the ISO and checksum.

### Install to disk

1. Flash `iso/out/kova-*.iso` to a USB drive (`dd` or Ventoy) and boot it.
2. On the live desktop open the KOVA drawer (`Super+Space`) and click
   **INSTALL**, or open a terminal and run `sudo kova-install`.
3. Pick a target disk, confirm, and let the installer partition, format
   (GPT + FAT32 ESP + ext4 root), install packages, create your user, and
   install GRUB (UEFI or BIOS).
4. Reboot and log in through SDDM to **KOVA (Hyprland)**.

The alpha installer erases the selected disk and does not yet handle Windows
dual-boot or disk encryption.

### Test in QEMU

```bash
qemu-img create -f qcow2 /tmp/kova-test.qcow2 20G
qemu-system-x86_64 -enable-kvm -m 4096 -smp 2 \
  -device virtio-vga-gl -display gtk,gl=on \
  -drive file=iso/out/kova-*.iso,media=cdrom,readonly=on \
  -drive file=/tmp/kova-test.qcow2,if=virtio \
  -boot d
```

For UEFI testing add OVMF firmware (`edk2-ovmf`).

---

## 07. Deployment Targets

1. **Standalone `.iso`** — Checked-in `archiso` profile with live KOVA desktop and disk installer.
2. **Dual-Boot** — Planned; clean coexistence alongside Windows via GRUB/systemd-boot.
3. **Windows Launcher (`.exe`)** — Planned; native C++ installer for WSL2 import or automated dual-boot setup.
