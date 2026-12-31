# KOVA Testing Guide

One ISO must be validated on both constrained and high-end hardware. Keep the
same downloaded ISO and create separate VMs instead of rebuilding the image.

## Test matrix

| Profile | VM settings | Goal |
| :--- | :--- | :--- |
| Eco VM | 2 GB RAM, 2 CPUs, 32 GB disk, VBoxSVGA, 3D off | Live boot, software renderer, low-memory shell |
| Target VM | 4–8 GB RAM, 2–4 CPUs, 32 GB disk | Full installer + installed desktop |
| High-end VM | 8–16 GB RAM, 4–8 CPUs, 64 GB disk, 3D on if stable | Scale-up shell, effects, multi-window workflow |

VirtualBox does not emulate Wi-Fi or Bluetooth adapters. Validate networking
with NAT/ethernet and validate Wi-Fi/Bluetooth UI states on real hardware or by
checking graceful "no hardware" fallbacks.

## Pre-flight

- Host has at least **8 GB free disk** while testing (the installed system
  needs roughly 3.5 GB on disk; the default installer clones the live ISO root
  and downloads no packages) and enough free RAM for the selected VM.
- Use **VBoxSVGA** with 3D off if VMSVGA cannot create `/dev/dri/card*`.
- Right Ctrl + Fn + F2 enters TTY2 if the desktop fails; root password is blank
  on the live ISO. The live `kova` user password is `kova` (used to unlock the
  lock screen; sudo is passwordless).

## Live ISO checklist

- [ ] Boot reaches the KOVA branded Syslinux (BIOS) or systemd-boot (UEFI) menu.
- [ ] Boot entries include "KOVA Linux (Live Console / Recovery)" and "archspeech".
- [ ] Selecting "archspeech" boots with speech synthesis and without `quiet splash`.
- [ ] Standard boot displays the KOVA Plymouth startup splash (monogram + wordmark).
- [ ] Plymouth hands off gracefully to the TTY1 login/Hyprland session.
- [ ] TTY1 auto-logs in as `kova`; Hyprland starts with the KOVA branded wallpaper.
- [ ] `Super+Space` opens and closes the command drawer.
- [ ] Bar clock, workspace pills, memory/CPU strip update (starts at neutral `--`).
- [ ] Git widget (in drawer) reports `WAITING` then `NO REPO` (or repo status if `git` present).
- [ ] `git` is absent by default; Git widget reports "Git not installed" if repo found.
- [ ] Keybinds (`Super+Space`, `Super+D`, `Super+L`, `Super+Comma`, `Print`)
  drive the running shell through `qs -p /usr/share/kova/shell ipc`.
- [ ] Workspace switching works from bar pills and drawer (Hyprland and Niri).
- [ ] Quick actions: audio mute toggle, night shift, power profile reflect state.
- [ ] Connectivity card shows Wi-Fi/Bluetooth status with graceful empty states.
- [ ] Typing in drawer fields (Wi-Fi password) works after opening the drawer.
- [ ] Launcher opens (`Super+D`), searches apps, scrolls long result sets,
  navigates with PageUp/PageDown, hides Xfce-only helper entries, and launches
  kitty/Helium.
- [ ] Settings panel opens and shows version, profile, and update channel,
  theme preset selector, wallpaper library, lock branding controls, pack sync,
  and eco-mode toggle.
- [ ] `Alt+W` opens TermWall in floating centered kitty; `Alt+Shift+W` cycles
  local wallpapers; `kova-wall set|random|list --paths|buckets` updates
  `~/.config/kova/state.json` and `~/.local/state/kova/current-wallpaper` and
  regenerates Quickshell/Kitty/Hyprland/Niri palettes from `theme.json`;
  `kova-theme set tokyonight` and `kova-theme accent-from-wall` apply named
  presets and explicit accent extraction; Settings toggles adaptive wallpaper
  palette sync.
- [ ] Bar power button opens the overlay session menu; `Escape`/outside click
  cancels, logout/reboot/poweroff ask for confirmation, lock locks the session,
  and the menu is fully visible at 1280x800 (no clipping inside the bar).
- [ ] Lock screen modes work: solid, wallpaper, dimmed-wallpaper (pre-baked
  `~/.config/kova/cache/lock-bg.png`), and show-clock toggle. A missing or
  corrupt logo path falls back to badge text without blocking PAM; the clock
  does not render when disabled.
- [ ] Lock background is 1600x1000 in normal mode and 1280x800 resize-only in
  eco mode (`kova-apply --set eco_mode true` or `KOVA_PROFILE=eco`); eco mode
  skips library thumbnails and runtime blur.
- [ ] Wallpaper packs: `kova-pack sync --repo <local test repo> --sparse dark`
  performs a shallow/blobless sparse checkout under
  `~/.local/share/kova/packs/<name>/` with only requested directories; moving
  the repo away and re-running sync keeps the existing local copy and warns;
  unknown/new offline repos fail gracefully.
- [ ] CLI primitives work in a clean temp HOME: `kova-apply` initialises schema
  v1 `state.json`, rejects invalid booleans/accent values, expands `~/` logo
  paths, and writes the lock background; `kova-wallpaper browse` opens TermWall;
  `kova-wallpaper set` syncs state; `kova-doctor --json` emits valid JSON;
  `kova-session lock|logout|suspend|reboot|poweroff` dispatches through
  Quickshell/Hyprland/systemctl with fallbacks.
- [ ] First login shows only a subtle `HELLO` bar chip and never auto-opens an
  overlay; opening from the chip, `KOVA Welcome` launcher entry, Settings
  `WELCOME` button, `KOVA Welcome` desktop entry, or `kova-hello` opens the
  welcome section inside the Settings drawer. Opening updates
  `~/.local/state/kova/welcome.state.json` (
  `last_seen_version`, `last_shown_at`, `shown_count`) without touching
  `state.json`; `Don't show again`/`Mark setup complete` hide it permanently;
  `kova-welcome-check --force` never overrides disabled/dismissed/completed.
- [ ] `kova-pkg list`, `preview`, and `install --dry-run` work offline and never
  invoke `pkexec`, Flatpak, AUR helpers, or the network; real pacman installs
  use `pkexec /usr/bin/pacman -S --needed --noconfirm -- ...`; optional AUR
  packages stay skipped unless `--with-aur` runs as a normal user in a
  terminal; missing Flatpak/AUR/polkit-agent/network degrade cleanly with a
  manual `sudo` hint.
- [ ] `kova-hello` opens the welcome section over Quickshell IPC and falls back
  to a plain-text TUI/cheatsheet on a TTY without Quickshell; it refuses root.
- [ ] Login-shell `fastfetch` shows the KOVA ASCII mark from
  `/usr/share/kova/branding/fastfetch/kova.txt` with token colors; editing
  `~/.config/fastfetch/config.jsonc` or `logo.source` works without root, a
  shadow `fastfetch` binary, or template-sync clobbering user edits.
- [ ] Screenshot (`Print`) saves to `~/Pictures/Screenshots` and shows a toast.
- [ ] Lock screen (`Super+L`) locks and unlocks with the live password (`kova`)
  through the dedicated `quickshell` PAM service and aborts cleanly on IPC unlock.
- [ ] Dark desktop defaults: GTK3 uses Adwaita-dark + Papirus-Dark, GTK4 uses
  Adwaita with prefer-dark, and Qt 6 apps use Qt6CT Fusion + KOVA dark palette.
- [ ] `kova doctor`, `kova status`, `kova profile status`, `kova report` run; an
  unset GitHub token reports `TOKEN : optional (unauthenticated)`.
- [ ] `kova doctor` finds the canonical `/usr/libexec/kova/kova-config-validator`.
- [ ] `kova check-update` handles missing token/offline network gracefully.
- [ ] `kova-radio-init.service` exits cleanly on a VM/desktop without Wi-Fi or
  Bluetooth hardware.
- [ ] Helium launches as default browser; Firefox is absent from the live image.
- [ ] Terminal, file manager, image viewer, archive manager, calculator work.
- [ ] Clipboard history (`Super+Shift+V`) works after copying text.
- [ ] `kova-install` preflight reports firmware mode, memory, and offline
  install mode, rejects disks smaller than 8 GiB, and prompts for
  timezone/locale/keymap/hostname.
- [ ] Installer completes offline with no package downloads (test with network
  disconnected or confirm the log has no `pacstrap`/mirror downloads), without
  host disk/memory pause; log is readable at `/var/log/kova-install.log`.
- [ ] Optional fallback: `kova-install --network` still downloads and installs
  from Arch repositories.

## Installed system checklist

- [ ] Reboot lands on the KOVA branded GRUB menu.
- [ ] Boot displays the KOVA Plymouth startup splash and hands off to SDDM.
- [ ] SDDM shows the KOVA logo or branding elements.
- [ ] Log in as created user; desktop starts with the KOVA branded wallpaper.
- [ ] `~/.config` seeded with KOVA defaults.
- [ ] `fastfetch` shows the KOVA ASCII identity using the default token colors;
  `~/.config/fastfetch/config.jsonc` is editable and `fastfetch` is not
  shadowed by a wrapper.
- [ ] First login after install shows only the subtle `HELLO` bar chip; the
  welcome hub opens explicitly and remains suppressed after dismiss/complete
  or along template updates; `kova-welcome-check` keeps runtime state under
  `~/.local/state/kova/`, separate from `state.json` v1.
- [ ] `kova-cli` owns `kova-pkg`, `kova-welcome-check`, `kova-hello`, and
  `/usr/share/kova/bundles/starter.json`; `kova-desktop` owns
  `WelcomeSection.qml`, `kova-welcome.desktop`, and the fastfetch logo/config
  template; `fastfetch` is installed and present in package manifests.
- [ ] Hyprland session works; Niri session works as alternate.
- [ ] Telemetry starts with neutral `--` placeholders and updates truthfully.
- [ ] Git widget correctly identifies `$HOME` repository state (or "NO REPO").
- [ ] `pacman -Q kova-cli kova-desktop kova-system termwall matugen` reports the
  split packages plus TermWall and matugen, and `/etc/pacman.conf` includes
  `/etc/pacman.d/kova-repo.conf`.
- [ ] Template-managed `/etc` files are synchronized via
  `/usr/libexec/kova/kova-system-sync`: editing `/etc/motd` and running an
  update preserves the edit and creates `/etc/motd.kova-new`; accepting the
  candidate resumes unmodified-file tracking.
- [ ] With an older `KOVA_TEMPLATE_VERSION` in `~/.config/hypr/hyprland.lua` (or
  `~/.config/niri/config.kdl`), interactive `kova update` offers a backup
  (`<file>.kova-backup-*`) and template sync; declining or running
  non-interactively keeps the user config unchanged.
- [ ] `kova update` uses `pacman -Syu` as one transaction and reports the
  KOVA platform via `[kova-repo]` (or cleanly falls back to the bundle when
  the repo is unavailable).
- [ ] `KOVA_UPDATE_BACKEND=bundle kova update --kova-only` applies the release
  bundle fallback and reports up to date/updates cleanly.
- [ ] `kova update --iso <newer.iso>` applies the KOVA layer offline from an
  embedded ISO bundle and refreshes the initramfs.
- [ ] `kova channel main-latest` switches `/etc/pacman.d/kova-repo.conf` to
  `repo/main/$arch`; `kova update` upgrades Arch + KOVA packages from the
  rolling repository without `--force` (online/authenticated). `kova channel
  stable` switches back.
- [ ] `KOVA_UPDATE_BACKEND=bundle kova update --kova-only` applies the rolling
  or release bundle fallback without requiring `--force`.
- [ ] `kova update --system-only` upgrades packages.
- [ ] GitHub Pages `gh-pages` serves `/repo/stable/x86_64/` and
  `/repo/main/x86_64/` repository databases and packages (`kova-cli`,
  `kova-desktop`, `kova-system`, and `termwall`); a fresh `pacman -Syu` can
  fetch all packages from `[kova-repo]`.
- [ ] `kova profile set eco|balanced|performance` persists and applies on next login.
- [ ] `kova channel stable|main-latest` persists update channel selection.
- [ ] `kova doctor --fix` reports/fixes common config issues; `kova report` and
  `kova logs` return useful diagnostics; `kova-doctor` and `kova-doctor --json`
  report state, lock assets, IPC, and optional dependency availability.
- [ ] `~/.config/kova/state.json` survives reboot with theme, accent override,
  wallpaper path, pack settings, lock branding, and eco mode; theme/wallpaper
  selection and lock background are restored by the shell on login.
- [ ] Helium is the default HTTP/HTTPS handler; Firefox is not preinstalled.
- [ ] Screenshot, clipboard, lock, launcher, settings work after reboot.
- [ ] ZRAM is active and sized according to RAM profile.
- [ ] `paccache.timer`, fstrim, NetworkManager, Bluetooth, SDDM enabled.
- [ ] Installer log is present and `/var/cache/pacman/pkg` is empty after
  install (no retained package cache); live-only packages are absent.
- [ ] `git` is absent by default, `kova sync` gives an install hint, and the
  zsh prompt still renders cleanly without git.
- [ ] Split firmware is installed (no full `linux-firmware` meta package), and
  `networkmanager`, `wpa_supplicant`, `bluez`, `bluez-utils`, `sof-firmware`,
  `intel-ucode`, and `amd-ucode` are present.
- [ ] Slim pruning is active: `/usr/share/man`, `/usr/share/doc`, and
  `/usr/include` are absent, while `/usr/share/i18n`, `/usr/share/zoneinfo`,
  and `/usr/share/licenses` remain; non-English `/usr/share/locale` entries
  and Helium's `chromedriver` are absent.
- [ ] Firefox is absent (`pacman -Q firefox` fails); installing it online with
  `sudo pacman -S firefox` works when a network repository is reachable.

## Failure handling

- Capture `kova report` output and `journalctl -b -p err` when a step fails.
- If Hyprland refuses to start, test Niri from SDDM or run
  `KOVA_SOFTWARE_RENDER=1 kova-session hyprland` from a TTY.
- Do not cut a stable tag until a fresh VM passes live boot, install, reboot,
  Hyprland, Niri, and update checks.

## Known limitations for the first stable release

- VirtualBox host resources and VMSVGA can prevent DRM/KMS; use VBoxSVGA.
- VirtualBox has no Wi-Fi/Bluetooth emulation.
- Helium upstream is still labelled beta; Firefox is intentionally not
  preinstalled in the slim image (install it online if needed).
- Disk encryption and Windows dual-boot are not part of the first stable
  installer; ext4 root is the supported filesystem.
- Private GitHub release updates need a token, `gh auth login`, or a custom
  `manifest_url`; public checks work unauthenticated and `kova report` shows
  `TOKEN : optional (unauthenticated)` when unset. The rolling `main-latest`
  channel upgrades packages from `repo/main/$arch`; the update bundle remains
  the fallback.
