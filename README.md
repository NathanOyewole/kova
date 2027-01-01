# KOVA // Engineered Linux Environment

> A minimal, high-speed Arch Linux distribution and desktop component system built on **Engineered Minimalism** and **Dark Digital Futurism**.

Designed from the ground up to run fast on constrained hardware (**8GB RAM / 128GB SSD**) without sacrificing visual precision or developer velocity.

---

## 01. Core Philosophy

- **Function Over Decoration:** Every pixel has a purpose. No visual clutter, gratuitous gradients, or bloated background daemons.
- **Resource Discipline:** Engineered to idle under 700MB RAM using ZRAM (`zstd`), an ext4 root with trim support, and native C++/QML components.
- **Unified Workflow:** Instead of stitching together disconnected bars and scripts, Kova treats the desktop shell as a single cohesive instrument.

---

## 02. System Architecture

| Layer                | Technology               | Role                                                         |
| :------------------- | :----------------------- | :----------------------------------------------------------- |
| **Base**             | Arch Linux (`linux`) | Rolling, zero-bloat core with ZRAM & automated cache cleanup |
| **Compositor**       | Hyprland / Niri          | Dynamic & scrollable Wayland tiling                          |
| **Shell & UI**       | Quickshell (QML)         | Unified top strip, slide-out command drawer, and widgets     |
| **Telemetry Core**   | C++ / Bash               | Native `/proc` telemetry and optional `$HOME` Git state streamer |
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
- **Typography:** `Inter` (UI) & `JetBrains Mono` (Telemetry / Technical data)
- **Geometry:** `8px–22px` radii · soft floating glass panels
- **Motion:** `120–320ms` Bezier-spline transitions

The shell follows the visual patterns of
[Pond Interface](https://github.com/bflycomputer/pond-interface) — frosted glass
cards, layered soft shadows, fading gradient borders, and rounded controls —
with KOVA's own monochrome/lime palette and typography. See
[Third-party notices](#09-third-party-notices).

---

## 04. Core Widget Roadmap

- [x] **`SYSTEM / TELEMETRY`** — Live CPU, memory, disk, and network throughput from `kova-telemetry`, with neutral waiting placeholders until real samples arrive.
- [x] **`WORKSPACES`** — Minimal Hyprland/Niri workspace indicator with active window state.
- [x] **`CLOCK & CALENDAR`** — High-hierarchy monospace time and compact monthly grid.
- [x] **`CONNECTIVITY`** — Wi-Fi picker with password prompt, saved-network auto-connect, and Bluetooth scan/pair/connect.
- [x] **`DEVELOPMENT / GIT`** — Optional status for a repository at `$HOME` (branch, modified files, ahead count). It requires `git`, which is not installed by default, and reports no-repository or unavailable state truthfully when those prerequisites are absent.
- [x] **`NOW PLAYING`** — Restrained MPRIS media controller.

---

## 05. Repository Structure

```text
kova/
├── VERSION             # Release version source (e.g. 0.1.1)
├── core/               # C++ telemetry & git status engine + kova CLI
├── shell/
│   ├── theme/          # Tokens.qml (colors, typography, spacing, motion)
│   ├── components/     # Pond-adapted glass panels, fields, toggles, buttons
│   └── modules/        # Bar, Drawer, Connectivity, Background, lock screen, widgets
├── compositor/         # Hyprland & Niri configurations
├── branding/           # os-release, motd, issue, kova-repo.conf, fastfetch logo
├── bundles/            # Starter bundle manifests (installed to /usr/share/kova/bundles)
├── packaging/          # Split PKGBUILD (kova-cli, kova-desktop, kova-system)
├── scripts/            # ISO/update/repo builds, installer, post-install, session
├── licenses/           # Third-party license texts
├── iso/
│   ├── profile/        # Checked-in archiso profile (live image + boot configs)
│   └── out/            # Built ISOs (gitignored)
└── dist/               # Update bundles, repo output, latest.json (gitignored)
```

---

## 06. KOVA CLI

The native C++ `kova` tool is compiled into the ISO at `/usr/local/bin/kova`
and copied into installed systems by the installer. It wraps pacman/yay instead
of replacing them:

```bash
kova status                 # live RAM, ZRAM, disk, kernel, and uptime
kova doctor [--fix]         # verify health; --fix repairs common config issues
kova profile                # show adaptive hardware profile and hardware facts
kova profile set auto|eco|balanced|performance
kova channel                # show stable vs main-latest update channel
kova channel set stable|main-latest
kova report                 # collect system/profile/update diagnostics
kova logs                   # show recent boot errors from journalctl
kova version                # CLI and distro version
kova install <pkg...>       # pacman, or yay when installed and not root
kova remove <pkg...>        # pacman -Rns
kova search <term>          # pacman -Ss / yay -Ss
kova update                 # pacman -Syu (Arch + KOVA packages from [kova-repo])
kova update --iso <file.iso>  # apply the KOVA layer from a local KOVA ISO (offline)
kova check-update           # check whether a newer KOVA release is available
kova clean                  # prune old package caches and vacuum journal logs
kova sync                   # pull + recompile from a local git checkout (install git first)
kova drawer                 # toggle the KOVA command drawer
kova lock                   # lock the KOVA session
```

Pacman-style aliases `-S`, `-Rns`, `-Ss`, `-Syu`, and `-Scc` are also accepted.
`yay` stays optional: if it is absent (as on a fresh KOVA install), package
operations fall back to `pacman` with `sudo` as needed. Run as a normal user so
AUR helpers can run safely; root disables yay and uses pacman directly.

### Adaptive hardware profiles

One image scales from 2 GB test VMs and 8 GB / 128 GB laptops to high-end
desktops without separate editions. `kova-telemetry` selects a profile from RAM,
CPU threads, virtualization, and battery state; the shell, telemetry poll rate,
and effects adapt to it:

- **eco** — 4 GB RAM or fewer, or 2 threads or fewer: 2-second telemetry polling,
  reduced background effects, and no panel shadows.
- **balanced** — default profile for standard hardware and virtual machines.
- **performance** — 16 GB RAM+, 8 threads+, bare metal: full effects and 1-second
  telemetry polling.

Override with `kova profile set eco|balanced|performance` (stored in
`~/.config/kova/profile`), `kova profile set auto` to clear the override, or the
`KOVA_PROFILE` environment variable for a single session.

### Theme, wallpaper, lock, and session controls

KOVA keeps user-facing desktop state in `~/.config/kova/state.json` (schema
version 1) with `theme`, `accent_override`, `eco_mode`, `wallpaper`, `packs`,
and `lock` sections. `kova-apply` validates and updates that file key by key,
generates the runtime palette/theme snippets under `~/.local/state/kova/`
(mirrored to `~/.config/kova/cache/`), pre-bakes the lock background when
needed, and asks a running Quickshell/Kitty/Hyprland session to reload.

- **`kova-apply [--dry-run] [--set key=value ...]`** — initialise, validate, and
  apply state changes. String keys stay strings (`true`/`false`/`null` are not
  coerced), booleans are `eco_mode` and `lock.show_clock`, `accent_override` is
  `null` or `#RRGGBB`, and `packs.sparse_dirs` accepts a JSON array or a comma/
  whitespace list. Invalid values are rejected before anything is written.
  `~/.config/kova/lock-logo.png` can be copied manually or pointed to with
  `lock.logo_path`; `~/` paths are expanded to an absolute path.
- **`kova-wall <import|set|random|list|remove|buckets|sync>`** — manages the
  local library at `~/.local/share/kova/wallpapers/` (imported copies, not
  links), bucket metadata, and selection. `list` supports `--bucket`,
  `--limit`, and `--paths`. `sync --repo <url> [--branch <name>] [--sparse
  dark light]` performs an opt-in shallow/blobless sparse fetch of an external
  wallpaper pack into `~/.local/share/kova/packs/<pack-name>/`; selected pack
  images are referenced in place rather than copied. Re-running sync with a
  pack already present works offline (it keeps the local copy and warns) and
  external packs are never bundled with the image — check their license first.
  `--sparse` directories are indexed using directory-name hints so large packs
  are not eagerly thumbnailed or re-analysed.
- **`kova-theme <list|set|current|accent-from-wall|clear-accent>`** — named
  presets are `mono-obsidian` (default), `catppuccin-mocha`, `tokyonight`,
  `kanagawa`, and `purple-grid`. `set` clears any accent override; accent
  extraction from the current wallpaper via `matugen` is explicit and opt-in
  so wallpaper changes never force an unpredictable palette on software
  renderers. Unknown preset names fall back to `mono-obsidian`.
- **`kova-session <lock|logout|suspend|reboot|poweroff>`** — powers the
  Quickshell overlay session menu. `lock` calls
  `qs -p /usr/share/kova/shell ipc call kova lock` and falls back to
  `loginctl lock-session`; `logout` dispatches Hyprland's `hl.dsp.exit()`
  against the live instance signature (discovered from
  `XDG_RUNTIME_DIR`/`/tmp` sockets when the environment variable is stale)
  and falls back to Niri/loginctl. The same script still launches
  `kova-session hyprland|niri` with the crash guard.
- **`kova-doctor [--json]`** — checks the session environment, Quickshell IPC,
  `state.json` schema, welcome runtime state, bundle manifests and optional
  package backends, lock branding/background assets, generated caches,
  wallpaper sync, portal/polkit agents, stray test processes, and required CLI
  primitives. Human-readable output is grouped by pass/warn/fail; `--json`
  emits a machine-readable report with an exit code reflecting failures.
- **`kova-pack`** is a thin wrapper around `kova-wall sync` (and forwards the
  other `kova-wall` subcommands). **`kova-wallpaper`** remains as a
  termwall-adjacent compatibility wrapper (`browse`, `set`, `next`, `random`,
  `sync on|off|toggle`); `set`/`next`/`random` delegate to the state-aware
  `kova-wall` engine. `Alt+W` opens the TermWall browser; `Alt+Shift+W` cycles
  local wallpapers.
- **Lock screen branding** — `lock.mode` selects `solid`, `wallpaper`, or
  `dimmed-wallpaper` (default). `dimmed-wallpaper` uses the pre-baked
  `~/.config/kova/cache/lock-bg.png` (1600x1000 with blur in normal mode;
  1280x800 resize-only in eco mode, with no runtime blur shaders); if the file
  is missing or fails to load the shell falls back to the wallpaper plus dim
  overlay, then to the solid brand backdrop. `lock.logo_path` (default
  `~/.config/kova/lock-logo.png`) is shown when decodable; a missing or corrupt
  logo falls back to `lock.badge_text` without affecting PAM or session-lock
  state. `lock.show_clock` toggles the clock/date.
- **Settings and power menu** — `Super+Comma` (or the bar `SYS` button) opens
  the settings drawer, which edits theme presets, accent extraction, wallpaper
  library selection, pack sync, lock mode/logo/badge/clock, and eco mode
  through fixed-argv `Process` calls (no shell interpolation). Clicking the bar
  power button (`⏻`) opens an overlay session menu with confirmation for
  logout, suspend, reboot, and poweroff; `Escape` or clicking outside cancels.
  In eco mode the drawer skips wallpaper thumbnails and lock rendering avoids
  blur work.

### Welcome hub, starter bundles, and fastfetch

First login shows only a subtle `HELLO` chip in the bar; nothing auto-opens
over the desktop, lock screen, or a fullscreen window. Open the welcome
section explicitly from the chip, the `KOVA Welcome` launcher entry, the
Settings `WELCOME` shortcut, the `KOVA Welcome` desktop entry, or
`kova-hello`. The welcome section lives inside the existing Settings drawer and
provides starter bundles, quick theme/wallpaper/eco shortcuts, keybind
reference, doctor, and `Mark setup complete` / `Don't show again` actions.

- **`kova-welcome-check [--json] [--force] [--mark-shown|--dismiss|--complete] [--now <epoch>]`**
  gates nudges using `~/.local/state/kova/welcome.state.json` (kept separate
  from `state.json` v1 and `kova-apply`). First run, a newer major/minor
  version, or an elapsed `cooldown_days` (default 21) makes welcome eligible;
  `enabled=false`, `dismissed_permanently`, and `completed` hide it.
  `last_shown_at`, `shown_count`, and `last_seen_version` update only when the
  section is actually opened; `--force` bypasses gating except
  disabled/dismissed/completed. `KOVA_NOW`/`--now` freeze time for tests, and
  the current version comes from `/usr/share/kova/version` with safe fallbacks.
- **`kova-pkg <list [--json]|preview <id>|install [--dry-run] [--with-aur] <id...>|doctor>`**
  reads `bundles/starter.json` (`dev-systems`, `media-rice`, `vm-guest`) from
  `/usr/share/kova/bundles/`. User manifests in `~/.config/kova/bundles/*.json`
  replace system bundles by ID after strict validation; invalid files or
  entries are skipped with warnings, without merging package lists. `list`,
  `preview`, and `--dry-run` never call `pkexec`, package managers, or the
  network. Pacman installs use
  `pkexec /usr/bin/pacman -S --needed --noconfirm -- <packages>` (direct
  pacman only when already root), Flatpak uses `--user` only when installed and
  configured, and optional AUR packages stay skipped unless `--with-aur` is
  passed as a normal user from a terminal. The Settings drawer previews and
  dry-runs in place and opens a visible kitty terminal for real installs.
- **`kova-hello [--tui]`** opens the welcome section through
  `qs -p /usr/share/kova/shell ipc call kova openWelcome`, with a small
  plain-text menu fallback for TTYs or sessions without Quickshell.
- **Fastfetch identity** — KOVA ships `fastfetch` with an editable default at
  `~/.config/fastfetch/config.jsonc`, seeded from the KOVA template. It points
  `logo.source` at `/usr/share/kova/branding/fastfetch/kova.txt` (the KOVA
  ASCII mark), uses token colors (`#A3E635`, `#EDEDED`, `#52525B`), and shows
  compact system modules. `.zshrc` launches it only on login shells; edit your
  `~/.config/fastfetch/config.jsonc` or `logo.source` freely without root, and
  template sync preserves local edits with `.kova-new`. The `fastfetch`
  binary is never shadowed.

### Default desktop apps and keybinds

- **Helium** is the default HTTP/HTTPS browser (`helium 0.23.4.1`, pinned and
  SHA-256 verified by `/usr/local/bin/kova-install-helium`). Firefox is not
  shipped in the slim image; install it on demand with `sudo pacman -S firefox`
  if you want a secondary browser.
- Lean applications: Thunar (files), tumbler (thumbnails), xarchiver (archives),
  imv (images), galculator, mousepad (editor), cliphist + fuzzel (clipboard
  history picker), and wlsunset (night light for Niri). Extras such as `git`,
  `vim`, `man-db`, and console audio mixers are intentionally left out of the
  default image to keep the ISO and installed footprint small; install them on
  demand with `kova install <pkg>` (for example `sudo pacman -S git` before
  `kova sync`).
- Keybinds shared by Hyprland and Niri: `Super+Space` command drawer, `Super+D`
  app launcher, `Super+Comma` settings, `Super+Return` terminal, `Super+Esc` lock,
  `Super+Shift+V` clipboard history, `Print` region screenshot, and `Super+1..5`
  workspaces. Wallpaper controls: `Alt+W` opens the TermWall terminal wallpaper
  browser in a floating centered window, and `Alt+Shift+W` cycles to the next
  local wallpaper. `kova-wall` / `kova-wallpaper` apply wallpapers and refresh
  adaptive Quickshell, Kitty, Hyprland, and Niri palettes
  (`~/.local/state/kova/theme.json`); `kova-theme` manages named presets and
  opt-in accent extraction; adaptive palette sync can be toggled from Settings.
  The bar power button opens the session menu (lock, logout, suspend, reboot,
  poweroff with confirmation).
- Dark desktop defaults apply to GTK3 (Adwaita-dark + Papirus-Dark), GTK4
  (Adwaita with prefer-dark) and Qt 6 apps (Qt6CT Fusion + KOVA dark palette via
  `QT_QPA_PLATFORMTHEME=qt6ct` and `GTK_THEME=Adwaita-dark`). The lock screen
  authenticates through the dedicated `/etc/pam.d/quickshell` service, and the
  launcher supports scrolling and PageUp/PageDown navigation.

KOVA ships a native Arch package repository (`[kova-repo]`) with split
packages: `kova-cli` owns the `kova` CLI, installer/session/update helpers,
theme/wallpaper/lock primitives (`kova-apply`, `kova-wall`, `kova-theme`,
`kova-pack`, `kova-doctor`, `kova-wallpaper`, `kova-session`), welcome and
bundle helpers (`kova-pkg`, `kova-welcome-check`, `kova-hello`), starter bundle
manifests under `/usr/share/kova/bundles`, telemetry core, config validator,
scanner, system helpers, and repo config; `kova-desktop` owns the Quickshell
shell (including `WelcomeSection.qml`), compositor defaults, branding and
fastfetch logo, launcher entries, fastfetch default config/dependency,
PAM/GTK/Qt/dconf defaults, and versioned templates; `kova-system` is a
dependency metapackage that installs both. `termwall` is packaged as a
standalone package installed at `/usr/lib/termwall` with `/usr/bin/termwall`.
The stable repository is published to GitHub Pages by
`.github/workflows/publish-repo.yml` at:

```text
https://nathanoyewole.github.io/kova/repo/stable/x86_64
```

The GitHub Pages site also serves the KOVA landing page at
`https://nathanoyewole.github.io/kova/`.

`kova update` uses the Arch-native path on stable installs:

1. Run `pacman -Syu` (or `yay -Syu` when installed and running as a normal
   user) as one transaction. This upgrades Arch packages and `kova-cli`,
   `kova-desktop`, and `kova-system` together from `[kova-repo]`.
2. If an older install still has raw KOVA files, `kova update` registers them
   with pacman by installing `kova-system` with controlled file overwrite
   patterns for the split package paths. `/etc/kova/update.conf` is seeded
   only when absent, and `/etc/skel` defaults are tracked as package backup
   files for future upgrades.
3. Package install scriptlets run `/usr/libexec/kova/kova-system-sync`. It
   syncs non-package-owned and template-managed files (`/etc/os-release`,
   `/etc/issue`, `/etc/motd`, BlueZ, Plymouth, `mimeapps.list`, desktop/theme
   defaults, PAM, and skel configs) from `/usr/share/kova/templates/etc` using
   checksum state in `/var/lib/kova/etc-templates.sha256`: missing files are
   seeded, unmodified files follow new templates, and administrator-edited
   files are preserved with a `<path>.kova-new` candidate. It also ensures
   `/etc/pacman.conf` includes `/etc/pacman.d/kova-repo.conf` exactly once and
   refreshes desktop caches and the initramfs when configured.
4. When the shipped Hyprland or Niri compositor template has a newer
   `KOVA_TEMPLATE_VERSION` than `~/.config/hypr/hyprland.lua` or
   `~/.config/niri/config.kdl`, interactive `kova update` offers to back up the
   user's config to `<file>.kova-backup-<timestamp>` and install the new
   template. Non-interactive updates leave the user config untouched; no user
   config is overwritten without confirmation.
5. Restart Quickshell or sign out/in to load the updated shell.

The repository metadata/package config uses `SigLevel = Optional
DatabaseOptional` over HTTPS (not `TrustAll`; signing/keyring support can be
added without changing the repo layout). The repository is enabled in the live
ISO and installed systems, and `scripts/build-iso.sh` also embeds the matching
`kova-cli`, `kova-desktop`, `kova-system`, and `termwall` packages so offline
and network installs are package-owned without relying on network access.

The existing release bundle remains as a fallback when the repository is not
configured, is pointed at another channel, the package is not installed, or
`KOVA_UPDATE_BACKEND=bundle` is set. `--kova-only` explicitly requests the
bundle path, but on repository-managed installs it refuses to overwrite
pacman-owned files unless the backend is forced to bundle.
The fallback flow is:

1. Fetch `latest.json` and download `kova-update-<version>.tar.gz`.
2. Verify its SHA-256 checksum and extract the KOVA OS layer into `/`.
3. Sync staged config templates non-destructively (preserving edits with
   `.kova-new` candidates) and rebuild the initramfs on installed systems with
   the `plymouth` hook; live images skip the initramfs step because
   `mkarchiso` generates it.
4. Restart Quickshell or sign out/in.

Useful flags: `--system-only`, `--kova-only`, `--force`, and `--iso <path.iso>`.
On repository-managed stable or rolling installs use `kova update` so pacman
keeps package ownership and new dependencies consistent; `--kova-only` requests
the bundle fallback and is refused there unless
`KOVA_UPDATE_BACKEND=bundle` forces it. If no release channel is reachable, `git` is installed,
and a local KOVA git checkout exists (`~/kova` or `$KOVA_REPO`), `kova update`
falls back to pulling and rebuilding it.

Every ISO built by `scripts/build-iso.sh` embeds its matching platform update
bundle at `/usr/share/kova/update/`. `kova update --iso <file.iso>` mounts the
ISO read-only, verifies the embedded bundle checksum, applies the KOVA layer
offline, and refreshes the initramfs on installed systems. It does not touch
Arch packages (use a normal `kova update` for package upgrades), so a freshly
downloaded ISO can refresh an installed test system without reinstalling it.
ISO updates use the same safe template sync and interactive backup-and-sync
offer for user compositor templates as bundle updates; user configs are never
overwritten without confirmation.

### Update channel configuration

The package repo lives in `/etc/pacman.d/kova-repo.conf` (installed by
`kova-cli` and enabled through an `Include` line in `/etc/pacman.conf`).
`kova channel stable` points it at `repo/stable/$arch`, while
`kova channel main-latest` points it at `repo/main/$arch` and records the
rolling bundle fallback channel. The bundle/channel file lives in
`/etc/kova/update.conf` (seeded by the installer), which accepts:

```ini
manifest_url=https://example.com/kova/latest.json
github_repo=NathanOyewole/kova
# release_tag=main-latest
# github_token=...
```

Environment overrides: `KOVA_UPDATE_URL` (direct manifest URL, including a
local file path), `KOVA_UPDATE_REPO`, `KOVA_UPDATE_TAG` (GitHub release tag),
and `KOVA_GITHUB_TOKEN` / `GH_TOKEN` / `GITHUB_TOKEN` (falling back to
`gh auth token`). A token is optional (unauthenticated access works for public
releases) and `kova report` shows `TOKEN : optional (unauthenticated)` when
unset. For a private repository, set a token or log in with `gh` so the
updater can read release assets through the GitHub API. If you must store a
token in `/etc/kova/update.conf`, keep the file mode `600`.

### Rolling main-branch updates (no ISO download)

Every push to `main` publishes a `main-latest` pre-release with the KOVA
platform update bundle, manifest, and checksums, plus a rolling pacman
repository at `https://nathanoyewole.github.io/kova/repo/main/$arch` containing
versioned `kova-cli`, `kova-desktop`, `kova-system`, and `termwall` packages. To
upgrade an installed system without downloading another image:

```bash
kova channel main-latest
kova update
```

`kova channel main-latest` switches `[kova-repo]` to the rolling package
repository and persists the channel in `~/.config/kova/update.conf`;
`kova update` then runs one `pacman -Syu` transaction that upgrades Arch
packages and KOVA packages together (including new dependencies such as
`termwall` and `matugen`), followed by the normal safe template sync.
`kova channel stable` switches `[kova-repo]` back to tagged stable packages.
Custom `[kova-repo]` mirror URLs are preserved untouched.

Rolling packages use an automatically increasing local version
(`<version>.r<commits>.g<sha>`), so pacman picks up new main builds without
`--force` even when `VERSION` is unchanged. `kova check-update` reports the
rolling build as available. For a private repository, authenticate first
(`export KOVA_GITHUB_TOKEN=...` or `gh auth login`). The update bundle remains
the fallback when `[kova-repo]` is unavailable or customized;
`KOVA_UPDATE_TAG=main-latest KOVA_UPDATE_BACKEND=bundle kova update --kova-only`
forces that rolling bundle fallback.

This updates the KOVA shell, CLI, telemetry, session scripts, compositor
defaults, branding, and packages. Boot-critical changes such as kernel
packages, the live autologin user, or installer partitioning still require a
new ISO. Stable channel updates also use `[kova-repo]` through `pacman -Syu`.

---

## 07. Build, Versioning & Release

`VERSION` is the single source of truth for both the ISO and the update
bundle. Bump it, commit, and tag the matching `v<version>` (for example
`0.1.1` → `v0.1.1`). Pushes to `main` publish the rolling `main-latest` update
bundle and rolling `[kova-repo]` packages (no ISO); version tags or manual
workflow runs build the ISO and publish a release. Every built ISO embeds the matching platform update bundle
so `kova update --iso <file.iso>` can apply that ISO's KOVA layer offline.

The enforced tag format is `v0.<minor>.<patch>` (e.g., `v0.1.1`) or
`v0.<minor>.<patch>-<stage>.<num>` for pre-releases, where allowed stages
in order are: `test` (internal VM/installer smoke-test builds),
`alpha` (early feature builds, expect bugs), `beta` (feature-complete,
public testing), and `rc` (release candidate, final verification before
stable). No suffix (e.g., `v0.2.0`) is used ONLY when verified working
end-to-end.

A regression guard in `.github/workflows/build-iso.yml` blocks invalid or
out-of-order tags from triggering builds; the `VERSION` file is the single
source of truth and must match the Git tag exactly (e.g., `v0.1.1` matches
`VERSION = 0.1.1`).

### Build locally (Arch Linux)

```bash
sudo pacman -S --needed archiso syslinux grub gcc fakeroot git sudo curl xz
git clone git@github.com:NathanOyewole/kova.git
cd kova
./scripts/build-repo.sh       # → dist/repo/stable/x86_64 (split KOVA packages + repo db)
./scripts/build-update.sh     # → dist/kova-update-<version>.tar.gz + latest.json
./scripts/build-iso.sh        # → iso/out/kova-<version>-x86_64.iso
```

`scripts/build-repo.sh` runs `makepkg` and `repo-add` as a non-root user and
publishes real `kova-repo.db`/`kova-repo.files` copies (not symlinks) so the
directory works on static hosting. `scripts/build-iso.sh` builds all split
packages into a local `file://` repository, installs `kova-system` through the
archiso profile, and configures the live/installed pacman include; network
installs use the embedded local packages rather than depending on GitHub Pages
being reachable during installation.

### ISO size, footprint, and offline install

The live image is an EROFS image compressed with LZMA level 9, an 8 MiB
dictionary, and 1 MiB physical clusters
(`-zlzma,level=9,dictsize=8388608 -C1048576 -E ztailpacking`). To keep
downloads smaller, both the live and installed lists ship only the firmware
sets needed for common Wi-Fi/Bluetooth adapters and AMD/Intel desktop graphics;
the full `linux-firmware` meta package and optional NVIDIA nouveau firmware
(`linux-firmware-nvidia`, ~104 MB) are not installed by default. Add
`linux-firmware-nvidia` to `iso/profile/packages.x86_64` if NVIDIA live boot is
needed before installing (that adds roughly 104 MB to the ISO), or install
`linux-firmware` later for obscure hardware. The live image uses regular
`ttf-jetbrains-mono` (the Nerd Font variant adds ~224 MB for unused icon
glyphs), omits base Noto fonts (emoji support stays), omits `archinstall` (KOVA
has its own installer), and omits development/man pages packages (`git`, `vim`,
`man-db`, `man-pages`) and Vulkan drivers; `nano` is available live and extras
can be installed later. `gnome-calculator` was replaced by `galculator`.

The slim release build also removes Firefox and its `ffmpeg`/codec dependency
subtree (add it later with `sudo pacman -S firefox`), drops unused PXE hooks
from the live initramfs, and prunes non-runtime files in
`customize_airootfs.sh`: `man`/`doc`/`info`/`help` pages, headers, static
libraries, Python bytecode caches, Qt translation packs, and non-English
system gettext locales. `/usr/share/i18n` and `/usr/share/zoneinfo` are kept so
the installer and `locale-gen` keep working, and Helium keeps its English
locale/hyphenation packs while dropping the developer-only `chromedriver`. All shipped split firmware
(`intel`, `atheros`, `realtek`, `broadcom`, `mediatek`, `amdgpu`, `radeon`,
`amd`, plus `sof-firmware`) and `intel-ucode`/`amd-ucode` are preserved for
Wi-Fi, Bluetooth, GPU, and audio hardware support. Because the default offline
installer clones the live root, the installed system inherits the same lean
footprint with no package downloads.

The installer defaults to an **offline clone**: it copies the live KOVA root
to the target disk with `rsync`, so the live ISO is the only download. No
`pacstrap` package download is required, and the target pacman cache is left
empty rather than retaining a second copy of every package. This also means
`iso/profile/packages.x86_64` must remain a superset of
`branding/packages-installed.txt`; the extra live-only packages
(`arch-install-scripts`, `mkinitcpio-archiso`, `syslinux`, and `rsync`) are
removed from the target during install, and `scripts/check.sh` enforces the
manifest relationship. If the live root cannot be cloned, pass
`kova-install --network` (or set `KOVA_INSTALL_MODE=network`) to fall back to
`pacstrap` and Arch repositories.

LZMA gives the smallest image of the EROFS compressors and is a good fit for
release builds; Zstd (`-zzstd,level=15`) decompresses faster at boot but
produces a larger ISO. Package trimming and avoiding the duplicate target
package cache are the largest footprint wins.

The live profile also explicitly includes `syslinux` for the BIOS boot mode and
`grub` so GRUB can be installed into an offline target; the live-only boot
tooling is stripped from the installed system.

### Build with GitHub Actions

Push a version tag for a stable release, or run the workflow manually for a
test pre-release:

```bash
git tag v0.1.1
git push origin v0.1.1

# Or build a test pre-release from main without creating a stable tag:
gh workflow run build-iso.yml --ref main
```

The release workflow validates that the tag matches `VERSION`, builds the ISO
and the lightweight platform update bundle, writes `latest.json` and
`SHA256SUMS`, and smoke-tests the bundle. On `v*` tags it publishes a GitHub
Release, and on manual runs it publishes a `v<version>-test` pre-release; both
attach the `.iso`, update bundle, manifest, and checksums directly as release
assets, so users download the `.iso` file without unpacking a zip archive.
Installed systems pick up new releases with `sudo pacman -Syu` or `kova update`
without flashing a new ISO. Separately, `.github/workflows/update-main.yml`
publishes the rolling `main-latest` update bundle and rolling `[kova-repo]`
packages on every push to `main` for testing changes without waiting for an ISO
build, and `.github/workflows/publish-repo.yml` builds and publishes the stable
pacman repository on `v*` tags or manual dispatch. Enable GitHub Pages for the
repository with source **Deploy from a branch → `gh-pages` / (root)** once
before using `[kova-repo]`; `scripts/check.sh` statically verifies the repo
package/database workflow and local package smoke tests.

### Connectivity on live and installed systems

Wi-Fi and Bluetooth are brought up automatically at boot:

- `kova-radio-init.service` runs `/usr/libexec/kova/kova-radio-init`, which
  checks for real Wi-Fi/Bluetooth hardware before unblocking radios with
  `rfkill`, enabling the NetworkManager Wi-Fi radio, and powering on the
  Bluetooth adapter. VMs and desktops without radios exit cleanly instead of
  leaving a failed unit.
- BlueZ ships with `AutoEnable=true` and `AlwaysPairable=true`, so adapters power
  on when `bluetooth.service` starts.
- The KOVA session starts a permissive BlueZ pairing agent so devices can be
  paired headlessly from the shell.
- NetworkManager and `bluetooth.service` are enabled in both the live ISO and
  installed system.

Open the command drawer (`Super+Space`) and use the **CONNECTIVITY** card:

1. **WI-FI** lists nearby networks (strongest/saved first). Click an open or
   saved network to connect; click a new secured network, type the password and
   press **JOIN**. Saved networks reconnect automatically through NetworkManager.
   **REFRESH** rescans, and **NMTUI** opens the terminal fallback for enterprise,
   WEP, static IP, or other advanced setups.
2. **BLUETOOTH** scans for devices, then click a device to pair/connect it.
   Paired devices are trusted and reconnect on click. **BLUETOOTHCTL** opens the
   terminal fallback.

The card lives in the drawer alongside the quick actions, telemetry, git, and
media widgets; the shell auto-enables Wi-Fi and Bluetooth once at session start
if the hardware is present and the radios are not blocked.

### Install to disk

The live ISO auto-logs in on TTY1 as the unprivileged `kova` user (live
password `kova`, used by the lock screen) with passwordless sudo (Hyprland
refuses to run as root); a root shell remains available on TTY2 for recovery
(root password is blank). If the compositor cannot start (for example a VM
without usable GPU acceleration), the session returns to a normal tty1 zsh
shell instead of looping on a blank screen. On VirtualBox the session launcher
automatically selects Mesa software rendering; set `KOVA_SOFTWARE_RENDER=0` in
the environment to override that, or toggle software rendering in the KOVA
Settings panel (`Super+Comma`). If VirtualBox's VMSVGA controller still cannot
create a DRM/KMS device, set **Graphics Controller** to **VBoxSVGA** and disable
**3D Acceleration**, then reboot. A root recovery shell is available on TTY2.

1. Flash `iso/out/kova-*.iso` to a USB drive (`dd` or Ventoy) and boot it.
2. On the live desktop open the KOVA drawer (`Super+Space`) and click
   **INSTALL**, or open a terminal and run `kova-install` (it elevates through
   sudo).
3. Pick a target disk, confirm, choose timezone/locale/keymap/hostname, and let
   the installer partition, format (GPT + FAT32 ESP + ext4 root), clone the
   live KOVA system locally (offline, with no package downloads), remove
   live-only tooling, create your user, install GRUB (UEFI or BIOS), and copy
   KOVA files (including Helium). The installer log is saved to
   `/var/log/kova-install.log`.
4. Reboot and log in through SDDM to **KOVA (Hyprland)**.

The KOVA installer erases the selected disk and does not yet handle Windows
dual-boot or disk encryption. The default offline install needs no network; use
`kova-install --network` only if you explicitly want a repository-based
`pacstrap` install.

### Test in QEMU

On Arch (including Arch inside WSL2), install QEMU and the UEFI firmware:

```bash
sudo pacman -S --needed qemu-desktop edk2-ovmf
```

Then create a virtual disk and boot the ISO:

```bash
qemu-img create -f qcow2 /tmp/kova-test.qcow2 20G
qemu-system-x86_64 -enable-kvm -m 4096 -smp 2 \
  -device virtio-vga-gl -display gtk,gl=on \
  -drive file=iso/out/kova-*.iso,media=cdrom,readonly=on \
  -drive file=/tmp/kova-test.qcow2,if=virtio \
  -boot d
```

If `/dev/kvm` is unavailable (common in WSL2), remove `-enable-kvm` or replace
it with `-accel tcg`. Software emulation is slower, so the desktop may take a
while to start; test the ISO in VirtualBox on the Windows host (VMSVGA + 3D
acceleration, EFI optional) if TCG is too slow. For UEFI testing in QEMU, add
OVMF firmware (`edk2-ovmf`):

```bash
qemu-system-x86_64 -enable-kvm -m 4096 -smp 2 \
  -device virtio-vga-gl -display gtk,gl=on \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/edk2/x64/OVMF_CODE.4m.fd \
  -drive if=pflash,format=raw,file=/tmp/kova-OVMF_VARS.fd \
  -drive file=iso/out/kova-*.iso,media=cdrom,readonly=on \
  -drive file=/tmp/kova-test.qcow2,if=virtio -boot d
```

Copy `/usr/share/edk2/x64/OVMF_VARS.4m.fd` to `/tmp/kova-OVMF_VARS.fd`
before the first UEFI boot.

---

## 08. Deployment Targets

1. **Standalone `.iso`** — Checked-in `archiso` profile with live KOVA desktop and disk installer.
2. **`[kova-repo]` pacman repository** — GitHub Pages–hosted split KOVA packages (`kova-cli`, `kova-desktop`, `kova-system`) consumed by `pacman -Syu` / `kova update`.
3. **Update bundles** — Release-tagged and rolling KOVA OS layer fallback consumed by `kova update`.
4. **Dual-Boot** — Planned; clean coexistence alongside Windows via GRUB/systemd-boot.
5. **Windows Launcher (`.exe`)** — Planned; native C++ installer for WSL2 import or automated dual-boot setup.

---

## 09. Third-party Notices

### Pond Interface

KOVA's shell visual language (floating glass panels, soft shadows, rounded
controls, motion curves, and panel/field primitives) is adapted from
[Pond Interface](https://github.com/bflycomputer/pond-interface) by Butterfly
Interaction, Inc., licensed under the BSD 3-Clause License. The full license
text is in `licenses/BSD-3-Clause-Pond-Interface.txt` and is packaged at
`/usr/share/kova/licenses/`. See also `THIRD_PARTY_NOTICES.md`.

KOVA does not redistribute Pond's fonts (Pond Gramercy) or brand assets; it
uses Inter and JetBrains Mono with its own monochrome + lime tokens.

---

## 10. Community and licensing

KOVA-authored code and project files are licensed under the [MIT License](LICENSE).
Third-party components retain their own terms; see
[Third-party notices](THIRD_PARTY_NOTICES.md). In particular, the MIT license
does not grant rights to the separately packaged TermWall source, whose
upstream repository currently has no license file.

Contributors are expected to follow the [Code of Conduct](CODE_OF_CONDUCT.md).
See [Contributing](CONTRIBUTING.md) for development and pull request guidance,
[Security](SECURITY.md) for private vulnerability reporting, and
[Accessibility](ACCESSIBILITY.md) for accessibility commitments and feedback.
