#!/usr/bin/env bash
# Capture a region or full output with grim/slurp and notify the KOVA shell.
set -euo pipefail

DIR="${HOME:-/tmp}/Pictures/Screenshots"
mkdir -p "$DIR"
FILE="$DIR/kova-$(date +%Y%m%d-%H%M%S).png"

if ! command -v grim >/dev/null 2>&1; then
    printf 'kova-screenshot: grim is not installed\n' >&2
    exit 1
fi

if command -v slurp >/dev/null 2>&1; then
    GEOMETRY="$(slurp 2>/dev/null || true)"
    if [ -z "$GEOMETRY" ]; then
        exit 0
    fi
    grim -g "$GEOMETRY" "$FILE"
else
    grim "$FILE"
fi

if command -v qs >/dev/null 2>&1; then
    qs -p /usr/share/kova/shell ipc call kova notify "SCREENSHOT SAVED" "$FILE" >/dev/null 2>&1 || true
fi
printf '%s\n' "$FILE"
