#!/usr/bin/env bash

WALLHAVEN_API="https://wallhaven.cc/api/v1"

# Validate Wallhaven wallpaper IDs.
wallhaven_valid_id() {
  [[ "${1:-}" =~ ^[a-zA-Z0-9]{6}$ ]]
}

# Search Wallhaven. SFW only.
wallhaven_search() {
  local query="${1:-}"
  local page="${2:-1}"
  local sorting="${3:-relevance}"

  [[ -n "$query" ]] || {
    printf 'Error: Search query cannot be empty.\n' >&2
    return 1
  }

  [[ "$page" =~ ^[1-9][0-9]*$ ]] || {
    printf 'Error: Invalid page number.\n' >&2
    return 1
  }

  case "$sorting" in
  relevance | random | date_added | views | favorites | toplist) ;;
  *)
    printf 'Error: Invalid sorting method: %s\n' "$sorting" >&2
    return 1
    ;;
  esac

  curl -fsSG \
    --max-time 30 \
    --connect-timeout 10 \
    --retry 2 \
    --ipv4 \
    "$WALLHAVEN_API/search" \
    --data-urlencode "q=$query" \
    --data-urlencode "purity=100" \
    --data-urlencode "sorting=$sorting" \
    --data-urlencode "page=$page"
}

# Retrieve metadata for one wallpaper.
wallhaven_get() {
  local id="${1:-}"

  if ! wallhaven_valid_id "$id"; then
    printf 'Error: Invalid wallpaper ID: %s\n' "$id" >&2
    return 1
  fi

  curl -fsSG \
    --max-time 30 \
    --connect-timeout 10 \
    --retry 2 \
    --ipv4 \
    "$WALLHAVEN_API/w/$id"
}

# Download a URL safely to a destination.
wallhaven_download_url() {
  local url="$1"
  local destination="$2"
  local temporary="${destination}.part"

  if [[ ! "$url" =~ ^https:// ]]; then
    printf 'Error: Refusing non-HTTPS download URL.\n' >&2
    return 1
  fi

  if ! curl -fL \
    --silent \
    --show-error \
    --connect-timeout 10 \
    --max-time 180 \
    --retry 2 \
    --retry-delay 1 \
    --output "$temporary" \
    "$url"; then
    rm -f "$temporary"
    printf 'Error: Download failed.\n' >&2
    return 1
  fi

  if [[ ! -s "$temporary" ]]; then
    rm -f "$temporary"
    printf 'Error: Downloaded file is empty.\n' >&2
    return 1
  fi

  mv -- "$temporary" "$destination"
}
