#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [ "$#" -ne 2 ]; then
    echo "Usage: $0 <iso> <memory-mib>" >&2
    exit 2
fi

ISO="$(realpath "$1")"
MEMORY="$2"
if [ ! -s "$ISO" ]; then
    echo "test-iso-boot: ISO not found or empty: $ISO" >&2
    exit 1
fi
if [[ ! "$MEMORY" =~ ^[0-9]+$ ]] || [ "$MEMORY" -lt 2048 ]; then
    echo "test-iso-boot: memory must be at least 2048 MiB" >&2
    exit 2
fi
command -v expect >/dev/null 2>&1 || {
    echo "test-iso-boot: expect is required" >&2
    exit 1
}
command -v qemu-system-x86_64 >/dev/null 2>&1 || {
    echo "test-iso-boot: qemu-system-x86_64 is required" >&2
    exit 1
}

LOG="${KOVA_VM_LOG:-$(mktemp "${TMPDIR:-/tmp}/kova-vm-boot.XXXXXX.log")}"
export KOVA_VM_ISO="$ISO"
export KOVA_VM_MEMORY="$MEMORY"
export KOVA_VM_LOG="$LOG"

echo "[KOVA] Booting $ISO with ${MEMORY} MiB RAM; serial log: $LOG"
if ! timeout --foreground 660s expect "$REPO_DIR/scripts/test-iso-boot.exp"; then
    echo "[KOVA] VM boot smoke test failed; last serial output:" >&2
    tail -n 100 "$LOG" >&2 || true
    exit 1
fi
echo "[KOVA] VM boot smoke test passed (${MEMORY} MiB RAM)."
