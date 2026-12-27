# Changelog

All notable changes to KOVA Linux are recorded here. Versions follow the
`VERSION` file and release tags `v<version>`.

## [Unreleased]

### Added

- Local QA gate (`scripts/check.sh`) and VirtualBox/hardware test matrix.
- Roadmap toward the first stable release, adaptive hardware profiles, desktop
  essentials, Helium default browser with Firefox fallback, and installer
  hardening (in progress).

### Changed

- Rolling `main-latest` update channel publishes KOVA-layer bundles on every push
  to `main` without attaching an ISO.

### Fixed

- Live ISO desktop session falls back to a usable tty1 shell and uses software
  rendering when VirtualBox graphics cannot initialize.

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
