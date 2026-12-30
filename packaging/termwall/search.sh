#!/usr/bin/env bash

termwall_search_command() {
  local query="${1:-}"
  local page=1
  local sorting="relevance"

  shift || true

  while [[ $# -gt 0 ]]; do
    case "$1" in
    --page)
      page="${2:-}"
      shift 2
      ;;
    --sorting)
      sorting="${2:-}"
      shift 2
      ;;
    *)
      echo "Unknown option: $1"
      return 1
      ;;
    esac
  done

  if [[ -z "$query" ]]; then
    echo "Usage: termwall search <query> [--page N] [--sorting METHOD]"
    return 1
  fi

  echo
  echo "TERMWALL / WALLHAVEN DISCOVERY"
  echo "────────────────────────────────────────"

  local response

  if ! response=$(wallhaven_search "$query" "$page" "$sorting"); then
    return 1
  fi

  echo "$response" | jq -r '
        "Query: \(.meta.query)",
        "Page: \(.meta.current_page)/\(.meta.last_page)",
        "Total results: \(.meta.total)",
        "",
        (.data[] |
            "ID:         \(.id)\n" +
            "Resolution: \(.resolution)\n" +
            "File type:  \(.file_type)\n" +
            "Page:       \(.url)\n" +
            "Image:      \(.path)\n" +
            "────────────────────────────────────────"
        )
    '
}
