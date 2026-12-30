#!/usr/bin/env bash

set -Eeuo pipefail

# ============================================================
# TERMWALL
# Terminal Wallpaper Viewer & Discovery CLI
# Version: 0.2.0-alpha.2
# ============================================================

VERSION="0.2.0-alpha.2"

SCRIPT_PATH="$(readlink -f -- "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(dirname -- "$SCRIPT_PATH")"

DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/termwall"

TERMWALL_WALLPAPER_DIR="$DATA_HOME/wallpapers"
TERMWALL_FAVORITES_FILE="$DATA_HOME/favorites/list.txt"
TERMWALL_CACHE_DIR="$DATA_HOME/cache"
TERMWALL_HISTORY_FILE="$DATA_HOME/history/downloads.tsv"

WALLPAPER_DIR="${TERM_WALL_DIR:-$TERMWALL_WALLPAPER_DIR}"
TERMWALL_WALLPAPER_DIR="$WALLPAPER_DIR"

VERSION="0.2.0-alpha.2"
RENDERER="kitten"

# ============================================================
# MODULE LOADING
# ============================================================

load_modules() {
  local module

  for module in \
    "$SCRIPT_DIR/sources/wallhaven.sh" \
    "$SCRIPT_DIR/commands/search.sh" \
    "$SCRIPT_DIR/commands/preview.sh" \
    "$SCRIPT_DIR/commands/download.sh" \
    "$SCRIPT_DIR/commands/favorites.sh"
  do
    if [[ ! -f "$module" ]]; then
      printf 'Error: Required module not found:\n  %s\n' "$module" >&2
      return 1
    fi

    source "$module"
  done
}

# ============================================================
# UTILITIES
# ============================================================

check_dependencies() {
  local dependency

  for dependency in "$@"; do
    if ! command -v "$dependency" >/dev/null 2>&1; then
      printf 'Error: Missing dependency: %s\n' "$dependency" >&2
      return 1
    fi
  done
}

check_wallpaper_directory() {
  if [[ ! -d "$WALLPAPER_DIR" ]]; then
    printf 'Error: Wallpaper directory not found: %s\n' "$WALLPAPER_DIR" >&2
    return 1
  fi
}

# ============================================================
# LOCAL WALLPAPER DISCOVERY
# ============================================================

get_wallpapers() {
  find "$WALLPAPER_DIR" -type f \
    \( -iname '*.jpg' \
    -o -iname '*.jpeg' \
    -o -iname '*.png' \
    -o -iname '*.webp' \
    -o -iname '*.gif' \) \
    -print0 | sort -z
}

load_wallpapers() {
  local -a found=()

  mapfile -d '' -t found < <(get_wallpapers)

  if [[ ${#found[@]} -eq 0 ]]; then
    printf 'No wallpapers found in: %s\n' "$WALLPAPER_DIR" >&2
    return 1
  fi

  wallpapers=("${found[@]}")
}

# ============================================================
# IMAGE RENDERING
# ============================================================

render() {
  local image="$1"

  if [[ ! -f "$image" ]]; then
    printf 'Error: Image not found: %s\n' "$image" >&2
    return 1
  fi

  clear
  "$RENDERER" icat --align=center "$image"

  printf '\n'
  printf '────────────────────────────────\n'
  printf ' TERMWALL v%s\n' "$VERSION"
  printf ' %s\n' "$(basename "$image")"
  printf '────────────────────────────────\n'
}

# ============================================================
# RANDOM WALLPAPER
# ============================================================

random_wallpaper() {
  check_dependencies kitten find sort clear || return 1
  check_wallpaper_directory || return 1
  load_wallpapers || return 1

  local index=$((RANDOM % ${#wallpapers[@]}))

  render "${wallpapers[$index]}"
}

# ============================================================
# INTERACTIVE BROWSER
# ============================================================

browse_wallpapers() {
  check_dependencies kitten find sort clear || return 1
  check_wallpaper_directory || return 1
  load_wallpapers || return 1

  local index=0
  local key

  while true; do
    render "${wallpapers[$index]}" || return 1

    printf ' [%d/%d]\n\n' "$((index + 1))" "${#wallpapers[@]}"
    printf ' [N] Next   [P] Previous\n'
    printf ' [R] Random [Q] Quit\n'

    IFS= read -rsn1 key || break

    case "$key" in
    n | N)
      index=$(((index + 1) % ${#wallpapers[@]}))
      ;;
    p | P)
      index=$(((index - 1 + ${#wallpapers[@]}) % ${#wallpapers[@]}))
      ;;
    r | R)
      index=$((RANDOM % ${#wallpapers[@]}))
      ;;
    q | Q)
      clear
      printf 'TermWall closed.\n'
      break
      ;;
    esac
  done
}

# ============================================================
# LIST WALLPAPERS
# ============================================================

list_wallpapers() {
  check_dependencies find sort || return 1
  check_wallpaper_directory || return 1
  load_wallpapers || return 1

  printf '\nTERMWALL / LOCAL LIBRARY\n'
  printf '%s\n' '────────────────────────────────'

  local image

  for image in "${wallpapers[@]}"; do
    printf '  %s\n' "$(basename "$image")"
  done

  printf '%s\n' '────────────────────────────────'
  printf 'Total: %d wallpapers\n' "${#wallpapers[@]}"
}

# ============================================================
# IMAGE INFORMATION
# ============================================================

image_info() {
  local image="${1:-}"

  if [[ -z "$image" || ! -f "$image" ]]; then
    printf 'Usage: termwall info <image-path>\n' >&2
    return 1
  fi

  check_dependencies file du realpath cut || return 1

  printf '\nIMAGE INFORMATION\n'
  printf '%s\n' '────────────────────────────────'
  printf 'Name:     %s\n' "$(basename "$image")"
  printf 'Size:     %s\n' "$(du -h "$image" | cut -f1)"
  printf 'Format:   %s\n' "$(file -b "$image")"
  printf 'Location: %s\n' "$(realpath "$image")"
}

# ============================================================
# WALLHAVEN SEARCH
# ============================================================

search_wallpapers() {
  check_dependencies curl jq || return 1
  shift
  termwall_search_command "$@"
}

# ============================================================
# HELP
# ============================================================

show_help() {
  cat <<EOF

TERMWALL v$VERSION
Terminal Wallpaper Viewer & Discovery CLI

USAGE:
  termwall <command> [arguments]

LOCAL LIBRARY:
  random                  Display a random local wallpaper
  browse                  Browse local wallpapers
  list                    List downloaded wallpapers
  info <image-path>       Show image information

WALLHAVEN:
  search <query>          Search wallpapers
  preview <id>            Preview a wallpaper in Kitty
  download <id>           Download original wallpaper

FAVORITES:
  favorite <id>           Add wallpaper to favorites
  unfavorite <id>         Remove wallpaper from favorites
  favorites               List saved favorites

SEARCH OPTIONS:
  --page <number>         Select result page
  --sorting <method>      Select sorting method

SORTING:
  relevance
  random
  date_added
  views
  favorites
  toplist

GENERAL:
  help                    Display help
  --version               Display version

EXAMPLES:
  termwall search "cyberpunk"
  termwall search "anime" --sorting toplist
  termwall preview 8g8zro
  termwall download 8g8zro
  termwall favorite 8g8zro
  termwall favorites
  termwall unfavorite 8g8zro

STORAGE:
  Wallpapers: $TERMWALL_WALLPAPER_DIR
  Favorites:  $TERMWALL_FAVORITES_FILE
  Cache:      $TERMWALL_CACHE_DIR
  History:    $TERMWALL_HISTORY_FILE

EOF
}

# ============================================================
# MAIN
# ============================================================

main() {
  local command="${1:-help}"

  case "$command" in
  random)
    random_wallpaper
    ;;
  browse)
    browse_wallpapers
    ;;
  list)
    list_wallpapers
    ;;
  info)
    image_info "${2:-}"
    ;;
  search)
    search_wallpapers "$@"
    ;;
  preview)
    shift
    termwall_preview_command "$@"
    ;;
  download)
    shift
    termwall_download_command "$@"
    ;;
  favorite)
    shift
    termwall_favorite_command "$@"
    ;;
  unfavorite)
    shift
    termwall_unfavorite_command "$@"
    ;;
  favorites)
    termwall_favorites_command
    ;;
  help | --help | -h)
    show_help
    ;;
  --version | -v)
    printf 'TermWall v%s\n' "$VERSION"
    ;;
  *)
    printf 'Unknown command: %s\n' "$command" >&2
    printf "Run 'termwall help' for available commands.\n" >&2
    return 1
    ;;
  esac
}

# ============================================================
# INITIALIZATION
# ============================================================

declare -a wallpapers=()

mkdir -p \
  "$TERMWALL_WALLPAPER_DIR" \
  "$TERMWALL_CACHE_DIR" \
  "$(dirname "$TERMWALL_FAVORITES_FILE")" \
  "$(dirname "$TERMWALL_HISTORY_FILE")"

load_modules || exit 1

main "$@"
