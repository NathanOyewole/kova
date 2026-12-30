#!/usr/bin/env bash

termwall_preview_command() {
  local id="${1:-}"
  local metadata
  local image_url
  local cache_file
  local cache_dir="$TERMWALL_CACHE_DIR"

  check_dependencies curl jq kitten clear || return 1

  if ! wallhaven_valid_id "$id"; then
    printf 'Usage: termwall preview <wallpaper-id>\n' >&2
    return 1
  fi

  metadata="$(wallhaven_get "$id")" || {
    printf 'Error: Could not retrieve wallpaper metadata.\n' >&2
    return 1
  }

  image_url="$(jq -er '.data.thumbs.large // .data.path' <<<"$metadata")" || {
    printf 'Error: Preview image URL not found.\n' >&2
    return 1
  }

  mkdir -p "$cache_dir"

  cache_file="$cache_dir/${id}-preview.jpg"

  if [[ ! -s "$cache_file" ]]; then
    printf 'Fetching preview for %s...\n' "$id"
    wallhaven_download_url "$image_url" "$cache_file" || return 1
  fi

  clear
  kitten icat --align=center "$cache_file"

  printf '\n'
  printf '────────────────────────────────────────\n'
  printf ' TERMWALL / PREVIEW\n'
  printf ' ID:         %s\n' "$id"
  printf ' Resolution: %s\n' "$(jq -r '.data.resolution // "Unknown"' <<<"$metadata")"
  printf ' Category:   %s\n' "$(jq -r '.data.category // "Unknown"' <<<"$metadata")"
  printf ' Favorites:  %s\n' "$(jq -r '.data.favorites // 0' <<<"$metadata")"
  printf ' Source:     https://wallhaven.cc/w/%s\n' "$id"
  printf '────────────────────────────────────────\n'
}
