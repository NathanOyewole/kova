# AGENTS.md — KOVA Linux Engineering Context

## 1. Mission & Identity
You are engineering **KOVA**, a lightweight, opinionated Arch-based Linux distribution built around dark minimalism and disciplined resource usage.
* **Primary Goal:** Turn a rolling Arch foundation into a predictable, self-healing daily-driver desktop that idles under 700 MB RAM while staying easy to recover and maintain.
* **Core Principle:** Every change must protect system recoverability, preserve user edits, and keep the base footprint lean.

## 2. Repository Map & Ownership
* `core/` — Native C++ system CLI, `/proc` telemetry collector, and optional `$HOME` Git status provider.
* `shell/` — QML desktop interface (top strip, slide-out drawer, connectivity, lock screen, theme tokens).
* `compositor/` — Window manager configs for Hyprland and Niri plus shared keybindings and idle/lock rules.
* `branding/` — OS identity files, repo definitions, and package lists (`packages-installed.txt` vs ISO packages).
* `packaging/` — Split Arch package recipes (`kova-cli`, `kova-desktop`, `kova-system`, plus standalone tools).
* `scripts/` — Local repository builders, update packagers, ISO builders, offline/network disk installer, and post-install sync hooks.
* `iso/` — Live image profile (`archiso`) and output artifacts.

## 3. Hard Architectural Rules (Do Not Violate)
1. **Never overwrite user configs silently:**
   * Managed files under `/etc` must sync via SHA-256 tracking; keep admin edits and write `.kova-new` alongside them.
   * User compositor configs must prompt before replacing and save timestamped backups first.
2. **Keep the base ISO slim; make extras opt-in:**
   * Do not bloat the default image with heavy browser trees, developer toolchains, or unused firmware unless explicitly scoped.
   * Maintain strict alignment between the live ISO package list and installed manifest (strip live-only installer tools during target clone).
3. **Package ownership first:**
   * Prefer native `pacman` split packages over raw file copies into `/` so upgrades and dependency resolution stay atomic.
4. **Honest UI states:**
   * Widgets (telemetry, Git, Bluetooth, Wi-Fi) must display neutral or truthful unavailable states when hardware or optional binaries (like `git`) are absent—never fake data or hang.
5. **Visual & Token Consistency:**
   * Strictly reuse existing QML theme tokens (`#09090B` canvas, `#111114` surface, `#18181B` elevated, `#27272A` 1px borders, `#EDEDED` / `#85858D` text, `#A3E635` active accent, Inter + JetBrains Mono).

## 4. Active Engineering Roadmap (Daily-Driver Stability)
When implementing features or refactoring, prioritize these five stability pillars in order:

### Pillar A: Shell Resilience & Desktop Polish
* Run the QML desktop shell under a `systemd --user` unit (`Restart=always`) rather than a one-shot compositor launch so crashes self-heal immediately.
* Ensure desktop portals (`hyprland`, `gnome`, `gtk`), PipeWire/WirePlumber, `udisks2`/`gvfs`, and lid-close/idle locking work cleanly out of the box.

### Pillar B: Signed Package Repository
* Introduce a `kova-keyring` package and GPG signing in the repo build workflow so `pacman` enforces package and database signatures instead of skipping verification.

### Pillar C: Snapshot & Rollback Safety
* Add optional or default Btrfs subvolume layout (`@`, `@home`, `@log`, `@pkg`, `@.snapshots`) in the disk installer with `snapper` + `grub-btrfs`.
* Wire pre/post update snapshots into the system upgrade flow and add `kova snapshot` / `kova rollback` subcommands in `core/`.

### Pillar D: Hardware-Aware First Boot & Onboarding
* Probe GPU and power hardware during install/first boot; auto-configure NVIDIA drivers/DRM env vars when detected and enable laptop power management when a battery is present.
* Add a dismissible first-boot onboarding card in `shell/` that installs curated packs (Developer, Media/Audio, Flatpak + Flathub) via the CLI.

### Pillar E: Encryption & Dual-Boot Support
* Extend the disk installer to support LUKS2 root encryption and non-destructive partition targeting alongside existing EFI/Windows installations (`os-prober`).

## 5. Verification & Coding Standards
* **C++ (`core/`):** Keep dependencies minimal, avoid blocking the UI thread, handle missing `/proc` or external binaries gracefully, and keep CLI exit codes predictable.
* **Shell scripts (`scripts/`):** Use `set -euo pipefail`, quote all variables, support offline execution without network assumptions, and run repo validation checks before finishing.
* **QML (`shell/`):** Keep animations snappy (120–320 ms), respect adaptive hardware profiles (`eco`, `balanced`, `performance`) by disabling shadows/heavy effects in `eco` mode, and verify keyboard navigation.
* **Before concluding any task:** Check whether changes affect package manifests, template checksum sync, or `VERSION` consistency across the repo.