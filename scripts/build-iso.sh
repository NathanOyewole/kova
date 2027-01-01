#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CACHE_DIR="${KOVA_BUILD_DIR:-$HOME/.cache/kova-iso}"
STAGE_DIR="$CACHE_DIR/profile"
WORK_DIR="$CACHE_DIR/work"
OUT_DIR="$REPO_DIR/iso/out"
VERSION="${KOVA_VERSION:-$(tr -d '[:space:]' < "$REPO_DIR/VERSION")}"
VERSION_DEFINE="-DKOVA_VERSION=\"$VERSION\""
TAG_SUFFIX="${KOVA_TAG_SUFFIX:-}"
SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-$(bash "$REPO_DIR/scripts/source-date-epoch.sh" "$REPO_DIR")}"
export SOURCE_DATE_EPOCH

echo "[KOVA] Staging archiso profile (v$VERSION)..."
sudo rm -rf "$STAGE_DIR" "$WORK_DIR"
mkdir -p "$CACHE_DIR" "$OUT_DIR"
cp -a "$REPO_DIR/iso/profile" "$STAGE_DIR"

# Stamp the release version into the archiso profile used for this build.
# Tag suffixes (e.g. "-test.1") become part of the ISO filename so the image
# name always matches its git tag: kova-0.1.1-test.1-x86_64.iso.
sed -i "s/^iso_version=.*/iso_version=\"${VERSION}${TAG_SUFFIX}\"/" "$STAGE_DIR/profiledef.sh"

if [ "${KOVA_CI_VM_TEST:-0}" = "1" ]; then
    sed -i '/^APPEND / s/$/ console=ttyS0,115200n8 systemd.show_status=true/' \
        "$STAGE_DIR/syslinux/archiso_sys-linux.cfg"
fi

# Build kova-cli, kova-desktop, kova-system, and termwall packages and add a
# local file:// repository for mkarchiso. The live image and offline-cloned
# target then own KOVA files through pacman.
LOCAL_REPO_DIR="$CACHE_DIR/local-repo/x86_64"
KOVA_REPO_DIR="$LOCAL_REPO_DIR" \
KOVA_REPO_BUILD_DIR="$CACHE_DIR/repo-build" \
KOVA_REPO_ARCH="x86_64" \
    "$REPO_DIR/scripts/build-repo.sh"
mapfile -t LOCAL_PKGS < <(find "$LOCAL_REPO_DIR" -maxdepth 1 \
    \( -name 'kova-*.pkg.tar.zst' -o -name 'termwall-*.pkg.tar.zst' \) -type f | sort)
for component in kova-cli kova-desktop kova-system; do
    compgen -G "$LOCAL_REPO_DIR/${component}-${VERSION}-*.pkg.tar.zst" >/dev/null \
        || {
            echo "[KOVA] error: build-repo did not produce $component" >&2
            exit 1
        }
done
compgen -G "$LOCAL_REPO_DIR/termwall-*.pkg.tar.zst" >/dev/null \
    || {
        echo "[KOVA] error: build-repo did not produce termwall" >&2
        exit 1
    }
printf '\n[kova-repo]\nSigLevel = Optional DatabaseOptional\nServer = file://%s\n' \
    "$LOCAL_REPO_DIR" >> "$STAGE_DIR/pacman.conf"

AIROOT="$STAGE_DIR/airootfs"
mkdir -p \
    "$AIROOT/usr/libexec/kova" \
    "$AIROOT/usr/local/bin" \
    "$AIROOT/usr/share/kova" \
    "$AIROOT/usr/share/kova/local" \
    "$AIROOT/usr/share/plymouth/themes" \
    "$AIROOT/etc/pacman.d" \
    "$AIROOT/etc/plymouth" \
    "$AIROOT/etc/skel/.config/hypr" \
    "$AIROOT/etc/skel/.config/niri" \
    "$AIROOT/etc/skel/.config/kitty" \
    "$AIROOT/etc/sddm.conf.d"

# Configure the live root's pacman and keep the local packages for network
# installs (where pacstrap cannot rely on the published repository yet).
cp "$REPO_DIR/iso/profile/pacman.conf" "$AIROOT/etc/pacman.conf"
printf '\nInclude = /etc/pacman.d/kova-repo.conf\n' >> "$AIROOT/etc/pacman.conf"
install -Dm644 "$REPO_DIR/branding/kova-repo.conf" \
    "$AIROOT/etc/pacman.d/kova-repo.conf"
cp "${LOCAL_PKGS[@]}" "$AIROOT/usr/share/kova/local/"

echo "[KOVA] Compiling native C++ telemetry and kova CLI..."
g++ -O2 -std=c++17 $VERSION_DEFINE "$REPO_DIR/core/telemetry.cpp" \
    -o "$AIROOT/usr/libexec/kova/kova-telemetry"
g++ -O2 -std=c++17 $VERSION_DEFINE "$REPO_DIR/core/kova.cpp" \
    -o "$AIROOT/usr/local/bin/kova"
chmod 755 "$AIROOT/usr/libexec/kova/kova-telemetry" \
          "$AIROOT/usr/local/bin/kova"

# Fail early if the preinstalled CLI cannot run on the build host.
"$AIROOT/usr/local/bin/kova" --version | grep -q "$VERSION"
test -x "$AIROOT/usr/libexec/kova/kova-telemetry"

echo "[KOVA] Installing shell, compositor configs, branding, and scripts..."
rm -rf "$AIROOT/usr/share/kova/shell" "$AIROOT/usr/share/kova/compositor" \
       "$AIROOT/usr/share/kova/branding" "$AIROOT/usr/share/kova/licenses"
cp -a "$REPO_DIR/shell" "$AIROOT/usr/share/kova/shell"
cp -a "$REPO_DIR/compositor" "$AIROOT/usr/share/kova/compositor"
cp -a "$REPO_DIR/branding" "$AIROOT/usr/share/kova/branding"
install -Dm644 "$REPO_DIR/branding/icons/kova.svg" \
    "$AIROOT/usr/share/icons/hicolor/scalable/apps/kova.svg"
cp "$REPO_DIR/branding/packages-installed.txt" \
   "$AIROOT/usr/share/kova/packages-installed.txt"
rm -rf "$AIROOT/usr/share/plymouth/themes/kova"
cp -a "$REPO_DIR/branding/boot/plymouth/kova" \
    "$AIROOT/usr/share/plymouth/themes/kova"
install -Dm644 "$REPO_DIR/branding/boot/plymouth/plymouthd.conf" \
    "$AIROOT/etc/plymouth/plymouthd.conf"
printf '%s\n' "$VERSION" > "$AIROOT/usr/share/kova/version"
if [ -d "$REPO_DIR/licenses" ]; then
    cp -a "$REPO_DIR/licenses" "$AIROOT/usr/share/kova/licenses"
fi
if [ -f "$REPO_DIR/THIRD_PARTY_NOTICES.md" ]; then
    cp "$REPO_DIR/THIRD_PARTY_NOTICES.md" "$AIROOT/usr/share/kova/"
fi

cp "$REPO_DIR/compositor/hyprland.lua" "$AIROOT/etc/skel/.config/hypr/hyprland.lua"
cp "$REPO_DIR/compositor/niri.kdl" "$AIROOT/etc/skel/.config/niri/config.kdl"
cp "$REPO_DIR/compositor/kitty.conf" "$AIROOT/etc/skel/.config/kitty/kitty.conf"

install -Dm644 "$REPO_DIR/branding/bluetooth-main.conf" "$AIROOT/etc/bluetooth/main.conf"
install -Dm644 "$REPO_DIR/branding/kova-radio-init.service" \
    "$AIROOT/etc/systemd/system/kova-radio-init.service"
mkdir -p "$AIROOT/etc/systemd/system/multi-user.target.wants"
ln -sf ../kova-radio-init.service \
    "$AIROOT/etc/systemd/system/multi-user.target.wants/kova-radio-init.service"

install -Dm644 "$REPO_DIR/branding/update.conf" "$AIROOT/etc/kova/update.conf"
cp "$REPO_DIR/branding/os-release" "$AIROOT/etc/os-release"
cp "$REPO_DIR/branding/issue" "$AIROOT/etc/issue"
cp "$REPO_DIR/branding/motd" "$AIROOT/etc/motd"
sed -i "s/^VERSION_ID=.*/VERSION_ID=\"$VERSION\"/" "$AIROOT/etc/os-release"

install -Dm755 "$REPO_DIR/scripts/kova-session.sh" "$AIROOT/usr/local/bin/kova-session"
install -Dm755 "$REPO_DIR/scripts/kova-wallpaper" "$AIROOT/usr/local/bin/kova-wallpaper"
install -Dm755 "$REPO_DIR/scripts/kova-apply" "$AIROOT/usr/local/bin/kova-apply"
install -Dm755 "$REPO_DIR/scripts/kova-wall" "$AIROOT/usr/local/bin/kova-wall"
install -Dm755 "$REPO_DIR/scripts/kova-theme" "$AIROOT/usr/local/bin/kova-theme"
install -Dm755 "$REPO_DIR/scripts/kova-pack" "$AIROOT/usr/local/bin/kova-pack"
install -Dm755 "$REPO_DIR/scripts/kova-pkg" "$AIROOT/usr/local/bin/kova-pkg"
install -Dm755 "$REPO_DIR/scripts/kova-welcome-check" "$AIROOT/usr/local/bin/kova-welcome-check"
install -Dm755 "$REPO_DIR/scripts/kova-hello" "$AIROOT/usr/local/bin/kova-hello"
install -Dm755 "$REPO_DIR/scripts/kova-doctor" "$AIROOT/usr/local/bin/kova-doctor"
install -Dm755 "$REPO_DIR/bin/kova-shell-restart" "$AIROOT/usr/local/bin/kova-shell-restart"
install -Dm644 "$REPO_DIR/bundles/starter.json" "$AIROOT/usr/share/kova/bundles/starter.json"
install -Dm755 "$REPO_DIR/scripts/start-hyprland" "$AIROOT/usr/local/bin/start-hyprland"
install -Dm755 "$REPO_DIR/scripts/kova-postinstall.sh" "$AIROOT/usr/local/bin/kova-postinstall"
install -Dm755 "$REPO_DIR/scripts/kova-install.sh" "$AIROOT/usr/local/bin/kova-install"
install -Dm755 "$REPO_DIR/scripts/kova-screenshot.sh" "$AIROOT/usr/local/bin/kova-screenshot"
install -Dm755 "$REPO_DIR/scripts/install-helium.sh" "$AIROOT/usr/local/bin/kova-install-helium"
install -Dm755 "$REPO_DIR/scripts/kova-system-sync.sh" "$AIROOT/usr/libexec/kova/kova-system-sync"
install -Dm644 "$REPO_DIR/iso/profile/airootfs/etc/xdg/mimeapps.list" "$AIROOT/etc/xdg/mimeapps.list"
install -Dm644 "$REPO_DIR/iso/profile/airootfs/etc/xdg/mimeapps.list" "$AIROOT/usr/share/kova/etc/mimeapps.list"
install -Dm644 "$REPO_DIR/iso/profile/airootfs/etc/skel/.zshrc" "$AIROOT/etc/skel/.zshrc"
install -Dm644 "$REPO_DIR/iso/profile/airootfs/etc/skel/.config/fastfetch/config.jsonc" \
    "$AIROOT/etc/skel/.config/fastfetch/config.jsonc"

# Install the pinned Helium browser into the live image so it is the default
# browser out of the box. Set KOVA_SKIP_HELIUM=1 for offline local builds.
if [ "${KOVA_SKIP_HELIUM:-0}" != "1" ]; then
    echo "[KOVA] Installing Helium into live image..."
    KOVA_KEEP_HELIUM_CACHE=1 \
    KOVA_HELIUM_CACHE="${KOVA_HELIUM_CACHE:-$CACHE_DIR/helium-cache}" \
        "$AIROOT/usr/local/bin/kova-install-helium" "$AIROOT"
else
    echo "[KOVA] Skipping Helium install (KOVA_SKIP_HELIUM=1)."
fi

echo "[KOVA] Building embedded platform update bundle..."
UPDATE_OUT="$CACHE_DIR/update-out"
rm -rf "$UPDATE_OUT"
KOVA_OUT_DIR="$UPDATE_OUT" KOVA_NO_ISO_LOOKUP=1 \
    KOVA_RELEASE_TAG="${KOVA_RELEASE_TAG:-v${VERSION}${TAG_SUFFIX}}" \
    "$REPO_DIR/scripts/build-update.sh"
UPDATE_BUNDLE="$UPDATE_OUT/kova-update-$VERSION.tar.gz"
[ -f "$UPDATE_BUNDLE" ] || {
    echo "[KOVA] error: update bundle was not produced" >&2
    exit 1
}
mkdir -p "$AIROOT/usr/share/kova/update"
cp "$UPDATE_BUNDLE" "$AIROOT/usr/share/kova/update/"
(
    cd "$AIROOT/usr/share/kova/update"
    sha256sum "kova-update-$VERSION.tar.gz" > "kova-update-$VERSION.tar.gz.sha256"
)

# mkarchiso copies profile/airootfs before pacstrap installs the split KOVA
# packages. Remove staged copies of files owned by those packages so pacman
# can install them without unowned-file conflicts; non-package live configs,
# the embedded update bundle, and the local package copies stay in airootfs.
# Exception: the gschema overrides file is needed by glib-compile-schemas in
# customize_airootfs.sh (which runs before pacstrap), but it gets pruned because
# it's shipped in kova-desktop. Re-stage it here so the live system can compile
# the schemas; the package install will overwrite it during pacstrap.
echo "[KOVA] Pruning staged files owned by KOVA packages..."
for local_pkg in "${LOCAL_PKGS[@]}"; do
    while IFS= read -r pkg_path; do
        pkg_path="${pkg_path#./}"
        case "$pkg_path" in
            ''|*/|.PKGINFO|.BUILDINFO|.MTREE|.INSTALL|.PKGINFO) continue ;;
        esac
        rm -f "$AIROOT/$pkg_path"
    done < <(tar --zstd -tf "$local_pkg")
done

# Re-stage gschema override for glib-compile-schemas (runs in customize script
# before pacstrap installs the kova-desktop package). The installed system
# will get it from the package.
mkdir -p "$AIROOT/usr/share/glib-2.0/schemas"
install -Dm644 "$REPO_DIR/branding/glib-2.0/schemas/99_kova.gschema.override" \
    "$AIROOT/usr/share/glib-2.0/schemas/99_kova.gschema.override"

echo "[KOVA] Building ISO with mkarchiso..."
sudo mkarchiso -v -w "$WORK_DIR" -o "$OUT_DIR" "$STAGE_DIR"

sudo rm -rf "$WORK_DIR" "$STAGE_DIR"
echo "[KOVA] Done! Bootable ISO ready at:"
ls -lh "$OUT_DIR"
