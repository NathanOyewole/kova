#!/usr/bin/env bash

termwall_download_command() {
  local id="${1:-}"
  local metadata
  local image_url
  local resolution
  local file_type
  local extension
  local filename
  local destination

  check_dependencies curl jq date || return 1

  if ! wallhaven_valid_id "$id"; then
    printf 'Usage: termwall download <wallpaper-id>\n' >&2
    return 1
  fi

  metadata="$(wallhaven_get "$id")" || {
    printf 'Error: Could not retrieve wallpaper metadata.\n' >&2
    return 1
  }

  image_url="$(jq -er '.data.path' <<<"$metadata")" || {
    printf 'Error: Original image URL not found.\n' >&2
    return 1
  }

  resolution="$(jq -r '.data.resolution // "unknown"' <<<"$metadata")"
  file_type="$(jq -r '.data.file_type // "image/jpeg"' <<<"$metadata")"

  case "$file_type" in
  image/jpeg) extension="jpg" ;;
  image/png) extension="png" ;;
  image/webp) extension="webp" ;;
  *)
    printf 'Error: Unsupported image type: %s\n' "$file_type" >&2
    return 1
    ;;
  esac

  filename="${id}-${resolution}.${extension}"
  destination="$TERMWALL_WALLPAPER_DIR/$filename"

  mkdir -p "$TERMWALL_WALLPAPER_DIR"

  if [[ -f "$destination" ]]; then
    printf 'Already downloaded: %s\n' "$destination"
    return 0
  fi

  printf 'Downloading wallpaper %s...\n' "$id"
  printf 'Resolution: %s\n' "$resolution"
  printf 'Format: %s\n\n' "$file_type"

  wallhaven_download_url "$image_url" "$destination" || return 1

  printf 'Download complete.\n'
  printf 'Saved to: %s\n' "$destination"

  touch "$TERMWALL_HISTORY_FILE"

  printf '%s\t%s\t%s\n' \
    "$id" \
    "$filename" \
    "$(date -Iseconds)" >>"$TERMWALL_HISTORY_FILE"
}
