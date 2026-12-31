# Changelog

All notable changes to KOVA Linux are recorded here. Versions follow the
`VERSION` file and release tags `v<version>`.

## [Unreleased]

### Added

- **Custom pacman repository (`[kova-repo]`)**: Added the `kova-system`
  package (`packaging/PKGBUILD`), pacman `.install` scriptlet, and
  `scripts/build-repo.sh` to build a `repo-add` database for GitHub Pages.
  `kova-system` owns the CLI, telemetry core, shell, compositor defaults,
  branding, session scripts, and package config, while
  `scripts/kova-system-sync.sh` handles conflict-prone system files and
  initramfs refreshes. A new `.github/workflows/publish-repo.yml` publishes
  the stable repository and the KOVA landing page (`site/index.html`) to
  GitHub Pages.
- **Arch-native KOVA updates**: `kova update` now uses a single `pacman -Syu`
  transaction with `[kova-repo]` on stable installs, adopts existing raw KOVA
  files into `kova-system` with controlled overwrite patterns, and retains the
  release bundle/ISO/rolling paths as fallback (`KOVA_UPDATE_BACKEND=bundle`
  forces the bundle). `scripts/build-iso.sh` builds/installs `kova-system`
  from a local file repository so live images and offline-cloned targets are
  package-owned; network installs use the embedded local package.
- **Cohesive boot identity**: Branded Syslinux (BIOS) and systemd-boot (UEFI)
  ISO bootloaders, and a native KOVA Plymouth startup splash using the
  monogram and wordmark.
- **Desktop branding continuity**: Shared `BrandBackdrop` component provides a
  consistent KOVA wallpaper across the desktop, lock screen, and preview,
  with a token-accurate fallback. KOVA icon is now integrated into the
  hicolor icon theme and used by the installer launcher.
- **Truthful telemetry**: Removed fabricated defaults from the shell. UI now
  starts in a neutral "waiting" state and reports real data only after a
  successful sample.
- **Robust Git state**: `kova-telemetry` now distinguishes between `ready`,
  `no-repository`, `unavailable` (git missing), and `error` states for the
  `$HOME` repository watch. Git widget in the shell reports these states
  explicitly.
- **Hardware-aware sensors**: Missing CPU temperature sensors are reported
  as `-1` and hidden from the UI instead of rendering as `0°C`.
- **Branded GRUB**: Installed systems now use the KOVA GRUB theme and
  properly configure Plymouth for the standard root.
- **ISO-driven updates**: Every ISO built by `scripts/build-iso.sh` embeds the
  matching platform update bundle, and `kova update --iso <file.iso>` mounts
  the ISO read-only, verifies the bundle checksum, and applies the KOVA layer
  offline (including initramfs refresh on installed systems).
- **Rolling update ergonomics**: `kova update` now detects the `main-latest`
  rolling tag and applies it without requiring `--force`; `kova check-update`
  reports the rolling build as available instead of "up to date".
- **Decoupled theme/wallpaper/pack engine**: Added `kova-apply` (schema v1
  `~/.config/kova/state.json` validation, key-aware updates, palette/cache
  generation, lock background pre-bake, live reloads), `kova-wall`
  (`import`/`set`/`random`/`list`/`remove`/`buckets`/`sync` with opt-in
  shallow/blobless sparse external pack fetch and offline fallback),
  `kova-theme` (named presets `mono-obsidian`, `catppuccin-mocha`,
  `tokyonight`, `kanagawa`, `purple-grid` plus explicit `matugen` accent
  extraction), `kova-pack` wrapper, and `kova-doctor [--json]` runtime health
  checks. `kova-wallpaper` remains a compatibility wrapper and delegates
  `set`/`next`/`random` to the state-aware engine; `Alt+Shift+W` cycles local
  wallpapers and `Alt+W` opens the TermWall browser.
- **Welcome hub and starter bundles**: Added a quiet, explicit welcome hub
  inside the existing Settings drawer (`WelcomeSection.qml`) with a subtle
  `HELLO` bar chip, launcher/desktop entries, and `kova-hello` IPC/TUI
  launcher. Added `kova-welcome-check` with state under
  `~/.local/state/kova/welcome.state.json` (first-run, major/minor version,
  cooldown, dismiss/complete gating, `--force`, atomic writes, invalid-state
  backup, no `state.json`/`kova-apply` coupling) and `kova-pkg` with
  `/usr/share/kova/bundles/starter.json` (`dev-systems`, `media-rice`,
  `vm-guest`) plus validated `~/.config/kova/bundles/` overrides. `kova-pkg`
  previews/dry-runs without escalation, installs pacman packages via `pkexec`
  with argv separators, uses user Flatpak only when available, keeps optional
  AUR packages opt-in from a terminal, and degrades cleanly when backends or
  polkit agents are missing. `kova-doctor` validates welcome state/manifests
  and reports optional package backends.
- **KOVA fastfetch identity**: Added `branding/fastfetch/kova.txt` and an
  editable default `~/.config/fastfetch/config.jsonc` using KOVA token colors
  and compact modules, shipped via package/template sync and login-shell
  `.zshrc` invocation. `fastfetch` is included in the live/installed package
  manifests and `kova-desktop` dependencies without shadowing the binary.
- **Session/power overlay menu**: Bar power control opens an overlay
  `PanelWindow` with confirmation for logout, suspend, reboot, and poweroff
  plus `Escape`/outside-click cancel. Merged `kova-session` power subcommands
  (`lock`, `logout`, `suspend`, `reboot`, `poweroff`) with the compositor
  launcher; `logout` dispatches `hl.dsp.exit()` against the live Hyprland
  socket with Niri/loginctl fallbacks, and `lock` uses Quickshell IPC with
  `loginctl` fallback.
- **Lock screen branding**: State-driven `lock.mode` (`solid`, `wallpaper`,
  `dimmed-wallpaper`), pre-baked `~/.config/kova/cache/lock-bg.png` (1600x1000
  blurred normal, 1280x800 resize-only eco), `lock.logo_path` with
  `~/.config/kova/lock-logo.png` default, `lock.badge_text`, and
  `lock.show_clock`. Missing/corrupt logos and backgrounds fall back safely
  without blocking PAM or session unlock. Added `imagemagick` to live/installed
  manifests and split package dependencies.
- **Live settings drawer wiring**: `Super+Comma` settings now edits theme
  presets, accent extraction, wallpaper library, pack sync, lock
  mode/logo/badge/clock, and eco mode through fixed-argv `Process` calls, with
  eco mode skipping wallpaper thumbnail generation.
- **Developer guard**: Added truthfulness assertions to `scripts/check.sh`
  to prevent fabricated telemetry or inaccurate documentation regressions,
  plus deterministic temp-HOME tests for state schema, theme/wallpaper/pack
  primitives, lock pre-bake, session/power dispatch mocks, QML wiring, and
  staging assertions for all new helpers.

### Changed

- **Slimmer ISO**: Removed Firefox and its `ffmpeg`/codec dependency subtree,
  dropped unused PXE hooks from the live initramfs, switched EROFS to 1 MiB
  physical clusters (`-C1048576`), and added live-root pruning for docs/man/
  info/help, headers, static libraries, Python bytecode caches, and non-English
  system gettext locales. Helium drops developer-only `chromedriver` and
  non-English locale packs. All split Wi-Fi/Bluetooth/GPU/audio firmware,
  microcode, `/usr/share/i18n` locale generation, and the offline installer
  remain intact.
- `kova update` now rebuilds initramfs on installed systems to apply
  Plymouth/branding changes, while skipping the live environment. With the
  pacman package path, the `kova-system` `.install` hook performs the same
  refresh and system-file sync.
- Rolling `main-latest` updates can be applied with
  `kova channel main-latest` followed by `kova update --kova-only`; stable
  installs use `[kova-repo]` through `pacman -Syu`.
- README aligned with actual Git watcher behavior, `git` requirement, the
  ISO-driven/rolling update paths, the pacman repository workflow, and the new
  theme/wallpaper/lock/session CLI primitives and state layout.
- `scripts/build-iso.sh`, `scripts/build-update.sh`, `packaging/PKGBUILD`, and
  `scripts/kova-postinstall.sh` now stage/install the new CLI primitives;
  release/rolling workflows smoke-test them in bundles and packages.
- Hyprland Lua config comments and hyprctl-based helpers follow the
  `hl.dsp.*` dispatcher convention and forward the active
  `HYPRLAND_INSTANCE_SIGNATURE`.

## [1.0.0] - 2026-12-27

First stable KOVA release. Built on Arch Linux with Hyprland as the default
compositor and Niri as a fully functional alternate, using one adaptive image
for constrained and high-end hardware.

### Added

- **Adaptive hardware profiles** (`eco`, `balanced`, `performance`, `auto`)
  detected from RAM, CPU threads, virtualization, and battery state, with
  `kova profile`, `KOVA_PROFILE`, and `~/.config/kova/profile` overrides.
  Shell effects, shadow rendering, and telemetry polling adapt per profile.
- **Compositor-aware desktop shell**: `Compositor` singleton supports Hyprland
  reactively and Niri via `niri msg --json workspaces`; workspace controls and
  bar pills work under both compositors, with aligned keybinds and hardware keys.
- **Launcher** (`Super+D`), **Settings panel** (`Super+Comma`) with profile,
  update channel, browser default, and software-rendering controls, transient
  **OSD/toast** notifications, bar battery/SYS/update indicators, and silent
  update checks with `main-latest` channel persistence.
- **Live system state** in Quick Actions: real WirePlumber mute status, power
  profile state, night-light availability (hyprsunset / wlsunset), and missing
  tool fallbacks.
- **Lean desktop application set**: Helium default browser (pinned 0.23.4.1,
  SHA-256 verified installer at `/usr/local/bin/kova-install-helium`), Firefox
  secondary browser, Thunar + tumbler, xarchiver, imv, galculator,
  mousepad, cliphist + fuzzel clipboard history (`Super+Shift+V`), wlsunset,
  desktop-file-utils, xdg-user-dirs, and global `mimeapps.list` defaults.
- **Screenshot workflow**: `kova-screenshot` (`Print`) uses grim + slurp, saves
  to `~/Pictures/Screenshots`, and reports via shell toast.
- **Branded Zsh defaults** (`.zshrc`), user directory setup on install, and
  permissive BlueZ agent startup in the session.
- **CLI additions**: `kova profile`, `kova channel [set]`, `kova report`,
  `kova logs`, `kova doctor --fix`, and expanded `kova clean` (paccache plus
  journal vacuum). User update-channel overrides live in
  `~/.config/kova/update.conf`.
- **Local QA gate** (`scripts/check.sh`) with package-manifest sync and
  offline-installer checks, `TESTING.md` matrix, and this changelog.

### Changed

- Installer hardened with preflight checks (root, required commands, network
  route/DNS, firmware mode, memory, minimum disk size, mounted-partition guard),
  full logging to `/var/log/kova-install.log`, cleanup trap on failure, locale/
  timezone/keymap/hostname prompts, target package-cache cleanup, service-enable
  warnings, and post-copy validation of required runtime files.
- Default installer now performs an **offline clone** of the live KOVA root
  (`rsync --one-file-system`), removing live-only packages (`arch-install-scripts`,
  `mkinitcpio-archiso`, `syslinux`, `rsync`), verifying the target against
  `branding/packages-installed.txt`, and clearing `/var/cache/pacman/pkg`. This
  eliminates the second ~1.5 GiB package download and removes ~1.2 GiB of
  retained package cache from installed systems. `kova-install --network`
  keeps the repository-based `pacstrap` path as an explicit fallback.
- Trimmed live and installed package manifests: ext4-only tooling (dropped
  `btrfs-progs` and `parted`), dropped `git`, `vim`, `man-db`, `man-pages`,
  `alsa-utils`, `pavucontrol`, `vulkan-intel`, `vulkan-radeon`, `ttf-liberation`,
  and the full `linux-firmware` meta package; installed systems use the same
  split Wi-Fi/Bluetooth/GPU firmware sets; replaced `gnome-calculator` with
  `galculator`; added `grub` and `rsync` to the live manifest so offline installs
  are self-contained.
- Post-install now copies `.zshrc`, `mimeapps.list`, waypoint sessions, Helium
  payloads, and installs Helium into the target via the pinned installer when it
  was not already staged in the live image.
- Live ISO now includes a documented `kova` live password for the lock screen;
  live TTY1 desktop falls back to a usable zsh shell and selects Mesa software
  rendering on VirtualBox.
- Adaptive ZRAM is capped at 8 GiB (`zram-size = min(ram, 8192)`), and
  `scripts/optimize.sh` uses the same policy.
- Rolling `main-latest` update channel publishes lightweight KOVA-layer bundles
  on every push to `main` without rebuilding an ISO.

### Fixed

- Fixed missing `QtQuick` import in `shell.qml` that prevented the shell from
  loading at runtime, duplicate `Compositor` QML module registration, and the
  update checker parser that ignored `update available` status lines.
- Restored shell interaction paths: launcher grabs keyboard focus while open,
  drawer/settings layer surfaces request on-demand keyboard focus for text
  input, overlays coordinate state, and workspace controls use the unified
  compositor abstraction. All `qs ipc` calls now pass
  `-p /usr/share/kova/shell` so compositor keybinds, launcher actions,
  `kova drawer`, `kova lock`, and screenshot toasts reach the running shell.
- Added explicit `xz` to the ISO workflow build dependencies for Helium archive
  extraction and kept the downloaded Helium cache between local builds.
- Fixed installer sudo re-exec to preserve `KOVA_INSTALL_MODE` via `sudo env`,
  switched partition table refresh from `partprobe` (parted) to `partx`
  (util-linux), and avoided recopying the Helium payload during local-clone
  post-install when it is already present.
- Documented ext4 as the supported root filesystem for the first stable release
  (replacing an inaccurate Btrfs claim in the README).

## [0.1.1] - 2026-12-27 (test pre-release)

### Added

- Direct `.iso` and update bundle release assets for test builds.
- Unprivileged live `kova` user with passwordless sudo and TTY1 autologin.
- VirtualBox software-rendering and DRM/KMS preflight guidance.

### Changed

- Shrunk live ISO with LZMA EROFS compression and split firmware packages.

## [0.1.0] - 2026-12-26

### Added

- Initial KOVA live ISO, installer, Hyprland/Niri sessions, Quickshell desktop
  shell, native C++ `kova` CLI/telemetry, and release-driven update bundles.
