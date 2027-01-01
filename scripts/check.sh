#!/usr/bin/env bash
# Local KOVA QA gate. Runs fast static/smoke checks without building an ISO.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_DIR"

VERSION="$(tr -d '[:space:]' < VERSION)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

pass() { printf '\033[1;32m[OK]\033[0m %s\n' "$*"; }
fail() { printf '\033[1;31m[FAIL]\033[0m %s\n' "$*" >&2; exit 1; }
# Use process substitution with early-exit greps so `set -o pipefail` does not
# turn a SIGPIPE on the producer into a spurious check failure.
array_contains_exact() {
    local needle="$1"
    shift
    grep -Fxq -- "$needle" <(printf '%s\n' "$@")
}

echo "[KOVA] Building release Rust helpers..."
command -v cargo >/dev/null 2>&1 || fail "cargo is required for local checks"
cargo build --release --locked --manifest-path kova-config-validator/Cargo.toml
cargo build --release --locked --manifest-path kova-scan/Cargo.toml
pass "Rust helper builds"

echo "[KOVA] Checking shell syntax..."
while IFS= read -r -d '' script; do
    bash -n "$script"
done < <(find scripts iso/profile/airootfs -type f -name '*.sh' -print0)
for helper in scripts/kova-wallpaper scripts/kova-apply scripts/kova-wall \
        scripts/kova-theme scripts/kova-pack scripts/kova-pkg \
        scripts/kova-welcome-check scripts/kova-hello scripts/kova-doctor; do
    bash -n "$helper"
done
pass "bash syntax"

echo "[KOVA] Checking package manifests..."
mapfile -t LIVE_PKGS < <(grep -vE '^[[:space:]]*(#|$)' iso/profile/packages.x86_64)
mapfile -t INSTALLED_PKGS < <(grep -vE '^[[:space:]]*(#|$)' branding/packages-installed.txt)
[ "${#LIVE_PKGS[@]}" -gt 0 ] || fail "live package manifest is empty"
[ "${#INSTALLED_PKGS[@]}" -gt 0 ] || fail "installed package manifest is empty"
if [ "$(printf '%s\n' "${LIVE_PKGS[@]}" | sort | uniq -d)" ]; then
    fail "duplicate entries in iso/profile/packages.x86_64"
fi
if [ "$(printf '%s\n' "${INSTALLED_PKGS[@]}" | sort | uniq -d)" ]; then
    fail "duplicate entries in branding/packages-installed.txt"
fi
INSTALLED_ONLY="$(comm -23 \
    <(printf '%s\n' "${INSTALLED_PKGS[@]}" | sort -u) \
    <(printf '%s\n' "${LIVE_PKGS[@]}" | sort -u))"
if [ -n "$INSTALLED_ONLY" ]; then
    fail "installed packages missing from live manifest: $INSTALLED_ONLY"
fi
EXPECTED_LIVE_ONLY="$(printf '%s\n' \
    arch-install-scripts libva-mesa-driver mkinitcpio-archiso rsync syslinux | sort)"
LIVE_ONLY="$(comm -23 \
    <(printf '%s\n' "${LIVE_PKGS[@]}" | sort -u) \
    <(printf '%s\n' "${INSTALLED_PKGS[@]}" | sort -u))"
if [ "$LIVE_ONLY" != "$EXPECTED_LIVE_ONLY" ]; then
    fail "unexpected live-only packages (installer removes a fixed set): $LIVE_ONLY"
fi
for pkg in linux hyprland niri quickshell kitty sddm grub mkinitcpio \
    rsync plymouth memtest86+ openssh; do
    array_contains_exact "$pkg" "${LIVE_PKGS[@]}" \
        || fail "required live package missing: $pkg"
done
for pkg in plymouth memtest86+ kova-system openssh imagemagick \
    dconf qt6ct gtk4 adwaita-icon-theme papirus-icon-theme \
    gnome-themes-extra gsettings-desktop-schemas termwall matugen fastfetch; do
    array_contains_exact "$pkg" "${INSTALLED_PKGS[@]}" \
        || fail "required installed package missing: $pkg"
    array_contains_exact "$pkg" "${LIVE_PKGS[@]}" \
        || fail "required live package missing: $pkg"
done
for manifest in iso/profile/packages.x86_64 branding/packages-installed.txt; do
    if grep -Fxq firefox <(grep -vE '^[[:space:]]*(#|$)' "$manifest"); then
        fail "firefox must not ship in the slim image: $manifest"
    fi
done
for pkg in \
    linux-firmware-intel linux-firmware-atheros linux-firmware-realtek \
    linux-firmware-broadcom linux-firmware-mediatek linux-firmware-amdgpu \
    linux-firmware-radeon linux-firmware-amd sof-firmware \
    intel-ucode amd-ucode networkmanager iwd wpa_supplicant bluez bluez-utils \
    vulkan-intel vulkan-radeon intel-media-driver \
    ffmpeg vlc vlc-plugins-all; do
    array_contains_exact "$pkg" "${LIVE_PKGS[@]}" \
        || fail "hardware support package missing from live manifest: $pkg"
    array_contains_exact "$pkg" "${INSTALLED_PKGS[@]}" \
        || fail "hardware support package missing from installed manifest: $pkg"
done
if grep -q 'firefox.desktop' iso/profile/airootfs/etc/xdg/mimeapps.list; then
    fail "mimeapps.list must not reference removed firefox.desktop"
fi
array_contains_exact kova-system "${LIVE_PKGS[@]}" \
    || fail "required live package missing: kova-system"
grep -Fq 'INSTALL_MODE="${KOVA_INSTALL_MODE:-local}"' scripts/kova-install.sh \
    || fail "installer default mode must be the offline local clone"
grep -Fq 'for pkg in arch-install-scripts mkinitcpio-archiso syslinux rsync; do' \
    scripts/kova-install.sh \
    || fail "installer live-only package removal list drifted from manifests"
grep -Fq 'find /mnt/var/cache/pacman/pkg -mindepth 1 -maxdepth 1' \
    scripts/kova-install.sh \
    || fail "installer must clear the target package cache"
if grep -q 'paccache -r' scripts/kova-install.sh; then
    fail "installer must not retain paccache copies in the target"
fi
if ! (
    source scripts/kova-install.sh
    fixture="$TMP/locale.gen"
    printf '%s\n' \
        '# Configuration file for locale-gen' \
        '#en_US.UTF-8 UTF-8  ' \
        '#en_US ISO-8859-1  ' \
        '#fr_FR.UTF-8 UTF-8\t' > "$fixture"
    got="$(enable_target_locale "$fixture" "EN_US.UTF-8")"
    [ "$got" = "en_US.UTF-8 UTF-8" ]
    grep -Fxq 'en_US.UTF-8 UTF-8' "$fixture"
    if grep -q '^#en_US.UTF-8' "$fixture"; then
        exit 1
    fi
    grep -Fxq '#en_US ISO-8859-1  ' "$fixture"
    [ "$(enable_target_locale "$fixture" " fr_FR.utf-8 ")" = "fr_FR.UTF-8 UTF-8" ]
    if enable_target_locale "$fixture" "xx_XX.UTF-8" >/dev/null; then
        exit 1
    fi
); then
    fail "installer locale matching must tolerate whitespace, case, and trailing spaces in locale.gen"
fi
grep -Fq 'GROUPS="wheel"' scripts/kova-install.sh \
    || fail "installer must add the new user to the wheel group"
grep -Fq 'id -nG "$USERNAME" | tr' scripts/kova-install.sh \
    || fail "installer must verify the new user's wheel membership"
grep -Fq 'printf '"'"'%%wheel ALL=(ALL:ALL) ALL\n'"'"' > /mnt/etc/sudoers.d/10-wheel' \
    scripts/kova-install.sh \
    || fail "installer must write the wheel sudoers drop-in"
grep -Fq 'chmod 0440 /mnt/etc/sudoers.d/10-wheel' scripts/kova-install.sh \
    || fail "installer must set sudoers drop-in mode 0440"
grep -Fq 'passwd -l root' scripts/kova-install.sh \
    || fail "installer must keep the root account locked"
grep -Fq 'mkinitcpio_hook="/mnt/usr/share/libalpm/hooks/90-mkinitcpio-install.hook"' \
    scripts/kova-install.sh \
    || fail "installer must isolate the mkinitcpio post-remove hook during live-only package removal"
grep -Fq 'mv -f "$mkinitcpio_hook" "$mkinitcpio_hook_backup"' scripts/kova-install.sh \
    || fail "installer must disable the mkinitcpio hook only for the removal transaction"
grep -Fq 'mv -f "$mkinitcpio_hook_backup" "$mkinitcpio_hook" || remove_rc=1' \
    scripts/kova-install.sh \
    || fail "installer must restore the mkinitcpio hook after package removal"
grep -Fq 'arch-chroot /mnt pacman -Rns --noconfirm "${remove_pkgs[@]}"' \
    scripts/kova-install.sh \
    || fail "installer must still fail on genuine live-only package removal errors"
if command -v pacman >/dev/null 2>&1 \
    && compgen -G '/var/lib/pacman/sync/*.db' >/dev/null; then
    mkdir -p "$TMP/pacdb/local"
    cp -a /var/lib/pacman/sync "$TMP/pacdb/sync"
    # kova-system and termwall are built from this checkout into a local file:// repo by
    # scripts/build-iso.sh / build-repo.sh, not published in the official Arch repos.
    mapfile -t OFFICIAL_LIVE_PKGS < <(
        printf '%s\n' "${LIVE_PKGS[@]}" | grep -Fxv -e kova-system -e termwall
    )
    pacman -Sp --dbpath "$TMP/pacdb" --print-format '%n' \
        "${OFFICIAL_LIVE_PKGS[@]}" >/dev/null \
        || fail "live package manifest contains packages unavailable in sync repos"
fi
pass "package manifests"

echo "[KOVA] Checking brand assets and token parity..."
for asset in \
    branding/logo/kova-mark.svg \
    branding/logo/kova-wordmark.svg \
    branding/icons/kova.svg \
    branding/wallpapers/default-dark/kova-dark.svg \
    branding/wallpapers/default-dark/kova-dark.png \
    branding/boot/syslinux/splash.svg \
    branding/boot/syslinux/splash.png \
    branding/boot/grub/kova/theme.txt \
    branding/boot/grub/kova/background.png \
    branding/boot/plymouth/plymouthd.conf \
    branding/boot/plymouth/kova/kova.plymouth \
    branding/boot/plymouth/kova/kova.script \
    branding/boot/plymouth/kova/mark.png \
    branding/boot/plymouth/kova/wordmark.png \
    branding/boot/plymouth/kova/descriptor.png \
    branding/boot/plymouth/kova/track.png \
    branding/boot/plymouth/kova/progress.png \
    branding/tokens/colors.json \
    branding/README.md; do
    [ -s "$asset" ] || fail "missing brand asset: $asset"
done
cmp -s branding/boot/syslinux/splash.png iso/profile/syslinux/splash.png \
    || fail "iso/profile/syslinux/splash.png is out of sync with branding/boot/syslinux/splash.png"
if command -v xmllint >/dev/null 2>&1; then
    while IFS= read -r -d '' svg; do
        xmllint --noout "$svg" || fail "invalid SVG/XML: $svg"
    done < <(find branding -type f -name '*.svg' -print0)
fi
python3 - <<'PY'
import json, re, struct, sys
from pathlib import Path

root = Path(".")
# Verify rendered PNG dimensions without external image dependencies.
for rel, expected_dims in (
    ("branding/wallpapers/default-dark/kova-dark.png", (2560, 1440)),
    ("branding/boot/syslinux/splash.png", (640, 480)),
    ("iso/profile/syslinux/splash.png", (640, 480)),
    ("branding/boot/grub/kova/background.png", (1920, 1080)),
    ("branding/boot/plymouth/kova/mark.png", (96, 96)),
    ("branding/boot/plymouth/kova/wordmark.png", (424, 128)),
    ("branding/boot/plymouth/kova/descriptor.png", (260, 16)),
    ("branding/boot/plymouth/kova/track.png", (260, 3)),
    ("branding/boot/plymouth/kova/progress.png", (260, 3)),
):
    png = (root / rel).read_bytes()
    if png[:8] != b"\x89PNG\r\n\x1a\n":
        raise SystemExit(f"{rel} has invalid PNG signature")
    width, height = struct.unpack(">II", png[16:24])
    if (width, height) != expected_dims:
        raise SystemExit(f"{rel} must be {expected_dims[0]}x{expected_dims[1]}, got {width}x{height}")

tokens_text = (root / "shell/theme/Tokens.qml").read_text()
data = json.loads((root / "branding/tokens/colors.json").read_text())

qml_colors = dict(re.findall(r'readonly property color (\w+):\s*"(#[0-9A-Fa-f]+)"', tokens_text))
qml_ints = {k: int(v) for k, v in re.findall(r'readonly property int (\w+):\s*(\d+)', tokens_text)}
qml_strings = dict(re.findall(r'readonly property string (\w+):\s*"([^"]*)"', tokens_text))
qml_vars = {}
for name, body in re.findall(r'readonly property var (\w+):\s*\[([^\]]*)\]', tokens_text):
    nums = [float(n) if "." in n else int(n) for n in re.findall(r'[0-9]+(?:\.[0-9]+)?', body)]
    qml_vars[name] = nums

expected_colors = data["colors"]
if qml_colors != expected_colors:
    missing = sorted(set(expected_colors) - set(qml_colors))
    extra = sorted(set(qml_colors) - set(expected_colors))
    changed = sorted(k for k in set(qml_colors) & set(expected_colors) if qml_colors[k] != expected_colors[k])
    raise SystemExit(f"token drift: missing={missing} extra={extra} changed={changed}")

scalar_groups = ("typography", "spacing", "geometry", "motion")
qml_scalars = dict(qml_ints)
qml_scalars.update(qml_strings)
json_scalars = {}
for group in scalar_groups:
    for key, value in data[group].items():
        if isinstance(value, list):
            continue
        json_scalars[key] = value
if qml_scalars != json_scalars:
    raise SystemExit("token drift between Tokens.qml and colors.json scalar groups")

for key, value in data["motion"].items():
    if isinstance(value, list) and qml_vars.get(key) != value:
        raise SystemExit(f"token drift: motion {key}")

qml_gradients = {}
for name, body in re.findall(r'readonly property Gradient (\w+): Gradient \{(.*?)\n    \}', tokens_text, re.S):
    qml_gradients[name] = [
        {"position": float(pos), "color": col}
        for pos, col in re.findall(r'position:\s*([0-9.]+);\s*color:\s*"(#[0-9A-Fa-f]+)"', body)
    ]
if qml_gradients != data["gradients"]:
    raise SystemExit("token drift: gradients")
PY
pass "brand assets and token parity"

echo "[KOVA] Checking desktop branding integration..."
grep -Fq 'BrandBackdrop 1.0 BrandBackdrop.qml' shell/components/qmldir \
    || fail "BrandBackdrop component is not registered"
grep -Fq '/usr/share/kova/branding/wallpapers/default-dark/kova-dark.png' \
    shell/components/BrandBackdrop.qml \
    || fail "desktop backdrop must use the staged KOVA wallpaper"
for module in shell/modules/Background.qml shell/modules/LockScreen.qml shell/preview.qml; do
    grep -Fq 'BrandBackdrop' "$module" \
        || fail "$module must use the shared KOVA backdrop"
done
grep -Fq 'Icon=kova' iso/profile/airootfs/usr/share/applications/kova-install.desktop \
    || fail "installer launcher must use the KOVA icon"
for script in scripts/build-iso.sh scripts/build-update.sh scripts/kova-postinstall.sh; do
    grep -Fq 'usr/share/icons/hicolor/scalable/apps/kova.svg' "$script" \
        || fail "$script must stage the KOVA launcher icon"
done
pass "desktop branding integration"

echo "[KOVA] Checking boot configuration..."
grep -Fq "bootmodes=('bios.syslinux'" iso/profile/profiledef.sh \
    || fail "active bios.syslinux bootmode missing"
grep -Fq "'uefi.systemd-boot')" iso/profile/profiledef.sh \
    || fail "active uefi.systemd-boot bootmode missing"
grep -Fq 'MENU TITLE KOVA // ENGINEERED LINUX ENVIRONMENT' iso/profile/syslinux/archiso_head.cfg \
    || fail "Syslinux menu title missing brand identity"
grep -Fq 'MENU COLOR sel' iso/profile/syslinux/archiso_head.cfg \
    || fail "Syslinux menu selection colors missing"
grep -Fq 'TIMEOUT 50' iso/profile/syslinux/archiso_sys.cfg \
    || fail "Syslinux timeout must stay aligned at 5 seconds"
for needle in \
    'LABEL arch' \
    'LABEL archspeech' \
    'accessibility=on' \
    'LABEL existing' \
    'chain.c32' \
    'LABEL memtest' \
    'memtest86+' \
    'LABEL hdt' \
    'hdt.c32' \
    'LABEL reboot' \
    'reboot.c32' \
    'LABEL poweroff' \
    'poweroff.c32'; do
    grep -RqF "$needle" iso/profile/syslinux/archiso_sys-linux.cfg iso/profile/syslinux/archiso_tail.cfg \
        || fail "Syslinux boot entry/option missing: $needle"
done
grep -Fq 'timeout 5' iso/profile/efiboot/loader/loader.conf \
    || fail "systemd-boot timeout must stay at 5 seconds"
grep -Fq 'beep off' iso/profile/efiboot/loader/loader.conf \
    || fail "systemd-boot beep must be disabled"
grep -Fq 'default 01-archiso-linux.conf' iso/profile/efiboot/loader/loader.conf \
    || fail "systemd-boot default entry missing"
grep -Fq 'Boot KOVA Live Environment' iso/profile/efiboot/loader/entries/01-archiso-linux.conf \
    || fail "systemd-boot live entry label missing"
for needle in 'archisobasedir=%INSTALL_DIR%' 'archisosearchuuid=%ARCHISO_UUID%' '%KERNEL_PARAMS%'; do
    grep -Fq "$needle" iso/profile/efiboot/loader/entries/01-archiso-linux.conf \
        || fail "systemd-boot kernel options missing: $needle"
done
grep -Fq 'GRUB_THEME_PATH="/usr/share/kova/branding/boot/grub/kova/theme.txt"' scripts/kova-postinstall.sh \
    || fail "installed-system GRUB theme is not wired in postinstall"
grep -Fq 'GRUB_THEME=' scripts/kova-postinstall.sh \
    || fail "installed-system GRUB_THEME configuration missing"
for needle in \
    'desktop-image: "background.png"' \
    'title-text: "KOVA // ENGINEERED LINUX ENVIRONMENT"' \
    '+ boot_menu' \
    '+ progress_bar'; do
    grep -Fq "$needle" branding/boot/grub/kova/theme.txt \
        || fail "GRUB theme definition missing: $needle"
done
grep -Fq 'quiet splash' iso/profile/syslinux/archiso_sys-linux.cfg \
    || fail "Syslinux live entry must pass quiet splash"
grep -Fq 'quiet splash' iso/profile/efiboot/loader/entries/01-archiso-linux.conf \
    || fail "systemd-boot live entry must pass quiet splash"
if grep -qE '(^|[[:space:]])(quiet|splash)([[:space:]]|$)' \
    <(awk '/^LABEL archspeech/{found=1} found && /^APPEND/{print; exit}' \
        iso/profile/syslinux/archiso_sys-linux.cfg); then
    fail "Syslinux accessibility entry must not enable the graphical splash"
fi
grep -Fq 'HOOKS=(base udev plymouth microcode' iso/profile/airootfs/etc/mkinitcpio.conf.d/archiso.conf \
    || fail "live initramfs is missing the Plymouth hook"
if grep -Eq 'archiso_pxe_(common|nbd|http|nfs)' \
    iso/profile/airootfs/etc/mkinitcpio.conf.d/archiso.conf; then
    fail "live initramfs must not embed unused PXE hooks"
fi
grep -Fq "airootfs_image_tool_options=('-zlzma,level=9,dictsize=8388608' '-C1048576'" \
    iso/profile/profiledef.sh \
    || fail "live EROFS must keep large physical clusters for compression"
grep -Fq 'Pruning live root docs, headers, static libs, and non-English locales' \
    iso/profile/airootfs/root/customize_airootfs.sh \
    || fail "live root pruning step missing"
for needle in /usr/share/man /usr/share/doc /usr/include __pycache__ \
    /usr/share/locale /usr/share/qt6/translations; do
    grep -Fq "$needle" iso/profile/airootfs/root/customize_airootfs.sh \
        || fail "live root pruning list missing: $needle"
done
grep -Fq 'rm -f "$TARGET/opt/helium-browser-bin/chromedriver"' scripts/install-helium.sh \
    || fail "Helium installer must drop the unused chromedriver"
grep -Fq "! -name 'en-US*' ! -name 'en-GB*'" scripts/install-helium.sh \
    || fail "Helium installer must trim non-English locale payloads"
grep -Fq "! -name 'hyph-en-*' ! -name 'manifest.json'" scripts/install-helium.sh \
    || fail "Helium installer must trim non-English hyphenation data"
for unit in plymouth-quit.service plymouth-quit-wait.service; do
    [ -L "iso/profile/airootfs/etc/systemd/system/$unit" ] \
        && [ "$(readlink "iso/profile/airootfs/etc/systemd/system/$unit")" = "/dev/null" ] \
        || fail "live splash handoff requires masking $unit"
done
for unit in NetworkManager.service bluetooth.service; do
    [ -L "iso/profile/airootfs/etc/systemd/system/multi-user.target.wants/$unit" ] \
        && [ "$(readlink "iso/profile/airootfs/etc/systemd/system/multi-user.target.wants/$unit")" = "/usr/lib/systemd/system/$unit" ] \
        || fail "ISO must enable $unit for bare-metal Wi-Fi/Bluetooth"
done
for needle in \
    'Theme=kova' \
    'ModuleName=script' \
    'ImageDir=/usr/share/plymouth/themes/kova' \
    'Plymouth.SetBootProgressFunction' \
    'Plymouth.SetRefreshFunction'; do
    grep -RqF "$needle" branding/boot/plymouth || fail "Plymouth theme definition missing: $needle"
done
grep -Fq 'Window.SetBackgroundTopColor(0.0353, 0.0353, 0.0431);' \
    branding/boot/plymouth/kova/kova.script \
    || fail "Plymouth background top must match bgBase #09090B"
grep -Fq 'Window.SetBackgroundBottomColor(0.0235, 0.0235, 0.0275);' \
    branding/boot/plymouth/kova/kova.script \
    || fail "Plymouth background bottom must match bgBack #060607"
if grep -Eq '^[[:space:]]*local[[:space:]]+[A-Za-z_]' \
    branding/boot/plymouth/kova/kova.script; then
    fail "Plymouth script uses unsupported C-style local declarations"
fi
grep -Fq 'mkinitcpio", "-P"' core/kova.cpp \
    || fail "updater must refresh the initramfs for Plymouth theme changes"
grep -Fq '/etc/mkinitcpio.conf.d/archiso.conf' core/kova.cpp \
    || fail "updater must skip the initramfs rebuild on the live root"
grep -Fq 'arch-chroot /mnt mkinitcpio -P' scripts/kova-install.sh \
    || fail "installer must build the target initramfs after postinstall"
grep -Fq 'branding/boot/plymouth/kova' scripts/build-iso.sh \
    || fail "build-iso must stage the Plymouth theme"
grep -Fq 'etc/plymouth/plymouthd.conf' scripts/build-iso.sh \
    || fail "build-iso must stage plymouthd.conf"
grep -Fq 'branding/boot/plymouth/kova' scripts/build-update.sh \
    || fail "build-update must stage the Plymouth theme"
grep -Fq 'copy_template "plymouth/plymouthd.conf"' scripts/kova-stage-config.sh \
    || fail "stage-config must ship the Plymouth template"
grep -Fq 'Configuring Plymouth startup splash' scripts/kova-postinstall.sh \
    || fail "postinstall must configure Plymouth"
grep -Fq '/etc/mkinitcpio.conf' scripts/kova-postinstall.sh \
    || fail "postinstall must add the Plymouth initramfs hook"
grep -Fq 'append_grub_cmdline_param quiet' scripts/kova-postinstall.sh \
    || fail "postinstall must add quiet to installed kernel cmdline"
grep -Fq 'append_grub_cmdline_param splash' scripts/kova-postinstall.sh \
    || fail "postinstall must add splash to installed kernel cmdline"
if grep -q 'plymouth' shell/shell.qml; then
    fail "splash handoff must happen in kova-session before the compositor starts"
fi
grep -Fq 'trap release_plymouth EXIT' scripts/kova-session.sh \
    || fail "kova-session must release the splash on early failure"
grep -Fq 'release_plymouth' scripts/kova-session.sh \
    || fail "kova-session must release the splash before starting the compositor"
# The release call must run immediately before exec, not only in the EXIT trap.
awk '/^release_plymouth$/ {seen=1; next} seen && /^trap - EXIT$/ {trapped=1; next} trapped && /^[[:space:]]*exec / {found=1} END {exit !found}' \
    scripts/kova-session.sh \
    || fail "kova-session must release Plymouth before exec'ing the compositor"
# No early VM/software branch may exec the compositor before the release block.
awk '/^release_plymouth$/ {exit} /exec[[:space:]]+\/usr\/local\/bin\/start-hyprland/ {bad=1} END {exit bad}' \
    scripts/kova-session.sh \
    || fail "kova-session must not exec the compositor before releasing Plymouth"
user_config_def="$(grep -n '^user_config()' scripts/kova-session.sh | head -n 1 | cut -d: -f1)"
user_config_use="$(grep -n 'user_config ' scripts/kova-session.sh | head -n 1 | cut -d: -f1)"
[ -n "$user_config_def" ] && [ -n "$user_config_use" ] \
    && [ "$user_config_def" -lt "$user_config_use" ] \
    || fail "kova-session must define user_config before using it"
grep -Fq 'pgrep -x plymouthd' scripts/kova-session.sh \
    || fail "kova-session must only touch Plymouth when it is running"
grep -Fq 'plymouth --wait' scripts/kova-session.sh \
    || fail "kova-session must wait for plymouthd to release DRM master"
grep -Fq 'plymouth quit' iso/profile/airootfs/etc/skel/.zprofile \
    || fail "tty1 fallback must release the splash"
for unit in plymouth-quit.service plymouth-quit-wait.service; do
    grep -Fq -- "--exclude=/etc/systemd/system/$unit" scripts/kova-install.sh \
        || fail "offline installer must not clone live Plymouth mask: $unit"
    grep -Fq "/mnt/etc/systemd/system/$unit" scripts/kova-install.sh \
        || fail "offline installer must remove live Plymouth mask: $unit"
done
pass "boot configuration"

echo "[KOVA] Checking Hyprland Lua configuration and launcher..."
[ -f compositor/hyprland.lua ] || fail "missing compositor/hyprland.lua"
if [ -e compositor/hyprland.conf ]; then
    fail "legacy compositor/hyprland.conf must be removed"
fi
if command -v luac >/dev/null 2>&1; then
    luac -p compositor/hyprland.lua \
        || fail "compositor/hyprland.lua failed Lua syntax validation"
else
    echo "  (skipped luac -p: luac not installed)"
fi
if command -v Hyprland >/dev/null 2>&1; then
    if ! Hyprland --verify-config -c compositor/hyprland.lua \
        >"$TMP/hyprland-verify.log" 2>&1 \
        || ! grep -Fq 'config ok' "$TMP/hyprland-verify.log"; then
        cat "$TMP/hyprland-verify.log" >&2
        fail "compositor/hyprland.lua failed Hyprland config verification"
    fi
else
    echo "  (skipped Hyprland --verify-config: Hyprland not installed)"
fi
for needle in \
    'hl.monitor({' \
    'hl.on("hyprland.start"' \
    'hl.config({' \
    'hl.curve("kovaEase"' \
    'points = { {0.2, 0.0}, {0.0, 1.0} }' \
    'hl.animation({ leaf = "windows"' \
    'hl.bind(' \
    'hl.dsp.window.fullscreen({ mode = "fullscreen" })' \
    '#A3E635' \
    '#27272A' \
    'rounding = 12' \
    'size = 8' \
    'passes = 3' \
    'disable_hyprland_logo = true' \
    'force_default_wallpaper = 0' \
    'disable_xdg_env_checks = true' \
    'qs -p /usr/share/kova/shell' \
    'kitty -c /usr/share/kova/compositor/kitty.conf' \
    'cliphist' \
    'fuzzel' \
    'kova-screenshot' \
    'XF86AudioRaiseVolume' \
    'XF86MonBrightnessUp' \
    'for i = 1, 5 do'; do
    grep -Fq "$needle" compositor/hyprland.lua \
        || fail "compositor/hyprland.lua missing required config: $needle"
done
if grep -Fq 'mode = "toggle"' compositor/hyprland.lua; then
    fail "hyprland.lua must not use invalid fullscreen mode toggle"
fi
grep -Fq 'hyprland.lua' scripts/kova-session.sh \
    || fail "kova-session must resolve hyprland.lua"
# Check that start-hyprland wrapper is used (allow systemd-cat wrapping)
grep -Fq '/usr/bin/start-hyprland' scripts/kova-session.sh \
    || fail "kova-session must launch Hyprland through /usr/bin/start-hyprland"
grep -Fq '/usr/local/bin/start-hyprland' scripts/kova-session.sh \
    || fail "kova-session VM path must use the KOVA start-hyprland wrapper"
grep -Fq 'CONFIG_FILE="/usr/share/kova/compositor/hyprland.lua"' scripts/start-hyprland \
    || fail "start-hyprland must default to hyprland.lua"
grep -Fq 'exec /usr/bin/start-hyprland -- -c "$CONFIG_FILE"' scripts/start-hyprland \
    || fail "start-hyprland must delegate to /usr/bin/start-hyprland"
if grep -Eq 'Hyprland[[:space:]]+-c' scripts/kova-session.sh scripts/start-hyprland; then
    fail "Hyprland must be launched through /usr/bin/start-hyprland, not Hyprland -c"
fi
if grep -Fq 'exec Hyprland' scripts/start-hyprland; then
    fail "start-hyprland must not exec Hyprland directly"
fi
grep -Fq 'compositor/hyprland.lua' scripts/build-iso.sh \
    || fail "build-iso must stage hyprland.lua"
grep -Fq 'cp -a "$REPO_DIR/compositor" "$ROOT/usr/share/kova/compositor"' scripts/build-update.sh \
    || fail "build-update must stage the compositor templates"
grep -Fq 'install -Dm755 "$REPO_DIR/scripts/start-hyprland" "$ROOT/usr/local/bin/start-hyprland"' \
    scripts/build-update.sh \
    || fail "build-update must stage the start-hyprland wrapper"
grep -Fq 'install -Dm755 "$REPO_DIR/scripts/kova-wallpaper" "$ROOT/usr/local/bin/kova-wallpaper"' \
    scripts/build-update.sh \
    || fail "build-update must stage the kova-wallpaper helper"
grep -Fq "'etc/skel/.config/hypr/hyprland.lua'" packaging/PKGBUILD \
    || fail "PKGBUILD must install hyprland.lua as a backup file"
grep -Fq 'usr/share/kova/compositor/hyprland.lua' scripts/kova-postinstall.sh \
    || fail "postinstall must require hyprland.lua"
grep -Fq 'usr/local/bin/start-hyprland' scripts/kova-postinstall.sh \
    || fail "postinstall must copy/require start-hyprland"
if command -v git >/dev/null 2>&1 \
    && git -C "$REPO_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    if git grep -nI 'hyprland\.conf' -- . ':!scripts/check.sh' >"$TMP/stale-hyprland.log" 2>/dev/null; then
        cat "$TMP/stale-hyprland.log" >&2
        fail "stale hyprland.conf references remain"
    fi
elif grep -RInI --exclude-dir=.git --exclude-dir=target --exclude-dir=dist \
        --exclude=check.sh 'hyprland\.conf' "$REPO_DIR" >"$TMP/stale-hyprland.log" 2>/dev/null; then
    cat "$TMP/stale-hyprland.log" >&2
    fail "stale hyprland.conf references remain"
fi
pass "Hyprland Lua configuration and launcher"

echo "[KOVA] Checking desktop defaults, lock screen, launcher, and helpers..."
for asset in \
    iso/profile/airootfs/etc/pam.d/quickshell \
    iso/profile/airootfs/etc/gtk-3.0/settings.ini \
    iso/profile/airootfs/etc/gtk-4.0/settings.ini \
    iso/profile/airootfs/etc/xdg/gtk-3.0/settings.ini \
    iso/profile/airootfs/etc/xdg/gtk-4.0/settings.ini \
    iso/profile/airootfs/etc/xdg/qt6ct/qt6ct.conf \
    iso/profile/airootfs/etc/xdg/qt6ct/colors/kova-dark.conf \
    iso/profile/airootfs/etc/dconf/profile/user \
    iso/profile/airootfs/etc/dconf/db/local.d/00-kova \
    iso/profile/airootfs/etc/skel/.config/gtk-3.0/settings.ini \
    iso/profile/airootfs/etc/skel/.config/gtk-4.0/settings.ini \
    scripts/kova-radio-init.sh scripts/kova-stage-config.sh; do
    [ -s "$asset" ] || fail "missing desktop/config asset: $asset"
done
[ -x scripts/kova-radio-init.sh ] || fail "kova-radio-init helper must be executable"
[ -x scripts/kova-stage-config.sh ] || fail "kova-stage-config must be executable"
grep -Fq 'gtk-theme-name=Adwaita-dark' iso/profile/airootfs/etc/gtk-3.0/settings.ini \
    || fail "GTK3 defaults must use Adwaita-dark"
grep -Fq 'gtk-icon-theme-name=Papirus-Dark' iso/profile/airootfs/etc/gtk-3.0/settings.ini \
    || fail "GTK3 defaults must use Papirus-Dark"
grep -Fq 'gtk-theme-name=Adwaita' iso/profile/airootfs/etc/gtk-4.0/settings.ini \
    || fail "GTK4 defaults must use Adwaita with prefer-dark"
grep -Fq 'gtk-application-prefer-dark-theme=1' iso/profile/airootfs/etc/gtk-4.0/settings.ini \
    || fail "GTK4 defaults must prefer dark"
grep -Fq 'color_scheme_path = /etc/xdg/qt6ct/colors/kova-dark.conf' \
    iso/profile/airootfs/etc/xdg/qt6ct/qt6ct.conf \
    || fail "Qt6CT default palette path missing"
grep -Fq 'gtk-theme=' iso/profile/airootfs/etc/dconf/db/local.d/00-kova \
    || fail "dconf KOVA default missing"
# gschema override is installed to system location by build-iso.sh (ISO) and
# kova-postinstall.sh/kova-system-sync.sh (installed systems), NOT by stage-config.
# The branding copy comes from PKGBUILD's `cp -a branding` command.
# Verify stage-config does NOT install to system location:
grep -Fq 'branding/glib-2.0/schemas/99_kova.gschema.override' scripts/kova-stage-config.sh \
    && fail "stage-config must NOT install glib schema to system location (conflict with ISO)"
# Verify PKGBUILD copies branding (which includes the gschema):
grep -Fq 'cp -a "$_source_dir/branding"' packaging/PKGBUILD \
    || fail "PKGBUILD must copy branding directory (includes gschema)"
grep -Fq 'ExecStart=/usr/libexec/kova/kova-radio-init' \
    branding/kova-radio-init.service \
    || fail "radio-init service must invoke the /usr/libexec helper"
grep -Fq 'config: "quickshell"' shell/modules/LockScreen.qml \
    || fail "lock screen must use the dedicated quickshell PAM service"
grep -Fq 'pamContext.respond(response)' shell/modules/LockScreen.qml \
    || fail "lock screen must respond to PAM prompts"
grep -Fq 'pamContext.abort()' shell/modules/LockScreen.qml \
    || fail "lock screen must abort PAM when unlocked externally"
grep -Fq 'onResponseRequiredChanged' shell/modules/LockScreen.qml \
    || fail "lock screen must handle PAM responseRequired"
grep -Fq 'exclusiveZone: 52' shell/modules/Bar.qml \
    || fail "bar must reserve its exclusive zone"
grep -Fq 'ListView {' shell/modules/Launcher.qml \
    || fail "launcher results must use a scrollable ListView"
grep -Fq 'positionViewAtIndex' shell/modules/Launcher.qml \
    || fail "launcher must scroll to the selected result"
grep -Fq 'onPageUpPressed' shell/modules/Launcher.qml \
    || fail "launcher must handle PageUp"
grep -Fq 'onPageDownPressed' shell/modules/Launcher.qml \
    || fail "launcher must handle PageDown"
grep -Fq 'function unlock(): void' shell/shell.qml \
    || fail "shell IPC must expose unlock()"
grep -Fq 'QT_QPA_PLATFORMTHEME=' scripts/kova-session.sh \
    || fail "session must set QT_QPA_PLATFORMTHEME"
grep -Fq 'GTK_THEME=' scripts/kova-session.sh \
    || fail "session must set GTK_THEME"
grep -Fq 'export KOVA_ECO_MODE=1' scripts/kova-session.sh \
    || fail "software/VM session must export KOVA_ECO_MODE"
grep -Fq 'export KOVA_SCAN_VM=1' scripts/start-hyprland \
    || fail "start-hyprland must export KOVA_SCAN_VM for VMs"
grep -Fq 'KOVA_TEMPLATE_VERSION: 2' compositor/hyprland.lua \
    || fail "hyprland.lua must carry a template version marker"
grep -Fq 'KOVA_TEMPLATE_VERSION: 2' compositor/niri.kdl \
    || fail "niri.kdl must carry a template version marker"
if grep -Fq '%Bkova%f' iso/profile/airootfs/etc/skel/.zshrc; then
    fail "zsh prompt must not duplicate the KOVA prefix"
fi
grep -Fq '/usr/libexec/kova/kova-config-validator' core/kova.cpp \
    || fail "kova doctor must prefer the canonical validator path"
grep -Fq '/usr/local/bin/kova-config-validator' core/kova.cpp \
    || fail "kova doctor must fall back to the legacy validator path"
if grep -Fq '/home/bola/kova/kova-config-validator' core/kova.cpp; then
    fail "kova CLI must not contain a hardcoded checkout path"
fi
grep -Fq 'optional (unauthenticated)' core/kova.cpp \
    || fail "report must describe an unset token as optional (unauthenticated)"
grep -Fq 'offerCompositorTemplateSync' core/kova.cpp \
    || fail "kova update must offer safe user compositor template sync"
grep -Fq '.kova-backup-' core/kova.cpp \
    || fail "user compositor template sync must create backups"
grep -Fq 'KOVA_TEMPLATE_VERSION:' core/kova.cpp \
    || fail "user compositor sync must read template version markers"
grep -Fq '"kova-cli", "kova-desktop"' core/kova.cpp \
    || fail "kova update must detect split KOVA packages"
if grep -Eq 'cp "\$BRAND_SRC/(os-release|issue|motd)"|install -m 644 "\$BRAND_SRC/(kova-repo\.conf|boot/plymouth/plymouthd\.conf|bluetooth-main\.conf|kova-radio-init\.service)"' \
    scripts/kova-postinstall.sh; then
    fail "postinstall must install template-managed /etc files through kova-system-sync, not raw overwrites"
fi
grep -Fq 'KOVA_SYNC_ROOT="$TARGET"' scripts/kova-postinstall.sh \
    || fail "postinstall must sync templates into non-root targets safely"
grep -Fq 'dconf update' scripts/kova-postinstall.sh \
    || fail "postinstall must compile target dconf defaults"
grep -Fq 'glib-compile-schemas' scripts/kova-postinstall.sh \
    || fail "postinstall must compile target GSettings schemas"
grep -Fq 'dconf update' iso/profile/airootfs/root/customize_airootfs.sh \
    || fail "live root customization must compile dconf defaults"
grep -Fq 'glib-compile-schemas' iso/profile/airootfs/root/customize_airootfs.sh \
    || fail "live root customization must compile GSettings schemas"
pass "desktop defaults, lock screen, launcher, and helpers"

echo "[KOVA] Checking gschema override in branding..."
[ -s branding/glib-2.0/schemas/99_kova.gschema.override ] \
    || fail "branding/glib-2.0/schemas/99_kova.gschema.override must exist for GSettings schema"
grep -Fq 'gtk-theme=' branding/glib-2.0/schemas/99_kova.gschema.override \
    || fail "gschema must set gtk-theme for Qt6CT compatibility"

echo "[KOVA] Checking OpenMP is installed but disabled by default..."
for manifest in iso/profile/packages.x86_64 branding/packages-installed.txt; do
    grep -Fxq openssh <(grep -vE '^[[:space:]]*(#|$)' "$manifest") \
        || fail "openssh missing from package manifest: $manifest"
done
if grep -Fq 'sshd' <(sed -n '/^say "Enabling system services\.\.\."/,/^done$/p' scripts/kova-postinstall.sh); then
    fail "sshd.service must not be enabled on installed targets"
fi
grep -Fq 'for svc in sshd.service sshd.socket; do' scripts/kova-postinstall.sh \
    || fail "postinstall must explicitly disable sshd on installed targets"
grep -Fq 'systemctl disable "$svc"' scripts/kova-postinstall.sh \
    || fail "postinstall must disable sshd service/socket units"
pass "OpenSSH defaults"

if command -v zsh >/dev/null 2>&1; then
    while IFS= read -r -d '' profile; do
        zsh -n "$profile"
    done < <(find iso/profile/airootfs/etc/skel -type f -name '.z*' -print0 2>/dev/null || true)
    pass "zsh syntax"
fi

if command -v shellcheck >/dev/null 2>&1; then
    shellcheck -S error scripts/*.sh
    pass "shellcheck"
fi

echo "[KOVA] Compiling native C++ components..."
if ! command -v g++ >/dev/null 2>&1; then
    fail "g++ is required for local checks"
fi
g++ -O2 -std=c++17 -Wall -Wextra -DKOVA_VERSION="\"$VERSION\"" \
    core/kova.cpp -o "$TMP/kova"
g++ -O2 -std=c++17 -Wall -Wextra -DKOVA_VERSION="\"$VERSION\"" \
    core/telemetry.cpp -o "$TMP/kova-telemetry"
grep -q "$VERSION" <("$TMP/kova" --version) || fail "kova --version mismatch"
pass "C++ compile and CLI version"

echo "[KOVA] Checking QML syntax..."
# Try qmllint first (preferred), fall back to qmlformat
# qmlformat exit codes: 0 = already formatted, 1 = would reformat, 2 = syntax error
QMLCHECK="$(command -v qmllint || true)"
if [ -z "$QMLCHECK" ]; then
    QMLCHECK="/usr/lib/qt6/bin/qmlformat"
fi
if [ -n "$QMLCHECK" ]; then
    QML_FAILED=0
    while IFS= read -r -d '' qml; do
        # Run syntax check: qmllint or qmlformat
        # For qmlformat, only treat exit code 2 (syntax error) as failure
        # Exit code 1 just means "would reformat" - not an error
        if "$QMLCHECK" --ignore-settings "$qml" >/dev/null 2>"$TMP/qml.err"; then
            : # success (exit 0)
        else
            rc=$?
            if [ "$rc" -eq 2 ]; then
                cat "$TMP/qml.err" >&2
                QML_FAILED=1
            fi
            # rc=1 means "would reformat" - not a syntax error, ignore
        fi
    done < <(find shell -type f -name '*.qml' -print0)
    if [ "$QML_FAILED" -eq 1 ]; then
        fail "QML syntax error(s) found in shell/*.qml"
    fi
    pass "QML syntax"
else
    echo "  (skipped: QML linting tool not available)"
fi

echo "[KOVA] Checking telemetry and Git truthfulness..."
for fake in \
    'property int cpuUsage: 24' \
    'property int cpuTemp: 48' \
    'property real memUsed: 3.1' \
    'property real memTotal: 8.0' \
    'property real diskUsed: 18.4' \
    'property real diskTotal: 128.0' \
    'property string netDown: "2.4MB/s"' \
    'property string netUp: "840KB/s"' \
    'property string uptime: "04D 12H 38M"' \
    'property string gitRepo: "kova"' \
    'property string gitBranch: "main"' \
    'property int gitModified: 2' \
    'property int gitAhead: 1' \
    'property bool gitDirty: true'; do
    if grep -Fq "$fake" shell/core/State.qml; then
        fail "fabricated default in State.qml: $fake"
    fi
done
grep -Fq 'property bool telemetryReady: false' shell/core/State.qml \
    || fail "telemetry must start in a neutral not-ready state"
grep -Fq 'property string netDown: "--"' shell/core/State.qml \
    || fail "telemetry placeholders must be neutral"
grep -Fq 'property string gitState: "waiting"' shell/core/State.qml \
    || fail "Git state must start neutral until telemetry arrives"
grep -Fq 'KovaState.telemetryReady = true' shell/shell.qml \
    || fail "shell telemetry must mark state ready only after a sample"
grep -Fq 'KovaState.telemetryReady = true' shell/preview.qml \
    || fail "preview telemetry must mark state ready only after a sample"
grep -Fq 'KovaState.gitState = s.gitState' shell/shell.qml \
    || fail "shell must consume telemetry Git state"
grep -Fq 'gitState' core/telemetry.cpp \
    || fail "telemetry must distinguish Git states"
grep -Fq 'no-repository' core/telemetry.cpp \
    || fail "telemetry must report missing repositories explicitly"
grep -Fq 'unavailable' core/telemetry.cpp \
    || fail "telemetry must report missing git explicitly"
grep -Fq 'WEXITSTATUS' core/telemetry.cpp \
    || fail "telemetry must check git command exit status"
if grep -Fq 'std::string repo = "none"' core/telemetry.cpp; then
    fail "telemetry must not fabricate a default repository name"
fi
for needle in 'NO REPO' 'NO GIT' 'No repository at ~' 'Git not installed'; do
    grep -Fq "$needle" shell/modules/GitWidget.qml \
        || fail "Git widget missing truthful state: $needle"
done
grep -Fq 'root.ready ? "OPERATIONAL" : "WAITING"' shell/modules/Telemetry.qml \
    || fail "telemetry widget must show waiting state before samples"
grep -Fq 'KovaState.cpuTemp >= 0' shell/modules/Telemetry.qml \
    || fail "telemetry widget must not render a missing temperature sensor as 0C"
for module in shell/modules/Bar.qml shell/modules/LockScreen.qml shell/modules/Settings.qml; do
    grep -Fq 'KovaState.telemetryReady' "$module" \
        || fail "$module must guard telemetry placeholders"
done
if grep -Fq 'Active terminal directory watcher' README.md; then
    fail "README must not claim an active-terminal Git watcher"
fi
grep -Fq 'repository at `$HOME`' README.md \
    || fail "README must document the actual Git watch location"
grep -Fq 'not installed by default' README.md \
    || fail "README must note that git is not installed by default"
pass "telemetry and Git truthfulness"

echo "[KOVA] Verifying update bundle..."
KOVA_ISO="$TMP/no.iso" KOVA_BUILD_DIR="$TMP/update-build" \
    ./scripts/build-update.sh >/dev/null
BUNDLE="$REPO_DIR/dist/kova-update-$VERSION.tar.gz"
[ -f "$BUNDLE" ] || fail "missing update bundle"
mkdir -p "$TMP/root"
tar -xzf "$BUNDLE" -C "$TMP/root"
bash scripts/smoke-test-update-bundle.sh "$BUNDLE" "$VERSION" \
    || fail "update bundle smoke test failed"
"$TMP/root/usr/local/bin/kova" --version | grep -q "$VERSION" \
    || fail "bundled CLI version mismatch"
test -x "$TMP/root/usr/libexec/kova/kova-telemetry" \
    || fail "bundled telemetry missing"
test -f "$TMP/root/usr/share/kova/shell/shell.qml" \
    || fail "bundled shell missing"
test -s "$TMP/root/usr/share/kova/licenses/MIT" \
    || fail "bundled KOVA MIT license missing"
test -x "$TMP/root/usr/local/bin/kova-session" \
    || fail "bundled kova-session missing"
test -x "$TMP/root/usr/local/bin/start-hyprland" \
    || fail "bundled start-hyprland missing"
test -x "$TMP/root/usr/local/bin/kova-wallpaper" \
    || fail "bundled kova-wallpaper missing"
test -f "$TMP/root/usr/share/kova/templates/etc/skel/.config/hypr/hyprland.lua" \
    || fail "bundled hyprland.lua template missing"
test -f "$TMP/root/usr/share/kova/compositor/hyprland.lua" \
    || fail "bundled hyprland.lua compositor config missing"
test -x "$TMP/root/usr/local/bin/kova-pkg" \
    || fail "bundled kova-pkg missing"
test -x "$TMP/root/usr/local/bin/kova-welcome-check" \
    || fail "bundled kova-welcome-check missing"
test -x "$TMP/root/usr/local/bin/kova-hello" \
    || fail "bundled kova-hello missing"
test -f "$TMP/root/usr/share/kova/bundles/starter.json" \
    || fail "bundled starter bundle manifest missing"
test -f "$TMP/root/usr/share/kova/branding/fastfetch/kova.txt" \
    || fail "bundled fastfetch logo missing"
test -f "$TMP/root/usr/share/kova/templates/etc/skel/.config/fastfetch/config.jsonc" \
    || fail "bundled fastfetch config template missing"
test -x "$TMP/root/usr/local/bin/kova-install" \
    || fail "bundled kova-install missing"
test -x "$TMP/root/usr/local/bin/kova-install-helium" \
    || fail "bundled kova-install-helium missing"
test -x "$TMP/root/usr/libexec/kova/kova-radio-init" \
    || fail "bundled radio-init helper missing"
test -x "$TMP/root/usr/libexec/kova/kova-config-validator" \
    || fail "bundled config validator missing"
test -x "$TMP/root/usr/local/bin/kova-scan" \
    || fail "bundled kova-scan missing"
test -f "$TMP/root/usr/share/kova/templates/etc/xdg/mimeapps.list" \
    || fail "bundled mimeapps.list template missing"
test -f "$TMP/root/usr/share/kova/templates/etc/skel/.zshrc" \
    || fail "bundled skel zshrc template missing"
test -f "$TMP/root/usr/share/kova/templates/etc/pam.d/quickshell" \
    || fail "bundled quickshell PAM template missing"
test -f "$TMP/root/usr/share/kova/templates/etc/plymouth/plymouthd.conf" \
    || fail "bundled plymouthd.conf template missing"
test -f "$TMP/root/usr/share/glib-2.0/schemas/99_kova.gschema.override" \
    || fail "bundled glib schema override missing"
if [ -e "$TMP/root/etc/skel/.zshrc" ] || [ -e "$TMP/root/etc/issue" ] \
    || [ -e "$TMP/root/etc/plymouth/plymouthd.conf" ] \
    || [ -e "$TMP/root/etc/skel/.config/fastfetch/config.jsonc" ]; then
    fail "update bundle must install system configs through safe templates, not raw /etc overwrites"
fi
test -f "$TMP/root/usr/share/plymouth/themes/kova/kova.plymouth" \
    || fail "bundled Plymouth theme descriptor missing"
test -f "$TMP/root/usr/share/plymouth/themes/kova/kova.script" \
    || fail "bundled Plymouth theme script missing"
echo "[KOVA] Exercising a staged bundle upgrade..."
UPGRADE_ROOT="$TMP/upgrade-root"
OLD_ISSUE="KOVA issue before upgrade"
OLD_MOTD_TEMPLATE="KOVA motd template before upgrade"
mkdir -p "$UPGRADE_ROOT/usr/share/kova/templates/etc" \
    "$UPGRADE_ROOT/etc/pacman.d" "$UPGRADE_ROOT/var/lib/kova"
printf '0.1.0\n' > "$UPGRADE_ROOT/usr/share/kova/version"
printf '%s\n' "$OLD_ISSUE" \
    > "$UPGRADE_ROOT/usr/share/kova/templates/etc/issue"
printf '%s\n' "$OLD_MOTD_TEMPLATE" \
    > "$UPGRADE_ROOT/usr/share/kova/templates/etc/motd"
printf '%s\n' "$OLD_ISSUE" > "$UPGRADE_ROOT/etc/issue"
printf 'CUSTOM ADMIN MOTD\n' > "$UPGRADE_ROOT/etc/motd"
printf 'Server = https://custom.example.invalid/$arch\n' \
    > "$UPGRADE_ROOT/etc/pacman.d/kova-repo.conf"
{
    sha256sum "$UPGRADE_ROOT/usr/share/kova/templates/etc/issue" \
        | awk '{print $1 "  issue"}'
    sha256sum "$UPGRADE_ROOT/usr/share/kova/templates/etc/motd" \
        | awk '{print $1 "  motd"}'
} > "$UPGRADE_ROOT/var/lib/kova/etc-templates.sha256"
mkdir -p "$TMP/upgrade-home"
KOVA_UPDATE_BACKEND=bundle \
KOVA_UPDATE_ROOT="$UPGRADE_ROOT" \
KOVA_UPDATE_URL="file://$REPO_DIR/dist/latest.json" \
KOVA_GIT_CHECKOUT="$TMP/no-checkout" \
HOME="$TMP/upgrade-home" \
    "$TMP/kova" update --kova-only --force > "$TMP/upgrade.out" 2>&1 \
    || fail "staged bundle upgrade failed: $(cat "$TMP/upgrade.out")"
grep -Fq "$VERSION" "$UPGRADE_ROOT/usr/share/kova/version" \
    || fail "bundle upgrade did not replace the installed version marker"
cmp -s "$UPGRADE_ROOT/usr/share/kova/templates/etc/issue" \
    "$UPGRADE_ROOT/etc/issue" \
    || fail "bundle upgrade did not migrate an unmodified template"
grep -Fq 'CUSTOM ADMIN MOTD' "$UPGRADE_ROOT/etc/motd" \
    || fail "bundle upgrade overwrote administrator-edited motd"
cmp -s "$UPGRADE_ROOT/usr/share/kova/templates/etc/motd" \
    "$UPGRADE_ROOT/etc/motd.kova-new" \
    || fail "bundle upgrade did not stage the updated motd as .kova-new"
grep -Fq 'custom.example.invalid' \
    "$UPGRADE_ROOT/etc/pacman.d/kova-repo.conf" \
    || fail "bundle upgrade overwrote the custom package mirror"
pass "staged update migration preserves administrator configuration"
for asset in \
    usr/share/kova/branding/logo/kova-mark.svg \
    usr/share/kova/branding/logo/kova-wordmark.svg \
    usr/share/kova/branding/icons/kova.svg \
    usr/share/kova/branding/wallpapers/default-dark/kova-dark.png \
    usr/share/kova/branding/boot/syslinux/splash.png \
    usr/share/kova/branding/boot/grub/kova/theme.txt \
    usr/share/kova/branding/boot/grub/kova/background.png \
    usr/share/kova/branding/boot/plymouth/kova/kova.script \
    usr/share/kova/branding/boot/plymouth/kova/descriptor.png \
    usr/share/kova/branding/fastfetch/kova.txt \
    usr/share/kova/branding/tokens/colors.json \
    usr/share/icons/hicolor/scalable/apps/kova.svg; do
    test -f "$TMP/root/$asset" || fail "bundled brand asset missing: $asset"
done
python3 - "$REPO_DIR/dist/latest.json" "$VERSION" <<'PY'
import json, sys
manifest = json.load(open(sys.argv[1]))
if manifest.get("version") != sys.argv[2]:
    raise SystemExit("latest.json version mismatch")
if not manifest.get("bundle") or not manifest.get("sha256"):
    raise SystemExit("latest.json missing bundle/checksum")
PY
pass "update bundle smoke test"

echo "[KOVA] Checking ISO-driven and rolling updates..."
grep -Fq 'usr/share/kova/update' scripts/build-iso.sh \
    || fail "build-iso must embed the platform update bundle in the ISO"
grep -Fq 'KOVA_NO_ISO_LOOKUP=1' scripts/build-iso.sh \
    || fail "build-iso must build the embedded bundle without ISO lookup"
grep -Fq 'args[i] == "--iso"' core/kova.cpp \
    || fail "kova update must accept --iso"
grep -Fq 'applyKovaUpdateFromIso' core/kova.cpp \
    || fail "kova update must implement ISO-driven updates"
grep -Fq '"mount", "-o", "loop,ro"' core/kova.cpp \
    || fail "ISO-driven update must mount the ISO read-only"
grep -Fq 'manifest.tag == "main-latest"' core/kova.cpp \
    || fail "rolling main-latest builds must bypass the version gate"
cp "$BUNDLE" "$TMP/"
BUNDLE_SHA="$(sha256sum "$BUNDLE" | awk '{print $1}')"
cat > "$TMP/rolling.json" <<EOF
{
  "version": "$VERSION",
  "tag": "main-latest",
  "bundle": "kova-update-$VERSION.tar.gz",
  "sha256": "$BUNDLE_SHA"
}
EOF
mkdir -p "$TMP/rolling-root/usr/share/kova" "$TMP/rolling-home"
printf '%s\n' "$VERSION" > "$TMP/rolling-root/usr/share/kova/version"
if ! HOME="$TMP/rolling-home" KOVA_UPDATE_ROOT="$TMP/rolling-root" \
    KOVA_UPDATE_URL="$TMP/rolling.json" \
    "$TMP/kova" update --kova-only >"$TMP/rolling.out" 2>&1; then
    cat "$TMP/rolling.out" >&2
    fail "rolling update smoke test failed"
fi
grep -Fq 'rolling main-latest' "$TMP/rolling.out" \
    || fail "rolling update must bypass the version gate"
test -x "$TMP/rolling-root/usr/local/bin/kova" \
    || fail "rolling update did not extract the platform bundle"
if HOME="$TMP/rolling-home" KOVA_UPDATE_ROOT="$TMP/rolling-root" \
    KOVA_UPDATE_URL="$REPO_DIR/dist/latest.json" \
    "$TMP/kova" update --kova-only >"$TMP/stable.out" 2>&1; then
    grep -Fq 'already up to date' "$TMP/stable.out" \
        || fail "stable same-version update must stay a no-op"
else
    cat "$TMP/stable.out" >&2
    fail "stable same-version update check failed"
fi
mkdir -p "$TMP/chan-root/etc/pacman.d" "$TMP/chan-home"
cp branding/kova-repo.conf "$TMP/chan-root/etc/pacman.d/kova-repo.conf"
if ! HOME="$TMP/chan-home" KOVA_UPDATE_ROOT="$TMP/chan-root" \
    "$TMP/kova" channel main-latest >"$TMP/chan-rolling.out" 2>&1; then
    cat "$TMP/chan-rolling.out" >&2
    fail "kova channel main-latest failed"
fi
grep -Fq 'Server = https://nathanoyewole.github.io/kova/repo/main/$arch' \
    "$TMP/chan-root/etc/pacman.d/kova-repo.conf" \
    || fail "kova channel main-latest must switch [kova-repo] to the rolling repository"
grep -Fq 'release_tag=main-latest' "$TMP/chan-home/.config/kova/update.conf" \
    || fail "kova channel main-latest must persist release_tag=main-latest"
if ! HOME="$TMP/chan-home" KOVA_UPDATE_ROOT="$TMP/chan-root" \
    "$TMP/kova" channel stable >"$TMP/chan-stable.out" 2>&1; then
    cat "$TMP/chan-stable.out" >&2
    fail "kova channel stable failed"
fi
grep -Fq 'Server = https://nathanoyewole.github.io/kova/repo/stable/$arch' \
    "$TMP/chan-root/etc/pacman.d/kova-repo.conf" \
    || fail "kova channel stable must restore the stable repository"
mkdir -p "$TMP/chan-custom/etc/pacman.d" "$TMP/chan-custom-home"
sed 's|https://nathanoyewole.github.io/kova/repo/stable/\$arch|https://mirror.example.invalid/kova/\$arch|' \
    branding/kova-repo.conf > "$TMP/chan-custom/etc/pacman.d/kova-repo.conf"
HOME="$TMP/chan-custom-home" KOVA_UPDATE_ROOT="$TMP/chan-custom" \
    "$TMP/kova" channel main-latest >"$TMP/chan-custom.out" 2>&1 || true
grep -Fq 'mirror.example.invalid' \
    "$TMP/chan-custom/etc/pacman.d/kova-repo.conf" \
    || fail "kova channel must preserve custom [kova-repo] mirror URLs"
pass "ISO-driven and rolling updates"

echo "[KOVA] Checking KOVA pacman repository and package..."
for asset in packaging/PKGBUILD packaging/kova-cli.install \
    packaging/kova-desktop.install packaging/kova-system.install \
    packaging/termwall/PKGBUILD scripts/build-repo.sh scripts/kova-wallpaper \
    scripts/kova-system-sync.sh \
    scripts/kova-stage-config.sh branding/kova-repo.conf \
    .github/workflows/publish-repo.yml; do
    [ -s "$asset" ] || fail "missing pacman repository asset: $asset"
done
grep -Fq "pkgname=('kova-cli' 'kova-desktop' 'kova-system')" packaging/PKGBUILD \
    || fail "PKGBUILD must declare the split kova-cli, kova-desktop, and kova-system packages"
for component in kova-cli kova-desktop kova-system; do
    grep -Fq "package_${component}()" packaging/PKGBUILD \
        || fail "PKGBUILD missing package function: $component"
    grep -Fq "install=${component}.install" packaging/PKGBUILD \
        || fail "PKGBUILD must wire the $component install scriptlet"
    grep -Fq 'post_upgrade()' "packaging/${component}.install" \
        || fail "$component install scriptlet must refresh on upgrade"
    grep -Fq '/usr/libexec/kova/kova-system-sync --post-install' \
        "packaging/${component}.install" \
        || fail "$component scriptlet must invoke kova-system-sync"
done
grep -Fq 'Include = /etc/pacman.d/kova-repo.conf' scripts/build-iso.sh \
    || fail "build-iso must enable the KOVA repo in the live pacman.conf"
grep -Fq 'scripts/build-repo.sh' scripts/build-iso.sh \
    || fail "build-iso must build the local KOVA packages"
grep -Fq 'for component in kova-cli kova-desktop kova-system; do' scripts/build-iso.sh \
    || fail "build-iso must verify all split KOVA packages"
grep -Fq 'cp "${LOCAL_PKGS[@]}" "$AIROOT/usr/share/kova/local/"' scripts/build-iso.sh \
    || fail "build-iso must embed all split KOVA packages for network installs"
grep -Fq 'Pruning staged files owned by KOVA packages' scripts/build-iso.sh \
    || fail "build-iso must remove package-owned staged files before mkarchiso"
grep -Fq 'sudo mkarchiso -v' scripts/build-iso.sh \
    || fail "build-iso must run mkarchiso (script truncated?)"
grep -Fq 'for local_pkg in "${LOCAL_PKGS[@]}"; do' scripts/build-iso.sh \
    && grep -Fq 'tar --zstd -tf "$local_pkg"' scripts/build-iso.sh \
    || fail "build-iso must derive staged cleanup from every built package"
grep -Fq 'Server = https://nathanoyewole.github.io/kova/repo/stable/$arch' \
    branding/kova-repo.conf \
    || fail "kova-repo.conf must point at the GitHub Pages stable repository"
if grep -q 'TrustAll' branding/kova-repo.conf packaging/PKGBUILD; then
    fail "KOVA repo configuration must not use insecure TrustAll"
fi
grep -Fq 'publish_branch: gh-pages' .github/workflows/publish-repo.yml \
    || fail "publish-repo workflow must publish to GitHub Pages gh-pages"
grep -Fq 'publish_dir: ./site' .github/workflows/publish-repo.yml \
    || fail "publish-repo workflow must publish the GitHub Pages site directory"
grep -Fq 'scripts/build-repo.sh' .github/workflows/publish-repo.yml \
    || fail "publish-repo workflow must build the pacman repository"
grep -Fq 'for component in kova-cli kova-desktop kova-system; do' .github/workflows/publish-repo.yml \
    || fail "publish-repo workflow must verify split KOVA packages"
grep -Fq 'cargo build --release --locked --manifest-path kova-config-validator/Cargo.toml' .github/workflows/publish-repo.yml \
    || fail "publish-repo workflow must prebuild kova-config-validator before makepkg"
grep -Fq 'cargo build --release --locked --manifest-path kova-scan/Cargo.toml' .github/workflows/publish-repo.yml \
    || fail "publish-repo workflow must prebuild kova-scan before makepkg"
grep -Fq 'cargo build --release --locked --manifest-path kova-config-validator/Cargo.toml' .github/workflows/update-main.yml \
    || fail "update-main workflow must prebuild kova-config-validator"
grep -Fq 'cargo build --release --locked --manifest-path kova-scan/Cargo.toml' .github/workflows/update-main.yml \
    || fail "update-main workflow must prebuild kova-scan"
grep -Fq 'scripts/smoke-test-update-bundle.sh' .github/workflows/update-main.yml \
    || fail "update-main workflow must use the shared update-bundle smoke test"
grep -Fq 'usr/share/kova/templates/etc' scripts/smoke-test-update-bundle.sh \
    || fail "shared bundle smoke test must verify config templates"
grep -Fq 'etc/issue etc/skel/.zshrc etc/plymouth/plymouthd.conf' \
    scripts/smoke-test-update-bundle.sh \
    || fail "shared bundle smoke test must reject unsafe raw config paths"
grep -Fq 'keep_files: true' .github/workflows/publish-repo.yml \
    || fail "publish-repo workflow must preserve the rolling repository on gh-pages"
grep -Fq 'termwall-*.pkg.tar.zst' .github/workflows/publish-repo.yml \
    || fail "publish-repo workflow must verify the termwall package"
grep -Fq 'scripts/build-repo.sh' .github/workflows/update-main.yml \
    || fail "update-main workflow must build rolling packages"
grep -Fq 'KOVA_REPO_CHANNEL=main' .github/workflows/update-main.yml \
    || fail "update-main workflow must publish packages to the rolling channel"
grep -Fq 'GITHUB_RUN_NUMBER' .github/workflows/update-main.yml \
    || fail "update-main workflow must not depend on a git checkout before git is installed"
grep -Fq 'repo/main/x86_64' .github/workflows/update-main.yml \
    || fail "update-main workflow must output packages under repo/main/x86_64"
grep -Fq 'keep_files: true' .github/workflows/update-main.yml \
    || fail "update-main workflow must preserve the stable repository on gh-pages"
grep -Fq 'kova-wallpaper' .github/workflows/update-main.yml \
    || fail "update-main workflow must verify the bundled kova-wallpaper helper"
grep -Fq 'switchKovaRepoChannel' core/kova.cpp \
    || fail "kova channel must switch [kova-repo] between stable and rolling"
grep -Fq 'KOVA_REPO_ROLLING_URL' core/kova.cpp \
    || fail "kova CLI must know the rolling package repository URL"
grep -Fq -- '-(test|alpha|beta|rc)(\.[0-9]+)?' .github/workflows/build-iso.yml \
    || fail "build-iso workflow must accept v0.x.y-stage.N tags"
grep -Fq 'ISO_TAG_SUFFIX="${TAG#v$VERSION}"' .github/workflows/build-iso.yml \
    || fail "build-iso workflow must preserve the full tag suffix"
grep -Fq 'tag_name: ${{ github.ref_name }}' .github/workflows/build-iso.yml \
    || fail "build-iso workflow must publish to the tag-matched release"
[ -s site/index.html ] || fail "missing GitHub Pages landing page: site/index.html"
for needle in \
    'ENGINEERED TO BE QUIET.' \
    'Less noise. More control.' \
    'ENGINEERED LINUX ENVIRONMENT' \
    '#09090B' \
    '#A3E635'; do
    grep -Fq "$needle" site/index.html \
        || fail "GitHub Pages landing page missing: $needle"
done
if grep -Fq '/home/bola' site/index.html; then
    fail "GitHub Pages landing page must not contain local checkout paths"
fi
for needle in \
    'kova-cli' \
    'kova-desktop' \
    '.kova-new' \
    'optional (unauthenticated)'; do
    grep -Fq "$needle" site/index.html \
        || fail "GitHub Pages landing page missing update documentation: $needle"
done
for needle in 'kova-cli' 'kova-desktop' '.kova-new' 'optional (unauthenticated)'; do
    grep -Fq "$needle" README.md \
        || fail "README missing update documentation: $needle"
    grep -Fq "$needle" TESTING.md \
        || fail "TESTING missing update documentation: $needle"
done
grep -Fq 'KOVA_REPO_DIR' scripts/build-repo.sh \
    || fail "build-repo must support a configurable output directory"
grep -Fq 'for component in kova-cli kova-desktop kova-system; do' scripts/build-repo.sh \
    || fail "build-repo must verify all split packages"
grep -Fq 'applyKovaUpdate' core/kova.cpp \
    || fail "bundle fallback must remain available in kova update"
grep -Fq 'KOVA_UPDATE_BACKEND' core/kova.cpp \
    || fail "kova update must support forcing the bundle fallback"
grep -Fq 'adoptKovaPackage' core/kova.cpp \
    || fail "kova update must adopt existing systems into split KOVA packages"
grep -Fq 'pacman.d/kova-repo.conf' scripts/kova-stage-config.sh \
    || fail "stage-config must ship the KOVA repo config template"
grep -Fq -- '--templates-only' scripts/build-update.sh \
    || fail "update bundle must stage versioned templates instead of raw /etc files"
grep -Fq 'kova-system-sync' scripts/build-update.sh \
    || fail "update bundle must stage kova-system-sync"
grep -Fq 'scripts/kova-radio-init.sh' scripts/build-update.sh \
    || fail "update bundle must stage the radio-init helper"
grep -Fq -- '--config-only' scripts/kova-postinstall.sh \
    || fail "postinstall must synchronize staged KOVA templates"
grep -Fq 'usr/share/kova/local' scripts/kova-install.sh \
    || fail "offline/network installer must handle the embedded local packages"
grep -Fq 'pacmanPackageInstalled("kova-system")' core/kova.cpp \
    || fail "kova update must detect the installed kova-system package"
grep -Fq '"kova-cli", "kova-desktop"' core/kova.cpp \
    || fail "kova update must detect split kova-cli/kova-desktop installs"

if command -v makepkg >/dev/null 2>&1 \
    && command -v repo-add >/dev/null 2>&1 \
    && command -v fakeroot >/dev/null 2>&1; then
    KOVA_REPO_DIR="$TMP/repo/stable/x86_64" \
    KOVA_REPO_BUILD_DIR="$TMP/repo-build" \
        ./scripts/build-repo.sh >/dev/null
    REPO_DIR_TMP="$TMP/repo/stable/x86_64"
    for component in kova-cli kova-desktop kova-system; do
        PKG_COMP="$(find "$REPO_DIR_TMP" -maxdepth 1 \
            -name "${component}-*.pkg.tar.zst" -type f | head -n 1)"
        [ -n "$PKG_COMP" ] || fail "build-repo did not produce $component package"
        tar --zstd -xOf "$PKG_COMP" .PKGINFO \
            | grep -q "^pkgver = $VERSION-1$" \
            || fail "$component package version mismatch"
    done
    PKG_CLI="$(find "$REPO_DIR_TMP" -maxdepth 1 -name 'kova-cli-*.pkg.tar.zst' -type f | head -n 1)"
    PKG_DESKTOP="$(find "$REPO_DIR_TMP" -maxdepth 1 -name 'kova-desktop-*.pkg.tar.zst' -type f | head -n 1)"
    PKG_SYSTEM="$(find "$REPO_DIR_TMP" -maxdepth 1 -name 'kova-system-*.pkg.tar.zst' -type f | head -n 1)"
    PKG_TERMWALL="$(find "$REPO_DIR_TMP" -maxdepth 1 -name 'termwall-*.pkg.tar.zst' -type f | head -n 1)"
    [ -n "$PKG_TERMWALL" ] || fail "build-repo did not produce termwall package"
    mapfile -t TERMWALL_FILES < <(tar --zstd -tf "$PKG_TERMWALL")
    for needed in \
        usr/bin/termwall \
        usr/lib/termwall/termwall.sh \
        usr/lib/termwall/sources/wallhaven.sh \
        usr/lib/termwall/commands/search.sh \
        usr/lib/termwall/commands/preview.sh \
        usr/lib/termwall/commands/download.sh \
        usr/lib/termwall/commands/favorites.sh; do
        array_contains_exact "$needed" "${TERMWALL_FILES[@]}" \
            || fail "termwall package missing: $needed"
    done
    [ -f "$REPO_DIR_TMP/kova-repo.db" ] \
        || fail "build-repo did not produce kova-repo.db"
    [ ! -L "$REPO_DIR_TMP/kova-repo.db" ] \
        || fail "kova-repo.db must be a real file for GitHub Pages"
    [ -f "$REPO_DIR_TMP/kova-repo.files" ] \
        || fail "build-repo did not produce kova-repo.files"
    mapfile -t CLI_FILES < <(tar --zstd -tf "$PKG_CLI")
    mapfile -t DESKTOP_FILES < <(tar --zstd -tf "$PKG_DESKTOP")
    mapfile -t SYSTEM_FILES < <(tar --zstd -tf "$PKG_SYSTEM")
    for needed in \
        usr/local/bin/kova \
        usr/local/bin/kova-session \
        usr/local/bin/kova-wallpaper \
        usr/local/bin/start-hyprland \
        usr/local/bin/kova-postinstall \
        usr/local/bin/kova-install \
        usr/local/bin/kova-scan \
        usr/local/bin/kova-pkg \
        usr/local/bin/kova-welcome-check \
        usr/local/bin/kova-hello \
        usr/share/kova/bundles/starter.json \
        usr/libexec/kova/kova-telemetry \
        usr/libexec/kova/kova-radio-init \
        usr/libexec/kova/kova-system-sync \
        usr/libexec/kova/kova-config-validator \
        etc/pacman.d/kova-repo.conf \
        usr/share/kova/version; do
        array_contains_exact "$needed" "${CLI_FILES[@]}" \
            || fail "kova-cli package missing: $needed"
    done
    if array_contains_exact "usr/share/kova/etc/mimeapps.list" "${CLI_FILES[@]}"; then
        fail "kova-cli must not duplicate ownership of usr/share/kova/etc/mimeapps.list"
    fi
    for needed in \
        usr/share/kova/shell/shell.qml \
        usr/share/kova/compositor/hyprland.lua \
        usr/share/kova/compositor/niri.kdl \
        usr/share/kova/branding/tokens/colors.json \
        usr/share/kova/branding/boot/plymouth/kova/kova.script \
        usr/share/kova/branding/fastfetch/kova.txt \
        usr/share/kova/templates/etc/os-release \
        usr/share/kova/templates/etc/skel/.zshrc \
        usr/share/kova/templates/etc/skel/.config/hypr/hyprland.lua \
        usr/share/kova/templates/etc/skel/.config/niri/config.kdl \
        usr/share/kova/templates/etc/skel/.config/fastfetch/config.jsonc \
        usr/share/kova/templates/etc/pam.d/quickshell \
        usr/share/kova/templates/etc/xdg/qt6ct/qt6ct.conf \
        usr/share/kova/templates/etc/dconf/db/local.d/00-kova \
        usr/share/kova/etc/mimeapps.list \
        usr/share/plymouth/themes/kova/kova.plymouth \
        usr/share/plymouth/themes/kova/kova.script \
        usr/share/icons/hicolor/scalable/apps/kova.svg \
        usr/share/wayland-sessions/kova-hyprland.desktop \
        usr/share/wayland-sessions/kova-niri.desktop \
        usr/share/applications/kova-welcome.desktop \
        usr/share/kova/branding/glib-2.0/schemas/99_kova.gschema.override \
        etc/skel/.zshrc \
        etc/skel/.config/hypr/hyprland.lua \
        etc/skel/.config/fastfetch/config.jsonc \
        etc/skel/.config/gtk-3.0/settings.ini \
        etc/gtk-3.0/settings.ini \
        etc/gtk-4.0/settings.ini \
        etc/xdg/gtk-3.0/settings.ini \
        etc/xdg/gtk-4.0/settings.ini \
        etc/xdg/qt6ct/qt6ct.conf \
        etc/xdg/qt6ct/colors/kova-dark.conf \
        etc/pam.d/quickshell \
        etc/dconf/profile/user \
        etc/dconf/db/local.d/00-kova \
        etc/systemd/system/kova-radio-init.service; do
        array_contains_exact "$needed" "${DESKTOP_FILES[@]}" \
            || fail "kova-desktop package missing: $needed"
    done
    tar --zstd -xOf "$PKG_DESKTOP" .PKGINFO \
        | grep -q '^depend = kova-cli$' \
        || fail "kova-desktop must depend on kova-cli"
    for dep in gtk3 gtk4 dconf qt6ct adwaita-icon-theme papirus-icon-theme \
               gnome-themes-extra gsettings-desktop-schemas termwall matugen fastfetch; do
        tar --zstd -xOf "$PKG_DESKTOP" .PKGINFO \
            | grep -q "^depend = ${dep}$" \
            || fail "kova-desktop missing dependency: $dep"
    done
    tar --zstd -xOf "$PKG_SYSTEM" .PKGINFO \
        | grep -q '^depend = kova-cli$' \
        || fail "kova-system metapackage must depend on kova-cli"
    tar --zstd -xOf "$PKG_SYSTEM" .PKGINFO \
        | grep -q '^depend = kova-desktop$' \
        || fail "kova-system metapackage must depend on kova-desktop"
    grep -Fq "backup=(" packaging/PKGBUILD \
        && grep -Fq "'etc/pacman.d/kova-repo.conf'" packaging/PKGBUILD \
        && grep -Fq "'etc/pam.d/quickshell'" packaging/PKGBUILD \
        && grep -Fq "'etc/xdg/qt6ct/qt6ct.conf'" packaging/PKGBUILD \
        && grep -Fq "'etc/skel/.config/fastfetch/config.jsonc'" packaging/PKGBUILD \
        || fail "split packages must track config files as backup files"
    for forbidden in \
        etc/os-release \
        etc/issue \
        etc/motd \
        etc/bluetooth/main.conf \
        etc/plymouth/plymouthd.conf \
        etc/xdg/mimeapps.list \
        etc/skel/.zprofile; do
        if array_contains_exact "$forbidden" "${CLI_FILES[@]}" \
            || array_contains_exact "$forbidden" "${DESKTOP_FILES[@]}" \
            || array_contains_exact "$forbidden" "${SYSTEM_FILES[@]}"; then
            fail "KOVA packages must not own conflict-prone path: $forbidden"
        fi
    done
    mkdir -p "$TMP/pkgroot/etc"
    tar --zstd -xf "$PKG_CLI" -C "$TMP/pkgroot"
    tar --zstd -xf "$PKG_DESKTOP" -C "$TMP/pkgroot"
    printf '[options]\nArchitecture = auto\n' > "$TMP/pkgroot/etc/pacman.conf"
    KOVA_SYNC_ROOT="$TMP/pkgroot" \
        "$TMP/pkgroot/usr/libexec/kova/kova-system-sync" --config-only
    KOVA_SYNC_ROOT="$TMP/pkgroot" \
        "$TMP/pkgroot/usr/libexec/kova/kova-system-sync" --config-only
    [ "$(grep -cF 'Include = /etc/pacman.d/kova-repo.conf' \
        "$TMP/pkgroot/etc/pacman.conf")" -eq 1 ] \
        || fail "kova-system-sync must add the pacman include exactly once"
    for synced in \
        etc/os-release etc/issue etc/motd etc/bluetooth/main.conf \
        etc/plymouth/plymouthd.conf etc/xdg/mimeapps.list \
        etc/kova/update.conf etc/pacman.d/kova-repo.conf \
        etc/systemd/system/kova-radio-init.service; do
        [ -f "$TMP/pkgroot/$synced" ] \
            || fail "kova-system-sync did not write $synced"
    done
    # Unchanged destinations follow updated templates.
    printf 'KOVA issue v2\n' \
        > "$TMP/pkgroot/usr/share/kova/templates/etc/issue"
    KOVA_SYNC_ROOT="$TMP/pkgroot" \
        "$TMP/pkgroot/usr/libexec/kova/kova-system-sync" --config-only
    grep -Fq 'KOVA issue v2' "$TMP/pkgroot/etc/issue" \
        || fail "kova-system-sync must update unmodified templates"
    # Administrator edits are preserved and candidates are written as .kova-new.
    printf 'CUSTOM ADMIN MOTD\n' > "$TMP/pkgroot/etc/motd"
    printf 'KOVA motd v2\n' \
        > "$TMP/pkgroot/usr/share/kova/templates/etc/motd"
    printf 'Server = https://mirror.example.invalid/$arch\n' \
        > "$TMP/pkgroot/etc/pacman.d/kova-repo.conf"
    KOVA_SYNC_ROOT="$TMP/pkgroot" \
        "$TMP/pkgroot/usr/libexec/kova/kova-system-sync" --config-only
    grep -Fq 'CUSTOM ADMIN MOTD' "$TMP/pkgroot/etc/motd" \
        || fail "kova-system-sync must preserve administrator edits"
    grep -Fq 'KOVA motd v2' "$TMP/pkgroot/etc/motd.kova-new" \
        || fail "kova-system-sync must write .kova-new candidates for edited templates"
    grep -Fq 'mirror.example.invalid' "$TMP/pkgroot/etc/pacman.d/kova-repo.conf" \
        || fail "kova-system-sync must preserve administrator kova-repo.conf edits"
    pass "pacman repository package smoke test"
else
    echo "  (skipped package/repo build: makepkg, repo-add, or fakeroot missing)"
fi
pass "pacman repository integration"

echo "[KOVA] Checking shell IPC invocations..."
if grep -RIn --exclude-dir=.git --exclude=check.sh 'qs ipc' compositor scripts shell core; then
    fail "qs ipc without -p /usr/share/kova/shell breaks keybind IPC"
fi
pass "shell IPC path"

echo "[KOVA] Checking TermWall and adaptive wallpaper integration..."
[ -x scripts/kova-wallpaper ] || fail "scripts/kova-wallpaper must be executable"
grep -Fq 'pkgname=termwall' packaging/termwall/PKGBUILD \
    || fail "termwall PKGBUILD must declare pkgname=termwall"
grep -Fq 'termwall-*.pkg.tar.zst' scripts/build-repo.sh \
    || fail "build-repo must package termwall"
grep -Fq 'termwall-*.pkg.tar.zst' scripts/build-iso.sh \
    || fail "build-iso must embed the termwall package"
for needle in 'cmd_set' 'cmd_next' 'cmd_random' 'cmd_sync' \
    'matugen image' 'updateWallpaper' 'kitty-palette.conf' 'niri-palette.kdl'; do
    grep -Fq "$needle" scripts/kova-wallpaper \
        || fail "kova-wallpaper missing required behavior: $needle"
done
grep -Fq 'kova-system|kova-cli|kova-desktop|termwall)' scripts/kova-install.sh \
    || fail "network install must install termwall from the embedded KOVA packages"
grep -Fq "\\( -name 'kova-*.pkg.tar.zst' -o -name 'termwall-*.pkg.tar.zst' \\)" \
    scripts/kova-install.sh \
    || fail "network install must stage both kova-* and termwall packages"
for needle in \
    'hl.bind("ALT + W"' \
    'hl.bind("ALT + SHIFT + W"' \
    'class = "kova-termwall"' \
    'kova-wallpaper next'; do
    grep -Fq "$needle" compositor/hyprland.lua \
        || fail "hyprland.lua missing TermWall integration: $needle"
done
for needle in \
    'Alt+W' \
    'Alt+Shift+W' \
    'include optional=true "~/.local/state/kova/niri-palette.kdl"'; do
    grep -Fq "$needle" compositor/niri.kdl \
        || fail "niri.kdl missing TermWall integration: $needle"
done
grep -Fq 'include ~/.local/state/kova/kitty-palette.conf' compositor/kitty.conf \
    || fail "kitty.conf must include the adaptive palette"
grep -Fq 'function updateWallpaper(wallpaperPath: string): void' shell/shell.qml \
    || fail "shell must expose the updateWallpaper IPC"
grep -Fq 'Tokens.applyTheme(data.colors)' shell/shell.qml \
    || fail "shell must apply theme.json palette updates"
grep -Fq '/.local/state/kova/theme.json' shell/shell.qml \
    || fail "shell must watch ~/.local/state/kova/theme.json"
grep -Fq 'function applyTheme(colors: var): void' shell/theme/Tokens.qml \
    || fail "Tokens must expose applyTheme"
grep -Fq 'property color liveAccent' shell/theme/Tokens.qml \
    || fail "Tokens must expose dynamic live palette properties"
grep -Fq 'property string wallpaperPath' shell/core/State.qml \
    || fail "KovaState must track wallpaperPath"
grep -Fq 'Adaptive Wallpaper Palette' shell/modules/Settings.qml \
    || fail "Settings must expose adaptive wallpaper palette sync"
grep -Fq 'KovaState.wallpaperPath' shell/components/BrandBackdrop.qml \
    || fail "BrandBackdrop must render the selected wallpaper"
for manifest in iso/profile/packages.x86_64 branding/packages-installed.txt; do
    for pkg in termwall matugen; do
        grep -Fxq "$pkg" <(grep -vE '^[[:space:]]*(#|$)' "$manifest") \
            || fail "manifest missing $pkg: $manifest"
    done
done
pass "TermWall and adaptive wallpaper integration"

echo "[KOVA] Checking theme, wallpaper, lock, and power primitives..."
for helper in kova-apply kova-wall kova-theme kova-pack kova-pkg \
    kova-welcome-check kova-hello kova-doctor kova-session.sh; do
    [ -x "scripts/$helper" ] || fail "scripts/$helper must be executable"
done
[ -L scripts/kova-session ] || fail "scripts/kova-session must be a symlink"
[ "$(readlink scripts/kova-session)" = "kova-session.sh" ] \
    || fail "scripts/kova-session must point at kova-session.sh"
grep -Fq "'imagemagick'" packaging/PKGBUILD \
    || fail "kova-cli must depend on imagemagick for lock pre-bake and analysis"
for helper in kova-apply kova-wall kova-theme kova-pack kova-pkg \
    kova-welcome-check kova-hello kova-doctor; do
    grep -Fq "install -Dm755 \"\$REPO_DIR/scripts/$helper\" \"\$ROOT/usr/local/bin/$helper\"" \
        scripts/build-update.sh \
        || fail "build-update must stage $helper"
    grep -Fq "install -Dm755 \"\$REPO_DIR/scripts/$helper\" \"\$AIROOT/usr/local/bin/$helper\"" \
        scripts/build-iso.sh \
        || fail "build-iso must stage $helper"
    grep -Fq "install -Dm755 \"\$_source_dir/scripts/$helper\"" \
        packaging/PKGBUILD \
        || fail "PKGBUILD must install $helper"
    grep -Fq "usr/local/bin/$helper" scripts/kova-postinstall.sh \
        || fail "postinstall must copy/require $helper"
done
grep -Fq 'install -Dm755 "$REPO_DIR/scripts/kova-session.sh" "$AIROOT/usr/local/bin/kova-session"' \
    scripts/build-iso.sh \
    || fail "build-iso must install kova-session.sh as kova-session"
grep -Fq 'scripts/smoke-test-update-bundle.sh' .github/workflows/build-iso.yml \
    || fail "build-iso workflow must use the shared update-bundle smoke test"
grep -Fq 'usr/local/bin/kova-apply' scripts/smoke-test-update-bundle.sh \
    || fail "shared bundle smoke test must verify the KOVA CLI helpers"

if ! (
    set -euo pipefail
    CLI_ROOT="$TMP/cli"
    mkdir -p "$CLI_ROOT/home" "$CLI_ROOT/bin" "$CLI_ROOT/run"
    export HOME="$CLI_ROOT/home"
    export XDG_CONFIG_HOME="$HOME/.config"
    export XDG_STATE_HOME="$HOME/.local/state"
    export XDG_DATA_HOME="$HOME/.local/share"
    export XDG_RUNTIME_DIR="$CLI_ROOT/run"
    export MOCK_LOG="$CLI_ROOT/mock.log"
    export PATH="$REPO_DIR/scripts:$CLI_ROOT/bin:$PATH"
    unset HYPRLAND_INSTANCE_SIGNATURE NIRI_SOCKET XDG_SESSION_ID KOVA_ECO_MODE KOVA_PROFILE || true

    die() { printf 'primitive check failed: %s\n' "$*" >&2; exit 1; }

    cat > "$CLI_ROOT/bin/qs" <<'EOF'
#!/usr/bin/env bash
echo "qs $*" >> "$MOCK_LOG"
[ "${MOCK_QS_FAIL:-0}" = 1 ] && exit 1
exit 0
EOF
    cat > "$CLI_ROOT/bin/hyprctl" <<'EOF'
#!/usr/bin/env bash
echo "hyprctl sig=${HYPRLAND_INSTANCE_SIGNATURE:-} args=$*" >> "$MOCK_LOG"
if [ "${MOCK_HYPR_LEGACY_ONLY:-0}" = 1 ] && [ "$2" = "hl.dsp.exit()" ]; then exit 1; fi
[ "${MOCK_HYPRCTL_FAIL:-0}" = 1 ] && exit 1
exit 0
EOF
    cat > "$CLI_ROOT/bin/systemctl" <<'EOF'
#!/usr/bin/env bash
echo "systemctl $*" >> "$MOCK_LOG"
[ "${MOCK_SYSTEMCTL_FAIL:-0}" = 1 ] && exit 1
exit 0
EOF
    cat > "$CLI_ROOT/bin/loginctl" <<'EOF'
#!/usr/bin/env bash
echo "loginctl $*" >> "$MOCK_LOG"
[ "${MOCK_LOGINCTL_FAIL:-0}" = 1 ] && exit 1
exit 0
EOF
    cat > "$CLI_ROOT/bin/niri" <<'EOF'
#!/usr/bin/env bash
echo "niri $*" >> "$MOCK_LOG"
exit 0
EOF
    cat > "$CLI_ROOT/bin/termwall" <<'EOF'
#!/usr/bin/env bash
echo "termwall $*" >> "$MOCK_LOG"
exit 0
EOF
    cat > "$CLI_ROOT/bin/pgrep" <<'EOF'
#!/usr/bin/env bash
exit 1
EOF
    cat > "$CLI_ROOT/bin/pkill" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
    cat > "$CLI_ROOT/bin/matugen" <<'EOF'
#!/usr/bin/env bash
if [ "${MOCK_MATUGEN_MODE:-nested}" = nested ]; then
    printf '{"colors":{"primary":{"color":"#abcdef"}}}\n'
else
    printf '{"colors":{"primary":"a1b2c3"}}\n'
fi
EOF
    chmod +x "$CLI_ROOT/bin/"*

    # State initialization, jq validation, and key-aware typing.
    kova-apply --dry-run >/dev/null
    kova-apply >/dev/null
    kova-apply --dry-run --set theme tokyonight >/dev/null
    [ "$(jq -r '.theme' "$XDG_CONFIG_HOME/kova/state.json")" = "mono-obsidian" ] \
        || die "dry-run must not persist state changes"
    STATE="$XDG_CONFIG_HOME/kova/state.json"
    jq -e '.version == 1 and .theme == "mono-obsidian" and .accent_override == null and .eco_mode == false and .lock.mode == "dimmed-wallpaper" and (.packs.sparse_dirs | type == "array")' \
        "$STATE" >/dev/null || die "default state.json schema"
    kova-apply --set lock.badge_text true --set lock.show_clock false >/dev/null
    jq -e '.lock.badge_text == "true" and (.lock.badge_text | type == "string") and .lock.show_clock == false' \
        "$STATE" >/dev/null || die "string/boolean key typing"
    if kova-apply --set eco_mode maybe >/dev/null 2>&1; then die "invalid boolean accepted"; fi
    if kova-apply --set accent_override red >/dev/null 2>&1; then die "invalid accent accepted"; fi
    kova-apply --set accent_override '#112233' --set packs.sparse_dirs 'dark light, extra' >/dev/null
    jq -e '.accent_override == "#112233" and .packs.sparse_dirs == ["dark","light","extra"]' \
        "$STATE" >/dev/null || die "accent or sparse_dirs parsing"
    kova-apply --set packs.sparse_dirs '["dark","light"]' >/dev/null
    jq -e '.packs.sparse_dirs == ["dark","light"]' "$STATE" >/dev/null \
        || die "JSON sparse_dirs parsing"
    kova-apply --set accent_override null --set lock.logo_path '~/logo.png' >/dev/null
    [ "$(jq -r '.lock.logo_path' "$STATE")" = "$HOME/logo.png" ] \
        || die "tilde expansion in state paths"

    # Theme presets and explicit accent extraction.
    kova-theme list 2>/dev/null | grep -Fq 'mono-obsidian (default)' \
        || die "theme list default order"
    [ "$(kova-theme current)" = "mono-obsidian" ] || die "theme current default"
    if kova-theme set nonexistent >/dev/null 2>&1; then die "unknown theme accepted"; fi
    kova-theme set tokyonight >/dev/null
    jq -e '.preset == "tokyonight" and .colors.primary == "#7AA2F7"' \
        "$XDG_STATE_HOME/kova/theme.json" >/dev/null || die "preset theme generation"

    mkdir -p "$XDG_DATA_HOME/termwall/wallpapers"
    cp "$REPO_DIR/branding/wallpapers/default-dark/kova-dark.png" \
        "$XDG_DATA_HOME/termwall/wallpapers/dark-night.png"
    cp "$REPO_DIR/branding/wallpapers/default-dark/kova-dark.png" \
        "$XDG_DATA_HOME/termwall/wallpapers/light-day.png"
    kova-wall import >/dev/null
    WALL_DARK="$XDG_DATA_HOME/kova/wallpapers/dark-night.png"
    WALL_LIGHT="$XDG_DATA_HOME/kova/wallpapers/light-day.png"
    [ -f "$WALL_DARK" ] && [ -f "$WALL_LIGHT" ] || die "wallpaper import"
    META="$XDG_DATA_HOME/kova/wallpapers/.meta/buckets.json"
    jq -e --arg d "$WALL_DARK" --arg l "$WALL_LIGHT" \
        '(.dark | index($d)) != null and (.light | index($l)) != null and
         (.all | index($d)) != null and (.all | index($l)) != null' \
        "$META" >/dev/null || die "bucket metadata batch"
    grep -Fx "$WALL_DARK" >/dev/null <<< "$(kova-wall list --paths)" \
        || die "wallpaper list"
    grep -Eq '^dark: [1-9]' >/dev/null <<< "$(kova-wall buckets)" \
        || die "wallpaper bucket counts"
    kova-wall set "$WALL_DARK" >/dev/null
    jq -e --arg p "$WALL_DARK" '.wallpaper.path == $p and .wallpaper.source == "local"' \
        "$STATE" >/dev/null || die "wallpaper set state"
    [ "$(cat "$XDG_STATE_HOME/kova/current-wallpaper")" = "$WALL_DARK" ] \
        || die "current-wallpaper sync"
    kova-wall random --bucket light >/dev/null
    jq -e --arg p "$WALL_LIGHT" '.wallpaper.path == $p' "$STATE" >/dev/null \
        || die "random bucket selection"
    kova-wall set "$WALL_DARK" >/dev/null

    # Lock background pre-bake (blur PNG vs eco resize-only) and mode fallback.
    if command -v magick >/dev/null 2>&1 || command -v convert >/dev/null 2>&1; then
        dims() {
            if command -v magick >/dev/null 2>&1; then
                magick identify -format '%wx%h' "$1"
            else
                identify -format '%wx%h' "$1"
            fi
        }
        LOCK_BG="$XDG_CONFIG_HOME/kova/cache/lock-bg.png"
        [ -s "$LOCK_BG" ] || die "lock background was not pre-baked"
        [ "$(dims "$LOCK_BG")" = "1600x1000" ] || die "normal lock background size"
        kova-apply --set eco_mode true >/dev/null
        [ "$(dims "$LOCK_BG")" = "1280x800" ] || die "eco lock background size"
        kova-apply --set eco_mode false >/dev/null
        kova-apply --set lock.mode solid >/dev/null
        [ ! -e "$LOCK_BG" ] || die "lock-bg must be removed for solid mode"
        kova-apply --set lock.mode dimmed-wallpaper >/dev/null
        [ -s "$LOCK_BG" ] || die "lock background not restored"
    fi

    # Explicit accent extraction with nested and flat matugen schemas.
    MOCK_MATUGEN_MODE=nested kova-theme accent-from-wall >/dev/null
    jq -e '.accent_override == "#ABCDEF"' "$STATE" >/dev/null \
        || die "accent extraction nested schema"
    MOCK_MATUGEN_MODE=flat kova-theme accent-from-wall >/dev/null
    jq -e '.accent_override == "#A1B2C3"' "$STATE" >/dev/null \
        || die "accent extraction flat schema without #"
    kova-theme clear-accent >/dev/null
    jq -e '.accent_override == null and .colors.primary == "#7AA2F7"' \
        "$XDG_STATE_HOME/kova/theme.json" >/dev/null || die "clear accent"

    # Removing the active wallpaper clears state and current-wallpaper.
    kova-wall remove "$WALL_DARK" >/dev/null
    jq -e '.wallpaper.path == ""' "$STATE" >/dev/null || die "remove active wallpaper state"
    [ ! -e "$XDG_STATE_HOME/kova/current-wallpaper" ] || die "current-wallpaper cleared"
    kova-wall set "$WALL_LIGHT" >/dev/null

    # Compat wrapper delegates to kova-wall and exposes TermWall browse.
    : > "$MOCK_LOG"
    kova-wallpaper browse
    grep -Fq 'termwall browse' "$MOCK_LOG" || die "kova-wallpaper browse delegation"
    kova-wallpaper set "$WALL_LIGHT" >/dev/null
    jq -e --arg p "$WALL_LIGHT" '.wallpaper.path == $p' "$STATE" >/dev/null \
        || die "kova-wallpaper set state sync"
    kova-pack --help >/dev/null 2>&1 || die "kova-pack help"
    kova-doctor --help >/dev/null 2>&1 || die "kova-doctor help"
    if kova-doctor --bogus >/dev/null 2>&1; then die "kova-doctor unknown arg accepted"; fi
    env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE -u NIRI_SOCKET \
        kova-doctor --json > "$CLI_ROOT/doctor.json"
    jq -e '.summary.pass > 0 and (.checks | length) > 0' "$CLI_ROOT/doctor.json" >/dev/null \
        || die "kova-doctor JSON output"

    # Sparse/blobless pack sync, offline fallback, and wrapper.
    if command -v git >/dev/null 2>&1; then
        REMOTE="$CLI_ROOT/pack-remote"
        mkdir -p "$REMOTE/dark" "$REMOTE/light"
        cp "$REPO_DIR/branding/wallpapers/default-dark/kova-dark.png" "$REMOTE/dark/one.png"
        cp "$REPO_DIR/branding/wallpapers/default-dark/kova-dark.png" "$REMOTE/light/two.png"
        git -C "$REMOTE" init -q -b main
        git -C "$REMOTE" -c user.email=test@example.invalid -c user.name=test add .
        git -C "$REMOTE" -c commit.gpgsign=false \
            -c user.email=test@example.invalid -c user.name=test commit -qm init
        PACK_DIR="$XDG_DATA_HOME/kova/packs/pack-remote"
        kova-pack sync --repo "file://$REMOTE/" --branch main --sparse dark >/dev/null
        [ -f "$PACK_DIR/dark/one.png" ] || die "sparse pack dark file missing"
        [ ! -e "$PACK_DIR/light/two.png" ] || die "sparse pack fetched unrequested dir"
        [ "$(git -C "$PACK_DIR" config --get remote.origin.promisor)" = "true" ] \
            || die "pack clone must be blobless promisor"
        [ "$(git -C "$PACK_DIR" rev-parse --is-shallow-repository)" = "true" ] \
            || die "pack clone must be shallow"
        git -C "$PACK_DIR" sparse-checkout list | grep -Fxq dark \
            || die "pack sparse-checkout list"
        jq -e --arg r "file://$REMOTE/" \
            '.packs.default_repo == $r and .packs.branch == "main" and .packs.sparse_dirs == ["dark"]' \
            "$STATE" >/dev/null || die "pack state persistence"
        mv "$REMOTE" "$REMOTE.offline"
        kova-wall sync --repo "file://$REMOTE/" --branch main --sparse dark \
            >/dev/null 2>"$CLI_ROOT/offline.log"
        grep -Fq 'using existing local pack copy' "$CLI_ROOT/offline.log" \
            || die "offline existing pack warning"
        [ -f "$PACK_DIR/dark/one.png" ] || die "offline sync removed local pack"
        if kova-wall sync --repo "file://$CLI_ROOT/nonexistent" --sparse dark \
            >/dev/null 2>&1; then
            die "offline new pack sync succeeded"
        fi
        mv "$REMOTE.offline" "$REMOTE"
        kova-pack sync --repo "file://$REMOTE/" --branch main --sparse light >/dev/null
        [ -f "$PACK_DIR/light/two.png" ] || die "kova-pack wrapper sparse sync"
    fi

    # Sparse directory validation rejects traversal and option injection.
    if kova-wall sync --repo "file://$CLI_ROOT/nonexistent" --sparse '../evil' \
            >/dev/null 2>"$CLI_ROOT/sparse.log"; then
        die "invalid sparse directory accepted"
    fi
    grep -Fq 'invalid sparse directory' "$CLI_ROOT/sparse.log" \
        || die "invalid sparse directory error message"
    if kova-wall sync --repo "file://$CLI_ROOT/nonexistent" --sparse '--upload-pack=x' \
            >/dev/null 2>&1; then
        die "option-like sparse directory accepted"
    fi

    # Session/power dispatch with mocked tools and a live Hyprland socket.
    mkdir -p "$XDG_RUNTIME_DIR/hypr/live-sig"
    python3 - "$XDG_RUNTIME_DIR/hypr/live-sig/.socket.sock" <<'SOCKPY'
import socket, sys
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.bind(sys.argv[1])
s.close()
SOCKPY
    : > "$MOCK_LOG"
    kova-session lock >/dev/null
    grep -Fq 'qs -p /usr/share/kova/shell ipc call kova lock' "$MOCK_LOG" \
        || die "session lock IPC command"
    : > "$MOCK_LOG"
    MOCK_QS_FAIL=1 XDG_SESSION_ID=5 kova-session lock >/dev/null
    grep -Fq 'loginctl lock-session 5' "$MOCK_LOG" || die "session lock loginctl fallback"
    if MOCK_QS_FAIL=1 MOCK_LOGINCTL_FAIL=1 XDG_SESSION_ID=5 \
        kova-session lock >/dev/null 2>&1; then
        die "session lock failure must return nonzero"
    fi
    : > "$MOCK_LOG"
    HYPRLAND_INSTANCE_SIGNATURE=live-sig kova-session logout >/dev/null
    grep -Fq 'hyprctl sig=live-sig args=dispatch hl.dsp.exit()' "$MOCK_LOG" \
        || die "session logout Hyprland dispatch"
    : > "$MOCK_LOG"
    HYPRLAND_INSTANCE_SIGNATURE=stale kova-session logout >/dev/null
    grep -Fq 'hyprctl sig=live-sig args=dispatch hl.dsp.exit()' "$MOCK_LOG" \
        || die "session logout stale signature discovery"
    : > "$MOCK_LOG"
    HYPRLAND_INSTANCE_SIGNATURE=live-sig MOCK_HYPR_LEGACY_ONLY=1 \
        kova-session logout >/dev/null
    grep -Fq 'hyprctl sig=live-sig args=dispatch exit' "$MOCK_LOG" \
        || die "session logout legacy fallback"
    : > "$MOCK_LOG"
    kova-session suspend >/dev/null
    kova-session reboot >/dev/null
    kova-session poweroff >/dev/null
    grep -Fq 'systemctl suspend' "$MOCK_LOG" || die "session suspend"
    grep -Fq 'systemctl reboot' "$MOCK_LOG" || die "session reboot"
    grep -Fq 'systemctl poweroff' "$MOCK_LOG" || die "session poweroff"
    if MOCK_SYSTEMCTL_FAIL=1 kova-session reboot >/dev/null 2>&1; then
        die "session power failure must return nonzero"
    fi
    kova-session --help >/dev/null 2>&1 || die "session help"
); then
    fail "theme/wallpaper/lock/power primitive tests failed"
fi

# Static QML/shell wiring assertions for the new desktop controls.
grep -Fq 'function shakeAnim()' shell/modules/LockScreen.qml \
    && grep -Fq 'shakeAnimInternal.restart()' shell/modules/LockScreen.qml \
    || fail "LockScreen shakeAnim must restart the animation"
if grep -Fq 'shakeAnim.restart' shell/modules/LockScreen.qml; then
    fail "LockScreen callers must invoke shakeAnim() correctly"
fi
for needle in \
    'KovaState.lockMode' \
    'KovaState.lockLogoPath' \
    'KovaState.lockBadgeText' \
    'KovaState.lockShowClock' \
    'KovaState.lockBgRevision' \
    'lock-bg.png'; do
    grep -Fq "$needle" shell/modules/LockScreen.qml \
        || fail "LockScreen missing state wiring: $needle"
done
for needle in \
    'PowerMenu {}' \
    'function refreshState' \
    'function updateWallpaper' \
    'KovaState.stateRevision += 1' \
    'packsSparseDirs'; do
    grep -Fq "$needle" shell/shell.qml \
        || fail "shell.qml missing new state wiring: $needle"
done
grep -Fq 'function onStateRevisionChanged()' shell/modules/Settings.qml \
    || fail "Settings must react to KovaState.stateRevision changes"
grep -Fq 'KovaState.powerMenuOpen' shell/modules/Bar.qml \
    || fail "Bar must trigger the overlay power menu"
grep -Fq 'property bool powerMenuOpen: false' shell/core/State.qml \
    || fail "State.qml must track powerMenuOpen"
for needle in \
    'sessionProc.command = ["kova-session", arg]' \
    'CONFIRM' \
    'Escape' \
    'requestActivate()' \
    '"kova-session", "lock"'; do
    grep -Fq "$needle" shell/modules/PowerMenu.qml \
        || fail "PowerMenu missing required behavior: $needle"
done
for needle in \
    'kova-theme' \
    'kova-wall' \
    'kova-apply' \
    'softwareRenderProc.command' \
    'THEME & LOCKSCREEN' \
    'syncDraftsFromState' \
    'lock.show_clock' \
    'accent-from-wall'; do
    grep -Fq "$needle" shell/modules/Settings.qml \
        || fail "Settings missing live control wiring: $needle"
done
if grep -Fq 'sh", "-c", "kova channel' shell/modules/Settings.qml \
    || grep -Fq 'sh", "-c", "kova profile' shell/modules/Settings.qml; then
    fail "Settings must not shell-interpolate channel/profile values"
fi
pass "theme, wallpaper, lock, and power primitives"

echo "[KOVA] Checking welcome hub, package bundles, and fastfetch identity..."
for asset in \
    bundles/starter.json \
    branding/kova-ascii.txt \
    iso/profile/airootfs/etc/skel/.config/fastfetch/config.jsonc \
    iso/profile/airootfs/usr/share/applications/kova-welcome.desktop \
    shell/modules/WelcomeSection.qml \
    scripts/kova-pkg scripts/kova-welcome-check scripts/kova-hello; do
    [ -s "$asset" ] || fail "missing welcome/fastfetch asset: $asset"
done
for helper in kova-pkg kova-welcome-check kova-hello; do
    [ -x "scripts/$helper" ] || fail "scripts/$helper must be executable"
done
jq -e '
    .version == 1 and
    (.bundles | length) == 3 and
    (all(.bundles[];
        (.id | type == "string") and
        (.name | type == "string") and
        (.summary | type == "string") and
        (.pacman | type == "array") and
        (.flatpak | type == "array") and
        (.aur_optional | type == "array"))) and
    ([.bundles[].id] | sort) == ["dev-systems", "media-rice", "vm-guest"]
' bundles/starter.json >/dev/null \
    || fail "bundles/starter.json must define dev-systems, media-rice, and vm-guest"
jq -e '
    .logo.type == "file" and
    .logo.source == "/usr/share/kova/branding/fastfetch/kova.txt" and
    .display.color.keys == "#A3E635" and
    .display.color.title == "#A3E635" and
    (.modules | type == "array" and length > 0) and
    (any(.modules[]; type == "object" and .type == "os")) and
    (any(.modules[]; type == "object" and .type == "shell"))
' iso/profile/airootfs/etc/skel/.config/fastfetch/config.jsonc >/dev/null \
    || fail "fastfetch default config must use the KOVA logo and token colors"
grep -Fq '[[ -o login ]]' iso/profile/airootfs/etc/skel/.zshrc \
    && grep -Fq 'fastfetch' iso/profile/airootfs/etc/skel/.zshrc \
    || fail ".zshrc must launch KOVA fastfetch only for login shells"
if grep -Fq 'fastfetch --logo none' iso/profile/airootfs/etc/skel/.zshrc; then
    fail ".zshrc must not hide the KOVA fastfetch logo"
fi
grep -Fq 'copy_template "skel/.config/fastfetch/config.jsonc"' \
    scripts/kova-stage-config.sh \
    || fail "stage-config must ship the fastfetch config template"
grep -Fq '"skel/.config/fastfetch/config.jsonc"' scripts/kova-system-sync.sh \
    || fail "system-sync must manage the fastfetch config template"
grep -Fq 'install -Dm644 "$REPO_DIR/bundles/starter.json" "$AIROOT/usr/share/kova/bundles/starter.json"' \
    scripts/build-iso.sh \
    || fail "build-iso must stage the starter bundle manifest"
grep -Fq 'install -Dm644 "$REPO_DIR/bundles/starter.json" "$ROOT/usr/share/kova/bundles/starter.json"' \
    scripts/build-update.sh \
    || fail "build-update must stage the starter bundle manifest"
grep -Fq 'install -Dm644 "$_source_dir/bundles/starter.json"' packaging/PKGBUILD \
    || fail "PKGBUILD must install the starter bundle manifest"
for needle in \
    'WelcomeSection {' \
    'function onWelcomeRevisionChanged()' \
    'kova-welcome-check", "--mark-shown"'; do
    grep -Fq "$needle" shell/modules/Settings.qml \
        || fail "Settings missing welcome wiring: $needle"
done
for needle in \
    'property bool welcomeEligible: false' \
    'function requestWelcome()' \
    'if (locked)'; do
    grep -Fq "$needle" shell/core/State.qml \
        || fail "State.qml missing welcome wiring: $needle"
done
for needle in \
    'function openWelcome(): void' \
    'KovaState.requestWelcome()' \
    'command: ["kova-welcome-check"]'; do
    grep -Fq "$needle" shell/shell.qml \
        || fail "shell.qml missing welcome wiring: $needle"
done
grep -Fq 'KovaState.welcomeEligible' shell/modules/Bar.qml \
    && grep -Fq 'KovaState.requestWelcome()' shell/modules/Bar.qml \
    || fail "Bar must show a gated welcome chip that opens the welcome section"
grep -Fq 'KovaState.requestWelcome()' shell/modules/Settings.qml \
    || fail "Settings must provide a welcome shortcut"
grep -Fq 'KOVA Welcome' shell/modules/Launcher.qml \
    && grep -Fq 'kova-hello' shell/modules/Launcher.qml \
    || fail "Launcher must expose the KOVA Welcome entry"
for needle in \
    'kova-pkg' \
    'kova-welcome-check' \
    'function dryRunSelected()' \
    'function installSelected()' \
    'command = ["kova-welcome-check", "--complete"]'; do
    grep -Fq -- "$needle" shell/modules/WelcomeSection.qml \
        || fail "WelcomeSection missing behavior: $needle"
done

if ! (
    set -euo pipefail
    die() { printf 'welcome/bundle check failed: %s\n' "$*" >&2; exit 1; }

    W="$TMP/welcome"
    mkdir -p "$W/home" "$W/bin"
    export HOME="$W/home"
    export XDG_CONFIG_HOME="$HOME/.config"
    export XDG_STATE_HOME="$HOME/.local/state"
    export XDG_DATA_HOME="$HOME/.local/share"
    export PATH="$REPO_DIR/scripts:$W/bin:$PATH"
    export KOVA_NOW=1700000000
    WSTATE="$XDG_STATE_HOME/kova/welcome.state.json"

    # Gate rules: first run, cooldown, major/minor bump, force, dismiss/complete/disable.
    [ "$(kova-welcome-check)" = "SHOW" ] || die "first run must be eligible"
    kova-welcome-check --json | jq -e \
        --arg v "$VERSION" '.show == true and .reason == "first-run" and .version == $v' \
        >/dev/null || die "first-run JSON gate"
    kova-welcome-check --mark-shown
    jq -e --arg v "$VERSION" --argjson now 1700000000 \
        '.shown_count == 1 and .last_shown_at == $now and .last_seen_version == $v and
         .dismissed_permanently == false and .completed == false and .enabled == true' \
        "$WSTATE" >/dev/null || die "mark-shown state update"
    [ "$(KOVA_NOW=$((1700000000 + 20 * 86400)) kova-welcome-check)" = "HIDE" ] \
        || die "cooldown active before 21 days"
    [ "$(KOVA_NOW=$((1700000000 + 21 * 86400)) kova-welcome-check)" = "SHOW" ] \
        || die "cooldown elapsed should show"
    printf '0.1.3\n' > "$W/version"
    [ "$(KOVA_VERSION_FILE="$W/version" KOVA_NOW=1700000001 kova-welcome-check)" = "HIDE" ] \
        || die "patch bump must not trigger welcome"
    [ "$(KOVA_VERSION_FILE="$W/version" KOVA_NOW=1700000001 kova-welcome-check --force)" = "SHOW" ] \
        || die "force must bypass gating"
    printf '0.2.0\n' > "$W/version"
    [ "$(KOVA_VERSION_FILE="$W/version" KOVA_NOW=1700000001 kova-welcome-check)" = "SHOW" ] \
        || die "minor version bump should show"
    kova-welcome-check --dismiss
    jq -e '.dismissed_permanently == true' "$WSTATE" >/dev/null \
        || die "dismiss state update"
    [ "$(KOVA_VERSION_FILE="$W/version" KOVA_NOW=$((1700000000 + 999999)) kova-welcome-check --force)" = "HIDE" ] \
        || die "dismissed welcome must hide forever"
    jq '.dismissed_permanently = false | .completed = true' "$WSTATE" > "$WSTATE.tmp"
    mv "$WSTATE.tmp" "$WSTATE"
    [ "$(KOVA_VERSION_FILE="$W/version" KOVA_NOW=$((1700000000 + 999999)) kova-welcome-check --force)" = "HIDE" ] \
        || die "completed welcome must hide forever"
    jq '.completed = false | .enabled = false' "$WSTATE" > "$WSTATE.tmp"
    mv "$WSTATE.tmp" "$WSTATE"
    [ "$(kova-welcome-check)" = "HIDE" ] || die "disabled welcome must hide"
    echo 'not-json' > "$WSTATE"
    [ "$(kova-welcome-check 2>/dev/null)" = "SHOW" ] \
        || die "invalid welcome state should reset to first-run"
    compgen -G "$WSTATE.bak.*" >/dev/null || die "invalid state must be backed up"
    kova-welcome-check --mark-shown

    # Bundle manifest validation, user overrides, and deterministic catalog.
    B="$W/bundles"
    mkdir -p "$B/system" "$XDG_CONFIG_HOME/kova/bundles"
    cp "$REPO_DIR/bundles/starter.json" "$B/system/starter.json"
    cat > "$XDG_CONFIG_HOME/kova/bundles/override.json" <<'EOF'
{"version":1,"bundles":[
 {"id":"dev-systems","name":"Custom Dev","summary":"override","pacman":["fish"],"flatpak":[],"aur_optional":[]},
 {"id":"extra","name":"Extra","summary":"extra","pacman":["neovim"],"flatpak":["org.gnome.Calculator"],"aur_optional":["vesktop"]}
]}
EOF
cat > "$XDG_CONFIG_HOME/kova/bundles/invalid.json" <<'EOF'
{"version":1,"bundles":[
 {"id":"bad-pkg","name":"Bad Package","pacman":["--evil"],"flatpak":[],"aur_optional":[]},
 {"id":"BadID","name":"Bad ID","pacman":["ok"],"flatpak":[],"aur_optional":[]}
]}
EOF
echo 'not json' > "$XDG_CONFIG_HOME/kova/bundles/broken.json"
export KOVA_BUNDLE_DIR="$B/system"
kova-pkg list --json > "$W/list.json" 2>/dev/null
jq -e '
    (.bundles | length) == 4 and
    ([.bundles[].id] | index("extra") != null) and
    ([.bundles[].id] | index("bad-pkg") == null) and
    ([.bundles[].id] | index("BadID") == null) and
    (.bundles[] | select(.id == "dev-systems") | .name == "Custom Dev" and .pacman == ["fish"])
' "$W/list.json" >/dev/null || die "bundle validation or user override failed"

    # Mock backends for planner tests. Keep the planner non-root for deterministic output.
    mkdir -p "$W/pkgbin"
    cat > "$W/pkgbin/id" <<'EOF'
#!/usr/bin/env bash
if [ "${1:-}" = "-u" ]; then printf '1000\n'; exit 0; fi
exec /usr/bin/id "$@"
EOF
    cat > "$W/pkgbin/pkexec" <<'EOF'
#!/usr/bin/env bash
printf 'pkexec %s\n' "$*" >> "$MOCK_LOG"
exit "${MOCK_PKEXEC_RC:-0}"
EOF
    cat > "$W/pkgbin/flatpak" <<'EOF'
#!/usr/bin/env bash
printf 'flatpak %s\n' "$*" >> "$MOCK_LOG"
if [ "${1:-}" = "remotes" ]; then printf 'flathub\n'; fi
exit "${MOCK_FLATPAK_RC:-0}"
EOF
    cat > "$W/pkgbin/paru" <<'EOF'
#!/usr/bin/env bash
printf 'paru %s\n' "$*" >> "$MOCK_LOG"
exit "${MOCK_PARU_RC:-0}"
EOF
    cat > "$W/pkgbin/yay" <<'EOF'
#!/usr/bin/env bash
printf 'yay %s\n' "$*" >> "$MOCK_LOG"
exit 0
EOF
    chmod +x "$W/pkgbin/"*
    export MOCK_LOG="$W/pkg-mock.log"
    : > "$MOCK_LOG"

    PATH="$W/pkgbin:$PATH" kova-pkg preview extra > "$W/preview.out"
    grep -Fq 'pacman: neovim' "$W/preview.out" || die "preview pacman list"
    grep -Fq 'flatpak: org.gnome.Calculator' "$W/preview.out" || die "preview flatpak list"
    grep -Fq 'aur_optional: vesktop' "$W/preview.out" || die "preview AUR list"
    grep -Fq 'backends: flatpak=available aur_helper=paru' "$W/preview.out" \
        || die "preview backend detection"
    [ ! -s "$MOCK_LOG" ] || die "preview must not invoke package backends"

    PATH="$W/pkgbin:$PATH" kova-pkg install --dry-run dev-systems extra > "$W/dry.out"
    grep -Fq 'pkexec /usr/bin/pacman -S --needed --noconfirm -- fish neovim' "$W/dry.out" \
        || die "dry-run pacman plan"
    grep -Fq 'flatpak install --user --assumeyes org.gnome.Calculator' "$W/dry.out" \
        || die "dry-run flatpak plan"
    grep -Fq 'skipped (requires --with-aur from a terminal): vesktop' "$W/dry.out" \
        || die "dry-run must skip optional AUR by default"
    [ ! -s "$MOCK_LOG" ] || die "dry-run must not invoke package backends"

    PATH="$W/pkgbin:$PATH" kova-pkg install --dry-run --with-aur extra > "$W/dry-aur.out"
    grep -Fq 'paru -S --needed -- vesktop' "$W/dry-aur.out" \
        || die "dry-run opt-in AUR plan"
    [ ! -s "$MOCK_LOG" ] || die "dry-run --with-aur must not invoke backends"

    : > "$MOCK_LOG"
    env -u DISPLAY -u WAYLAND_DISPLAY PATH="$W/pkgbin:$PATH" \
        kova-pkg install dev-systems extra > "$W/install.out"
    grep -Fq 'pkexec /usr/bin/pacman -S --needed --noconfirm -- fish neovim' "$MOCK_LOG" \
        || die "install must use pkexec pacman with argv separator"
    grep -Fq 'flatpak install --user --assumeyes org.gnome.Calculator' "$MOCK_LOG" \
        || die "install must use user flatpak"
    if grep -Fq 'paru -S' "$MOCK_LOG"; then
        die "default install must not invoke AUR helpers"
    fi
    grep -Fq 'Skipping optional AUR packages' "$W/install.out" \
        || die "default install must report skipped AUR packages"

    : > "$MOCK_LOG"
    env -u DISPLAY -u WAYLAND_DISPLAY PATH="$W/pkgbin:$PATH" \
        kova-pkg install --with-aur extra > "$W/install-aur.out"
    grep -Fq 'paru -S --needed -- vesktop' "$MOCK_LOG" \
        || die "opt-in AUR install must invoke the helper as the user"

    # Missing optional backends degrade cleanly and never hang.
    mkdir -p "$W/minbin"
    for tool in bash env jq find sort tr dirname mktemp mv mkdir cat; do
        ln -s "$(command -v "$tool")" "$W/minbin/$tool"
    done
    cp "$W/pkgbin/id" "$W/minbin/id"
    chmod +x "$W/minbin/id"
    PATH="$REPO_DIR/scripts:$W/minbin" KOVA_BUNDLE_DIR="$B/system" \
        XDG_CONFIG_HOME="$XDG_CONFIG_HOME" kova-pkg preview extra > "$W/min-preview.out"
    grep -Fq 'backends: flatpak=unavailable aur_helper=none' "$W/min-preview.out" \
        || die "missing backends must be reported unavailable"
    PATH="$REPO_DIR/scripts:$W/minbin" KOVA_BUNDLE_DIR="$B/system" \
        XDG_CONFIG_HOME="$XDG_CONFIG_HOME" kova-pkg install --dry-run --with-aur extra \
        > "$W/min-dry.out"
    grep -Fq 'flatpak: skipped (flatpak not installed)' "$W/min-dry.out" \
        || die "missing flatpak must be skipped cleanly"
    grep -Fq 'aur_optional: skipped (paru/yay not found)' "$W/min-dry.out" \
        || die "missing AUR helper must be skipped cleanly"
    if PATH="$REPO_DIR/scripts:$W/minbin" KOVA_BUNDLE_DIR="$B/system" \
        XDG_CONFIG_HOME="$XDG_CONFIG_HOME" kova-pkg preview nope >/dev/null 2>&1; then
        die "unknown bundle must fail"
    fi
    if PATH="$REPO_DIR/scripts:$W/minbin" KOVA_BUNDLE_DIR="$B/system" \
        XDG_CONFIG_HOME="$XDG_CONFIG_HOME" kova-pkg install --bogus extra >/dev/null 2>&1; then
        die "unknown install option must fail"
    fi
    if PATH="$REPO_DIR/scripts:$W/minbin" KOVA_BUNDLE_DIR="$B/system" \
        XDG_CONFIG_HOME="$XDG_CONFIG_HOME" kova-pkg install extra \
        >"$W/no-pkexec.out" 2>"$W/no-pkexec.err"; then
        die "install without pkexec must fail cleanly"
    fi
    grep -Eq 'pkexec not found|pacman not found' "$W/no-pkexec.err" \
        || die "missing pkexec must explain the fallback"

    # Doctor validates welcome state and bundle manifests without failing fatally.
    env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE -u NIRI_SOCKET \
        KOVA_BUNDLE_DIR="$B/system" XDG_CONFIG_HOME="$XDG_CONFIG_HOME" \
        kova-doctor --json > "$W/doctor.json"
    jq -e '.checks[] | select(.name == "welcome.state.json") | .status == "pass"' \
        "$W/doctor.json" >/dev/null || die "doctor welcome state check"
    jq -e '.checks[] | select(.name == "Bundle manifests") |
           .status == "pass" and (.detail | contains("bundle(s)"))' \
        "$W/doctor.json" >/dev/null || die "doctor bundle manifest check"

    # kova-hello prefers IPC and degrades to a plain-text fallback.
    mkdir -p "$W/qbin"
    cp "$W/pkgbin/id" "$W/qbin/id"
    cat > "$W/qbin/qs" <<'EOF'
#!/usr/bin/env bash
printf 'qs %s\n' "$*" >> "$MOCK_LOG"
exit "${MOCK_QS_RC:-0}"
EOF
    chmod +x "$W/qbin/qs" "$W/qbin/id"
    : > "$MOCK_LOG"
    PATH="$W/qbin:$PATH" kova-hello
    grep -Fq 'qs -p /usr/share/kova/shell ipc call kova openWelcome' "$MOCK_LOG" \
        || die "kova-hello IPC command"
    : > "$MOCK_LOG"
    MOCK_QS_RC=1 PATH="$W/qbin:$PATH" kova-hello </dev/null > "$W/hello-fallback.out"
    grep -Fq 'kova-pkg' "$W/hello-fallback.out" \
        || die "kova-hello fallback cheatsheet"
); then
    fail "welcome hub, bundle planner, or fastfetch tests failed"
fi
pass "welcome hub, package bundles, and fastfetch identity"

echo "[KOVA] Checking config schemas with kova-config-validator..."
if [ -f "$REPO_DIR/kova-config-validator/target/release/kova-config-validator" ]; then
    "$REPO_DIR/kova-config-validator/target/release/kova-config-validator" --config "$REPO_DIR/compositor/hyprland.lua" --schema hyprland \
        || fail "hyprland.lua failed schema validation"
    "$REPO_DIR/kova-config-validator/target/release/kova-config-validator" --config "$REPO_DIR/iso/profile/airootfs/etc/skel/.zshrc" --schema zsh \
        || fail ".zshrc failed schema validation"
    pass "config schema validation"
else
    echo "  (skipped config schema validator: binary not built)"
fi

echo "[KOVA] Checking working tree whitespace..."
if command -v git >/dev/null 2>&1 \
    && git -C "$REPO_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    git -C "$REPO_DIR" diff --check
    pass "git diff --check"
else
    echo "  (skipped git diff --check: source archive is not a Git checkout)"
fi

echo "[KOVA] All local checks passed (v$VERSION)."
