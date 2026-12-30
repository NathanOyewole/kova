# Changelog

All notable changes to TermWall are documented here.

## [0.2.0-alpha.2] - 2026-12-16

### Added

- Wallhaven wallpaper metadata retrieval.
- Kitty-based wallpaper previews.
- Local preview cache.
- Original-resolution wallpaper downloads.
- Automatic image format detection.
- Local favorites management.
- Favorite removal.
- Download history tracking.
- XDG-compatible data storage.

### Improved

- Modular command architecture.
- Symlink-safe script path resolution.
- Explicit dependency validation.
- Atomic downloads using temporary files.
- Download duplicate detection.

### Storage

- Wallpapers: `~/.local/share/termwall/wallpapers`
- Favorites: `~/.local/share/termwall/favorites`
- Cache: `~/.local/share/termwall/cache`
- History: `~/.local/share/termwall/history`

### Dependencies

- Bash
- curl
- jq
- Kitty