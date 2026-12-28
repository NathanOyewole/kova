#!/usr/bin/env bash
# Install the pinned, checksum-verified Helium browser into a Linux root.
# Usage: kova-install-helium [TARGET_ROOT]   (default: /)
set -euo pipefail

TARGET_ARG="${1:-/}"
if [ "$TARGET_ARG" = "/" ]; then
    TARGET="/"
    if [ "$(id -u)" -ne 0 ]; then
        echo "kova-install-helium: must be run as root for /" >&2
        exit 1
    fi
else
    TARGET="$(realpath -m "$TARGET_ARG")"
    mkdir -p "$TARGET"
fi

VERSION="${KOVA_HELIUM_VERSION:-0.23.4.1}"
ARCH="x86_64"
URL="https://github.com/imputnet/helium-linux/releases/download/${VERSION}/helium-${VERSION}-${ARCH}_linux.tar.xz"
SHA256="05ecfa04c5a3297046156afccb72c3962d2108fa46d9566399e03a763d3fd3fa"

say() { printf '[KOVA] %s\n' "$*"; }
die() { printf 'kova-install-helium: %s\n' "$*" >&2; exit 1; }

say "Installing Helium ${VERSION} into ${TARGET}..."
if [ -x "$TARGET/opt/helium-browser-bin/helium-wrapper" ] \
    && [ -L "$TARGET/usr/bin/helium-browser" ]; then
    say "Helium is already installed; skipping."
    exit 0
fi

CACHE_DIR="${KOVA_HELIUM_CACHE:-$TARGET/var/cache/kova}"
ARCHIVE="$CACHE_DIR/helium-${VERSION}-${ARCH}.tar.xz"
mkdir -p "$CACHE_DIR" "$TARGET/opt" "$TARGET/usr/bin" \
    "$TARGET/usr/share/applications" \
    "$TARGET/usr/share/icons/hicolor/256x256/apps" \
    "$TARGET/usr/share/pixmaps"

if ! printf '%s  %s\n' "$SHA256" "$ARCHIVE" | sha256sum -c - >/dev/null 2>&1; then
    command -v curl >/dev/null 2>&1 || die "curl is required to download Helium"
    say "Downloading Helium (${VERSION})..."
    rm -f "$ARCHIVE" "$ARCHIVE.part"
    curl -fL --retry 3 --connect-timeout 20 -o "$ARCHIVE.part" "$URL"
    mv "$ARCHIVE.part" "$ARCHIVE"
fi
printf '%s  %s\n' "$SHA256" "$ARCHIVE" | sha256sum -c - >/dev/null \
    || die "Helium checksum mismatch"

WORK="$(mktemp -d "$CACHE_DIR/helium-extract.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
tar -xJf "$ARCHIVE" -C "$WORK"
SRC="$WORK/helium-${VERSION}-${ARCH}_linux"
if [ ! -d "$SRC" ]; then
    SRC="$(find "$WORK" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
fi
[ -n "$SRC" ] && [ -x "$SRC/helium-wrapper" ] \
    || die "Helium archive did not contain helium-wrapper"

rm -rf "$TARGET/opt/helium-browser-bin"
mkdir -p "$TARGET/opt/helium-browser-bin"
cp -a "$SRC/." "$TARGET/opt/helium-browser-bin/"
chmod 755 "$TARGET/opt/helium-browser-bin/helium-wrapper"
if [ -f "$TARGET/opt/helium-browser-bin/chrome-sandbox" ]; then
    chmod 4755 "$TARGET/opt/helium-browser-bin/chrome-sandbox"
fi
# Drop developer-only and non-English payload from the bundled Chromium tree.
rm -f "$TARGET/opt/helium-browser-bin/chromedriver"
if [ -d "$TARGET/opt/helium-browser-bin/locales" ]; then
    find "$TARGET/opt/helium-browser-bin/locales" -type f \
        ! -name 'en-US*' ! -name 'en-GB*' -delete
fi
if [ -d "$TARGET/opt/helium-browser-bin/hyphen-data" ]; then
    find "$TARGET/opt/helium-browser-bin/hyphen-data" -type f \
        ! -name 'hyph-en-*' ! -name 'manifest.json' -delete
fi
ln -sfn /opt/helium-browser-bin/helium-wrapper "$TARGET/usr/bin/helium-browser"

if [ -f "$TARGET/opt/helium-browser-bin/product_logo_256.png" ]; then
    install -Dm644 "$TARGET/opt/helium-browser-bin/product_logo_256.png" \
        "$TARGET/usr/share/icons/hicolor/256x256/apps/helium-browser.png"
    install -Dm644 "$TARGET/opt/helium-browser-bin/product_logo_256.png" \
        "$TARGET/usr/share/pixmaps/helium-browser.png"
fi

cat > "$TARGET/usr/share/applications/helium.desktop" <<'EOF'
[Desktop Entry]
Version=1.0
Name=Helium
Comment=Private, fast, and honest web browser
Exec=helium-browser %U
Icon=helium-browser
Terminal=false
Type=Application
Categories=Network;WebBrowser;
MimeType=text/html;text/xml;application/xhtml+xml;x-scheme-handler/http;x-scheme-handler/https;
StartupNotify=true
StartupWMClass=Helium
EOF
chmod 644 "$TARGET/usr/share/applications/helium.desktop"

if [ "${KOVA_KEEP_HELIUM_CACHE:-0}" != "1" ]; then
    rm -f "$ARCHIVE"
    rmdir "$CACHE_DIR" 2>/dev/null || true
fi
say "Helium ${VERSION} installed."
