#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
epoch="${SOURCE_DATE_EPOCH:-$(git -C "$REPO_DIR" log -1 --format=%ct)}"

if [[ ! "$epoch" =~ ^[0-9]+$ ]]; then
    echo "source-date-epoch: expected a numeric SOURCE_DATE_EPOCH or a Git checkout" >&2
    exit 1
fi

printf '%s\n' "$epoch"
