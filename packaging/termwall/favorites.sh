#!/usr/bin/env bash

termwall_favorite_command() {
  local id="${1:-}"
  local favorites_file="$TERMWALL_FAVORITES_FILE"

  if ! wallhaven_valid_id "$id"; then
    printf 'Usage: termwall favorite <wallpaper-id>\n' >&2
    return 1
  fi

  mkdir -p "$(dirname "$favorites_file")"
  touch "$favorites_file"

  if grep -Fxq "$id" "$favorites_file"; then
    printf 'Already in favorites: %s\n' "$id"
    return 0
  fi

  printf '%s\n' "$id" >>"$favorites_file"

  printf 'Added to favorites: %s\n' "$id"
  printf 'https://wallhaven.cc/w/%s\n' "$id"
}

termwall_unfavorite_command() {
  local id="${1:-}"
  local favorites_file="$TERMWALL_FAVORITES_FILE"
  local temporary

  if ! wallhaven_valid_id "$id"; then
    printf 'Usage: termwall unfavorite <wallpaper-id>\n' >&2
    return 1
  fi

  if [[ ! -f "$favorites_file" ]] || ! grep -Fxq "$id" "$favorites_file"; then
    printf 'Wallpaper is not in your favorites: %s\n' "$id"
    return 1
  fi

  temporary="$(mktemp)"

  grep -Fxv "$id" "$favorites_file" >"$temporary" || true
  mv -- "$temporary" "$favorites_file"

  printf 'Removed from favorites: %s\n' "$id"
}

termwall_favorites_command() {
  local favorites_file="$TERMWALL_FAVORITES_FILE"

  if [[ ! -f "$favorites_file" ]] || [[ ! -s "$favorites_file" ]]; then
    printf 'Your favorites collection is empty.\n'
    return 0
  fi

  printf '\nTERMWALL / FAVORITES\n'
  printf '%s\n' '────────────────────────────────'

  while IFS= read -r id; do
    [[ -n "$id" ]] || continue

    printf '  %-8s https://wallhaven.cc/w/%s\n' "$id" "$id"
  done <"$favorites_file"

  printf '%s\n' '────────────────────────────────'
  printf 'Total: %s\n' "$(grep -c . "$favorites_file" || true)"
}
