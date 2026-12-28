# KOVA Brand Identity

KOVA is a quiet, engineered Linux environment. The identity is monochrome and
restrained, with a single functional lime accent. It avoids mascots, neon,
cyberpunk effects, fake diagnostics, and decorative boot delays.

## Voice

- Tagline: `ENGINEERED TO BE QUIET.`
- Supporting phrase: `Less noise. More control.`
- Descriptor: `ENGINEERED LINUX ENVIRONMENT`
- Product name: `KOVA` (always uppercase in display contexts).

## Visual principles

- **Surface:** deep charcoal layers from the existing design tokens.
- **Ink:** `#EDEDED` primary, `#85858D` secondary, `#52525B` muted.
- **Accent:** `#A3E635` is reserved for active, operational, or progress
  states. Do not use it as a decorative wash.
- **Type:** Inter for UI copy and JetBrains Mono for technical labels, both
  already present in the package manifests. Brand SVG marks are geometric
  paths and do not depend on a font at render time.
- **Motion:** keep existing token timings (`animFast 120`, `animNormal 220`,
  `animSlow 320`) unless a deliberate, approved change is made.
- **Geometry:** the K monogram uses a solid stem and two angular arms with a
  narrow center gap. Keep clear space around it equal to at least one stem
  width. Never stretch, rotate, outline, or recolor it with non-token colors.

## Assets

| Path | Purpose |
| :--- | :--- |
| `logo/kova-mark.svg` | Standalone geometric K monogram |
| `logo/kova-wordmark.svg` | Geometric `KOVA` wordmark (paths only) |
| `icons/kova.svg` | Application/installer icon on dark rounded tile |
| `wallpapers/default-dark/kova-dark.svg` | Wallpaper source (2560×1440) |
| `wallpapers/default-dark/kova-dark.png` | Rendered wallpaper for runtime use |
| `boot/syslinux/splash.svg` | BIOS boot menu background source (640×480) |
| `boot/syslinux/splash.png` | Rendered Syslinux background; mirrored to `iso/profile/syslinux/splash.png` |
| `boot/grub/kova/theme.txt` | Installed-system GRUB theme definition |
| `boot/grub/kova/background.png` | Installed-system GRUB background (1920×1080) |
| `boot/plymouth/plymouthd.conf` | Plymouth daemon config selecting the `kova` theme |
| `boot/plymouth/kova/kova.plymouth` | Plymouth script-theme descriptor |
| `boot/plymouth/kova/kova.script` | Plymouth splash script (real boot progress only) |
| `boot/plymouth/kova/mark.png` | Plymouth splash monogram (96×96, transparent) |
| `boot/plymouth/kova/wordmark.png` | Plymouth splash wordmark (424×128, transparent) |
| `boot/plymouth/kova/descriptor.png` | Plymouth splash descriptor line (260×16, transparent) |
| `boot/plymouth/kova/track.png` | Plymouth progress track (260×3) |
| `boot/plymouth/kova/progress.png` | Plymouth progress fill (260×3, lime) |
| `tokens/colors.json` | Machine-readable mirror of `shell/theme/Tokens.qml` |
| `os-release`, `issue`, `motd` | System identity text |
| `bluetooth-main.conf`, `kova-radio-init.service`, `update.conf`, `kova-repo.conf` | Runtime configuration |
| `packages-installed.txt` | Installed target package manifest |
| `../site/index.html` | KOVA GitHub Pages landing page, published alongside `repo/` |

## Token parity

`shell/theme/Tokens.qml` is the runtime source of truth for the Quickshell
design system. `tokens/colors.json` mirrors its color, gradient, typography,
spacing, geometry, motion, and shadow tokens for build/brand tooling.
`scripts/check.sh` fails if either file drifts from the other; update both in
the same change.

## Desktop integration

Quickshell renders the desktop, lock screen, and preview through the shared
`BrandBackdrop` component (`shell/components/BrandBackdrop.qml`). It loads
`/usr/share/kova/branding/wallpapers/default-dark/kova-dark.png` from the
bundled branding layer and falls back to the same token gradient, grid, and
accent line if the asset is unavailable. The installer launcher entry uses the
`kova` icon, staged to
`/usr/share/icons/hicolor/scalable/apps/kova.svg` from `branding/icons/kova.svg`.

## Build integration

`scripts/build-iso.sh`, `scripts/build-update.sh`, and
`packaging/PKGBUILD` copy the entire `branding/` directory to
`/usr/share/kova/branding` in the live image, update bundle, and `kova-system`
package. They also stage `branding/icons/kova.svg` into the hicolor icon theme
for the installer launcher. The installed target receives the same layer
through the package, the installer/postinstall copy of `/usr/share/kova`, and
the icon path.

Bootloaders read their own system locations, so boot assets must be staged
explicitly rather than assumed to load from `/usr/share/kova/branding`:

- **ISO BIOS:** Syslinux uses `iso/profile/syslinux/splash.png`, which is kept
  byte-identical to `branding/boot/syslinux/splash.png` and checked by
  `scripts/check.sh`.
- **ISO UEFI:** systemd-boot is text-only; its menu labels and timeout live in
  `iso/profile/efiboot/loader/`.
- **Startup splash:** `branding/boot/plymouth/kova` and
  `branding/boot/plymouth/plymouthd.conf` are staged into
  `/usr/share/plymouth/themes/kova` and `/etc/plymouth/plymouthd.conf` by both
  build scripts and by `scripts/kova-postinstall.sh`. The live image masks
  `plymouth-quit.service` / `plymouth-quit-wait.service` so the splash remains
  visible through boot and session setup. Plymouth holds DRM/KMS master while
  it is visible, so `kova-session` releases it immediately before exec'ing
  Hyprland/Niri; waiting for Quickshell would block the compositor from taking
  over the display. A trap (and a `.zprofile` fallback) releases the splash on
  early failures so the TTY1 fallback remains usable. The accessibility entry
  does not pass `quiet splash`. Installed systems use the standard Plymouth
  handoff into SDDM. The theme and config are embedded by the `plymouth`
  mkinitcpio hook; `scripts/kova-postinstall.sh` configures the hook, and
  `kova update` rebuilds the initramfs when applying a bundle to a configured
  installed system.
- **Installed systems:** GRUB uses the theme from
  `/usr/share/kova/branding/boot/grub/kova/theme.txt`, wired by
  `scripts/kova-postinstall.sh` through `GRUB_THEME` in `/etc/default/grub`.
