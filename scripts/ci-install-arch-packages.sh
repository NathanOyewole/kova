#!/usr/bin/env bash
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "ci-install-arch-packages: must run as root" >&2
    exit 1
fi

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SNAPSHOT="$(tr -d '[:space:]' < "$REPO_DIR/.github/archlinux-snapshot")"
if [[ ! "$SNAPSHOT" =~ ^[0-9]{4}/[0-9]{2}/[0-9]{2}$ ]]; then
    echo "ci-install-arch-packages: invalid Arch archive date: $SNAPSHOT" >&2
    exit 1
fi

printf 'Server = https://archive.archlinux.org/repos/%s/$repo/os/$arch\n' \
    "$SNAPSHOT" > /etc/pacman.d/mirrorlist

pacman-key --init
pacman-key --populate archlinux
pacman -Syyuu --noconfirm --needed "$@"

RUST_VERSION="$(sed -n 's/^channel = "\([^"]*\)"/\1/p' "$REPO_DIR/rust-toolchain.toml")"
if [ -z "$RUST_VERSION" ]; then
    echo "ci-install-arch-packages: rust-toolchain.toml has no pinned channel" >&2
    exit 1
fi
rustup toolchain install "$RUST_VERSION" --profile minimal
rustup default "$RUST_VERSION"
