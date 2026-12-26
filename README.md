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
| **Base**             | Arch Linux (`linux-zen`) | Rolling, zero-bloat core with ZRAM & automated cache cleanup |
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
├── core/               # C++ telemetry & git status engine
├── shell/
│   ├── theme/          # Tokens.qml (colors, typography, spacing)
│   └── modules/        # Bar.qml, Drawer.qml, and core widgets
├── compositor/         # Hyprland & Niri configurations
├── scripts/            # ZRAM, Btrfs, paccache, and bootstrap scripts
└── iso/                # Custom archiso profile (WIP)
```

---

## 06. Deployment Targets

1. **Standalone `.iso`** — Custom `archiso` build for bare-metal installation.
2. **Dual-Boot** — Clean coexistence alongside Windows via GRUB/systemd-boot.
3. **Windows Launcher (`.exe`)** — Native C++ installer for WSL2 import or automated dual-boot setup.
