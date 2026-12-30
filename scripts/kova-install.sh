#!/usr/bin/env bash
# KOVA Linux installer — guided, destructive, UEFI + BIOS via GRUB.
# Default mode clones the live KOVA root offline (no package downloads).
# Set KOVA_INSTALL_MODE=network or pass --network to use pacstrap instead.

locale_canonical_line() {
    local locale_file="$1" want="$2"
    awk -v want="$want" '
        {
            line = $0
            sub(/^[[:space:]]*#?[[:space:]]*/, "", line)
            sub(/[[:space:]]*$/, "", line)
            n = split(line, f, /[[:space:]]+/)
            if (n >= 2 && tolower(f[1]) == tolower(want)) {
                print f[1] " " f[2]
                exit
            }
        }
    ' "$locale_file"
}

supported_locale_line() {
    local want="$1"
    local supported_file="${KOVA_I18N_SUPPORTED:-/usr/share/i18n/SUPPORTED}"
    [ -f "$supported_file" ] || return 1
    locale_canonical_line "$supported_file" "$want"
}

enable_target_locale() {
    local locale_file="$1" want="$2" canonical tmp present=0
    want="${want//[[:space:]]/}"
    [ -f "$locale_file" ] || return 1
    # Arch's locale.gen lines can carry trailing whitespace; normalize it so
    # exact matching/uncommenting is reliable on every mirror.
    sed -i 's/[[:space:]]*$//' "$locale_file"
    canonical="$(locale_canonical_line "$locale_file" "$want")"
    if [ -n "$canonical" ]; then
        present=1
    else
        # Some minimal targets do not list every supported locale. Append the
        # canonical entry when /usr/share/i18n/SUPPORTED knows the locale.
        canonical="$(supported_locale_line "$want")"
        [ -n "$canonical" ] || return 1
    fi
    tmp="${locale_file}.kova.tmp"
    awk -v want="$want" '
        BEGIN { done = 0 }
        {
            raw = $0
            line = raw
            sub(/^[[:space:]]*#?[[:space:]]*/, "", line)
            sub(/[[:space:]]*$/, "", line)
            n = split(line, f, /[[:space:]]+/)
            if (n >= 2 && tolower(f[1]) == tolower(want)) {
                if (!done) {
                    print f[1] " " f[2]
                    done = 1
                }
                next
            }
            print raw
        }
    ' "$locale_file" > "$tmp"
    if [ "$present" -eq 0 ]; then
        printf '%s\n' "$canonical" >> "$tmp"
    fi
    chmod 644 "$tmp"
    mv "$tmp" "$locale_file"
    printf '%s\n' "$canonical"
}

# Allow scripts/check.sh to source the locale helpers without running main.
if [ "${BASH_SOURCE[0]}" != "$0" ]; then
    return 0
fi

set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    if command -v sudo >/dev/null 2>&1; then
        if [ -n "${KOVA_INSTALL_MODE:-}" ]; then
            exec sudo env KOVA_INSTALL_MODE="$KOVA_INSTALL_MODE" "$0" "$@"
        fi
        exec sudo "$0" "$@"
    fi
    echo "kova-install: must be run as root" >&2
    exit 1
fi

INSTALL_MODE="${KOVA_INSTALL_MODE:-local}"
if [ "${1:-}" = "--network" ]; then
    INSTALL_MODE="network"
    shift
fi
case "$INSTALL_MODE" in
    local|network) ;;
    *)
        echo "kova-install: unknown install mode '$INSTALL_MODE' (use local or network)" >&2
        exit 1
        ;;
esac

LOG_FILE="$(mktemp "/tmp/kova-install-$(date +%Y%m%d-%H%M%S).XXXXXX.log")"
# Mirror all installer output to a log that is copied into the target system.
exec > >(tee -a "$LOG_FILE") 2>&1

say() { printf '\033[1;32m::\033[0m \033[1m%s\033[0m\n' "$*"; }
warn() { printf '\033[1;33mwarning:\033[0m %s\n' "$*"; }
die() { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

cleanup() {
    local rc=$?
    set +e
    if mountpoint -q /mnt/boot 2>/dev/null; then
        umount /mnt/boot
    fi
    if mountpoint -q /mnt 2>/dev/null; then
        umount -R /mnt
    fi
    if [ "$rc" -ne 0 ]; then
        printf '\033[1;31mInstallation failed (exit %s).\033[0m Log: %s\n' \
            "$rc" "$LOG_FILE" >&2
    fi
    return "$rc"
}
trap cleanup EXIT

need_cmd() {
    command -v "$1" >/dev/null 2>&1 || die "required command is missing: $1"
}

for cmd in pacman genfstab arch-chroot sgdisk partx mkfs.vfat \
           mkfs.ext4 lsblk mountpoint blkid ip getent; do
    need_cmd "$cmd"
done

PKG_FILE="/usr/share/kova/packages-installed.txt"
[ -f "$PKG_FILE" ] || die "missing $PKG_FILE"
[ -x /usr/local/bin/kova-postinstall ] \
    || die "missing /usr/local/bin/kova-postinstall"

if [ "$INSTALL_MODE" = "network" ]; then
    need_cmd pacstrap
    # Network mode needs a working route and package metadata.
    if ! ip route show default 2>/dev/null | grep -q .; then
        die "no default network route; connect to Wi-Fi or Ethernet first"
    fi
    if ! getent hosts archlinux.org >/dev/null 2>&1; then
        warn "DNS lookup for archlinux.org failed; package download may fail"
    fi
else
    need_cmd rsync
    [ -d /usr/share/kova/shell ] || die "live KOVA shell is missing; use --network"
fi

FIRMWARE_MODE="BIOS"
[ -d /sys/firmware/efi ] && FIRMWARE_MODE="UEFI"
MEM_TOTAL_MIB="$(awk '/^MemTotal:/ {print int($2 / 1024)}' /proc/meminfo 2>/dev/null || echo 0)"
if [ "${MEM_TOTAL_MIB:-0}" -gt 0 ] && [ "$MEM_TOTAL_MIB" -lt 1536 ]; then
    warn "only ${MEM_TOTAL_MIB} MiB RAM detected; installation may be slow"
fi

printf '\n\033[1;32mKOVA LINUX INSTALLER\033[0m\n\n'
say "Preflight: ${FIRMWARE_MODE} firmware, ${MEM_TOTAL_MIB} MiB RAM, ${INSTALL_MODE} install."
warn "This will ERASE the selected disk completely."
warn "Windows dual-boot and encryption are not supported by this installer."
echo

say "Available disks:"
lsblk -dpno NAME,SIZE,MODEL,TRAN | sed 's/^/  /'
echo

read -rp "Target disk (e.g. /dev/vda or /dev/nvme0n1): " DISK
[ -b "$DISK" ] || die "$DISK is not a block device"

if lsblk -nr -o MOUNTPOINT "$DISK" | grep -q '[^ ]'; then
    die "$DISK has mounted partitions; unmount them first"
fi

DISK_BYTES="$(lsblk -bdno SIZE "$DISK" 2>/dev/null | head -n 1)"
if [ -n "$DISK_BYTES" ] && [ "$DISK_BYTES" -lt $((8 * 1024 * 1024 * 1024)) ]; then
    die "$DISK is smaller than 8 GiB; KOVA needs at least 8 GiB"
fi

read -rp "Type YES to erase $DISK and continue: " CONFIRM
[ "$CONFIRM" = "YES" ] || die "aborted"

say "Partitioning $DISK..."
sgdisk --zap-all "$DISK"
sgdisk --clear \
    --new=1:0:+1M --typecode=1:EF02 \
    --new=2:0:+512M --typecode=2:EF00 \
    --new=3:0:0 --typecode=3:8300 \
    "$DISK"
partx -u "$DISK" || true
command -v udevadm >/dev/null 2>&1 && udevadm settle || sleep 2

mapfile -t PARTS < <(lsblk -nr -o PATH,TYPE "$DISK" | awk '$2 == "part" {print $1}')
[ "${#PARTS[@]}" -eq 3 ] || die "could not locate the three new partitions"
P1="${PARTS[0]}"
P2="${PARTS[1]}"
P3="${PARTS[2]}"

say "Formatting ${P2} (ESP) and ${P3} (root)..."
mkfs.vfat -F32 -n KOVA_ESP "$P2"
mkfs.ext4 -F -L KOVA "$P3"

mkdir -p /mnt
mount "$P3" /mnt
mkdir -p /mnt/boot
mount "$P2" /mnt/boot

install_local_root() {
    say "Copying the KOVA live system to $DISK (offline install, no downloads)..."
    rsync -aHAX --numeric-ids --one-file-system \
        --exclude=/proc --exclude=/sys --exclude=/dev --exclude=/run \
        --exclude=/tmp --exclude=/mnt --exclude=/media --exclude=/lost+found \
        --exclude=/boot --exclude=/home --exclude=/root \
        --exclude=/usr/share/kova/local \
        --exclude=/etc/machine-id \
        --exclude=/etc/sudoers.d/90-kova-live \
        --exclude=/etc/skel/.zprofile \
        --exclude=/etc/systemd/system/getty@tty1.service.d \
        --exclude=/etc/systemd/system/pacman-init.service \
        --exclude=/etc/systemd/system/etc-pacman.d-gnupg.mount \
        --exclude=/etc/systemd/system/multi-user.target.wants/pacman-init.service \
        --exclude=/etc/systemd/system/plymouth-quit.service \
        --exclude=/etc/systemd/system/plymouth-quit-wait.service \
        --exclude=/etc/pacman.d/hooks \
        --exclude=/etc/pacman.d/gnupg \
        --exclude=/etc/mkinitcpio.conf.d/archiso.conf \
        --exclude=/etc/systemd/journald.conf.d/volatile-storage.conf \
        --exclude=/etc/systemd/logind.conf.d/do-not-suspend.conf \
        --exclude=/etc/systemd/resolved.conf.d/archiso.conf \
        --exclude=/var/cache --exclude=/var/log --exclude=/var/tmp \
        --exclude=/var/lib/bluetooth \
        --exclude=/var/lib/systemd/random-seed \
        --exclude=/var/lib/systemd/credential.secret \
        / /mnt/

    mkdir -p \
        /mnt/dev /mnt/proc /mnt/sys /mnt/run /mnt/tmp /mnt/home /mnt/root \
        /mnt/mnt /mnt/media /mnt/var/tmp /mnt/var/log \
        /mnt/var/cache/pacman/pkg /mnt/var/lib/bluetooth \
        /mnt/var/lib/systemd/timers /mnt/etc/sudoers.d
    chmod 1777 /mnt/tmp /mnt/var/tmp
    chmod 700 /mnt/root /mnt/var/lib/bluetooth
    chmod 755 /mnt/home

    mkdir -p /mnt/etc/pacman.d/hooks
    rm -rf /mnt/etc/systemd/system/getty@tty1.service.d
    rm -f \
        /mnt/etc/systemd/system/pacman-init.service \
        /mnt/etc/systemd/system/etc-pacman.d-gnupg.mount \
        /mnt/etc/systemd/system/multi-user.target.wants/pacman-init.service \
        /mnt/etc/systemd/system/plymouth-quit.service \
        /mnt/etc/systemd/system/plymouth-quit-wait.service \
        /mnt/etc/sudoers.d/90-kova-live \
        /mnt/etc/skel/.zprofile \
        /mnt/etc/mkinitcpio.conf.d/archiso.conf \
        /mnt/var/lib/dbus/machine-id

    local target_pkgs=""
    target_pkgs="$(arch-chroot /mnt pacman -Qq)" \
        || die "could not read the installed package database"
    declare -A TARGET_HAS=()
    while IFS= read -r pkg; do
        [ -n "$pkg" ] && TARGET_HAS["$pkg"]=1
    done <<< "$target_pkgs"

    say "Removing live-only packages from the target..."
    local -a remove_pkgs=()
    for pkg in arch-install-scripts mkinitcpio-archiso syslinux rsync; do
        if [ -n "${TARGET_HAS[$pkg]+x}" ]; then
            remove_pkgs+=("$pkg")
        fi
    done
    if [ "${#remove_pkgs[@]}" -gt 0 ]; then
        # Removing mkinitcpio-archiso triggers 90-mkinitcpio-install.hook,
        # which would run `mkinitcpio -P` before the target kernel is copied
        # to /boot. The installer builds the initramfs later with the final
        # Plymouth configuration, so disable only this hook for the pinned
        # live-only removal transaction and restore it immediately afterwards.
        local mkinitcpio_hook="/mnt/usr/share/libalpm/hooks/90-mkinitcpio-install.hook"
        local mkinitcpio_hook_backup="${mkinitcpio_hook}.kova-disabled"
        local archiso_conf="/mnt/etc/mkinitcpio.conf.d/archiso.conf"
        local remove_log="/tmp/kova-remove-live-pkgs.$$.log"
        local remove_rc=0
        # Restore a backup left by an interrupted previous run first.
        if [ -e "$mkinitcpio_hook_backup" ] || [ -L "$mkinitcpio_hook_backup" ]; then
            mv -f "$mkinitcpio_hook_backup" "$mkinitcpio_hook"
        fi
        if [ -e "$mkinitcpio_hook" ] || [ -L "$mkinitcpio_hook" ]; then
            mv -f "$mkinitcpio_hook" "$mkinitcpio_hook_backup"
        fi
        # The live-only archiso config was excluded by rsync. Provide a
        # temporary placeholder so mkinitcpio-archiso's removal hooks never
        # fail on a missing file, then remove it immediately after pacman.
        rm -f "$archiso_conf"
        if [ -n "${TARGET_HAS[mkinitcpio-archiso]+x}" ]; then
            mkdir -p /mnt/etc/mkinitcpio.conf.d
            : > "$archiso_conf"
        fi
        arch-chroot /mnt pacman -Rns --noconfirm "${remove_pkgs[@]}" >"$remove_log" 2>&1 \
            || remove_rc=$?
        rm -f "$archiso_conf"
        if [ -e "$mkinitcpio_hook_backup" ] || [ -L "$mkinitcpio_hook_backup" ]; then
            mv -f "$mkinitcpio_hook_backup" "$mkinitcpio_hook" || remove_rc=1
        fi
        if [ "$remove_rc" -ne 0 ]; then
            [ ! -f "$remove_log" ] || cat "$remove_log" >&2
            rm -f "$remove_log"
            die "could not remove live-only packages: ${remove_pkgs[*]}"
        fi
        rm -f "$remove_log"
        for pkg in "${remove_pkgs[@]}"; do
            unset "TARGET_HAS[$pkg]"
        done
    fi

    say "Verifying the offline target matches the installed package list..."
    missing=()
    while IFS= read -r pkg; do
        if [ -z "${TARGET_HAS[$pkg]+x}" ]; then
            missing+=("$pkg")
        fi
    done < <(grep -vE '^[[:space:]]*(#|$)' "$PKG_FILE")
    if [ "${#missing[@]}" -gt 0 ]; then
        die "offline install is missing required packages: ${missing[*]}"
    fi
    [ -x /mnt/usr/bin/grub-install ] || die "grub was not included in the offline target"

    say "Resetting target accounts and machine identity..."
    if arch-chroot /mnt id kova >/dev/null 2>&1; then
        arch-chroot /mnt userdel -f kova >/dev/null 2>&1 \
            || warn "could not remove live user kova"
    fi
    if arch-chroot /mnt getent group kova >/dev/null 2>&1; then
        arch-chroot /mnt groupdel kova >/dev/null 2>&1 \
            || warn "could not remove live group kova"
    fi
    arch-chroot /mnt passwd -l root >/dev/null 2>&1 \
        || warn "could not lock the root password"
    rm -f /mnt/etc/machine-id
    if ! arch-chroot /mnt systemd-machine-id-setup >/dev/null 2>&1; then
        : > /mnt/etc/machine-id
    fi
    mkdir -p /mnt/var/lib/dbus
    rm -f /mnt/var/lib/dbus/machine-id
    ln -s /etc/machine-id /mnt/var/lib/dbus/machine-id
    if ! arch-chroot /mnt pacman-key --init >/dev/null 2>&1; then
        warn "pacman-key --init failed; run it after first boot"
    fi
    if ! arch-chroot /mnt pacman-key --populate archlinux >/dev/null 2>&1; then
        warn "pacman-key --populate failed; run it after first boot"
    fi

    say "Copying the kernel image from the live system..."
    local kernel_src=""
    if [ -f /boot/vmlinuz-linux ]; then
        kernel_src="/boot/vmlinuz-linux"
    else
        kernel_src="$(find /usr/lib/modules -maxdepth 2 -name vmlinuz -type f 2>/dev/null | head -n 1 || true)"
    fi
    [ -n "$kernel_src" ] || die "could not locate the live kernel image"
    cp -f "$kernel_src" /mnt/boot/vmlinuz-linux
    for img in /boot/*ucode*.img; do
        if [ -f "$img" ]; then
            cp -f "$img" /mnt/boot/
        fi
    done
}

install_network_root() {
    say "Downloading and installing packages from Arch repositories..."
    mapfile -t PKGS < <(grep -vE '^[[:space:]]*(#|$)' "$PKG_FILE")
    local -a OFFICIAL_PKGS=()
    local has_kova_packages=0
    for pkg in "${PKGS[@]}"; do
        case "$pkg" in
            kova-system|kova-cli|kova-desktop|termwall)
                has_kova_packages=1
                ;;
            *)
                OFFICIAL_PKGS+=("$pkg")
                ;;
        esac
    done
    pacstrap -K /mnt "${OFFICIAL_PKGS[@]}"
    if [ "$has_kova_packages" -eq 1 ]; then
        say "Installing the embedded KOVA packages..."
        local -a local_pkgs=()
        mapfile -t local_pkgs < <(find /usr/share/kova/local -maxdepth 1 \
            \( -name 'kova-*.pkg.tar.zst' -o -name 'termwall-*.pkg.tar.zst' \) \
            -type f 2>/dev/null | sort)
        [ "${#local_pkgs[@]}" -gt 0 ] \
            || die "embedded KOVA packages are missing; rebuild the ISO"
        mkdir -p /mnt/var/cache/kova/local
        local -a target_archives=()
        for local_pkg in "${local_pkgs[@]}"; do
            cp "$local_pkg" /mnt/var/cache/kova/local/
            target_archives+=("/var/cache/kova/local/$(basename "$local_pkg")")
        done
        arch-chroot /mnt pacman -U --noconfirm "${target_archives[@]}"
        rm -rf /mnt/var/cache/kova/local
    fi
    [ -x /mnt/usr/bin/grub-install ] || die "grub was not installed into the target"
}

if [ "$INSTALL_MODE" = "local" ]; then
    install_local_root
else
    install_network_root
fi

say "Generating fstab..."
genfstab -U /mnt > /mnt/etc/fstab

say "Setting timezone, locale, keymap, and hostname..."
read -rp "Timezone [UTC]: " TIMEZONE
TIMEZONE="${TIMEZONE:-UTC}"
[ -f "/usr/share/zoneinfo/$TIMEZONE" ] || die "unknown timezone: $TIMEZONE"
arch-chroot /mnt ln -sf "/usr/share/zoneinfo/$TIMEZONE" /etc/localtime
arch-chroot /mnt hwclock --systohc 2>/dev/null || warn "hwclock failed (ok in VMs)"

read -rp "Locale [en_US.UTF-8]: " LOCALE
LOCALE="${LOCALE//[[:space:]]/}"
LOCALE="${LOCALE:-en_US.UTF-8}"
LOCALE_CANON="$(enable_target_locale /mnt/etc/locale.gen "$LOCALE")" \
    || die "locale not listed in /mnt/etc/locale.gen: $LOCALE"
printf 'LANG=%s\n' "$LOCALE_CANON" > /mnt/etc/locale.conf
arch-chroot /mnt locale-gen

read -rp "Console keymap [us]: " KEYMAP
KEYMAP="${KEYMAP:-us}"
if ! find /usr/share/kbd/keymaps -name "${KEYMAP}.map.gz" -print -quit \
        2>/dev/null | grep -q .; then
    die "unknown keymap: $KEYMAP"
fi
printf 'KEYMAP=%s\n' "$KEYMAP" > /mnt/etc/vconsole.conf

read -rp "Hostname [kova]: " HOSTNAME_VALUE
HOSTNAME_VALUE="${HOSTNAME_VALUE:-kova}"
if ! [[ "$HOSTNAME_VALUE" =~ ^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$ ]]; then
    die "invalid hostname: $HOSTNAME_VALUE"
fi

say "Applying KOVA desktop layer..."
KOVA_HOSTNAME="$HOSTNAME_VALUE" /usr/local/bin/kova-postinstall /mnt

say "Creating your user..."
while true; do
    read -rp "Username [kova]: " USERNAME
    USERNAME="${USERNAME:-kova}"
    if [[ "$USERNAME" =~ ^[a-z_][a-z0-9_-]*$ ]] \
        && ! grep -q "^${USERNAME}:" /mnt/etc/passwd; then
        break
    fi
    warn "invalid or existing username"
done

GROUPS="wheel"
for g in video audio input seat render storage bluetooth; do
    if grep -q "^${g}:" /mnt/etc/group; then
        GROUPS="${GROUPS},${g}"
    fi
done
arch-chroot /mnt useradd -m -G "$GROUPS" -s /bin/zsh "$USERNAME"
if ! arch-chroot /mnt id -nG "$USERNAME" | tr ' ' '\n' | grep -Fxq wheel; then
    arch-chroot /mnt usermod -aG wheel "$USERNAME" \
        || die "could not add $USERNAME to the wheel group"
fi
arch-chroot /mnt passwd "$USERNAME"
arch-chroot /mnt runuser -u "$USERNAME" -- xdg-user-dirs-update \
    >/dev/null 2>&1 || warn "xdg-user-dirs-update skipped"

# Grant wheel sudo through a drop-in; root remains locked.
install -d -m 0755 /mnt/etc/sudoers.d
printf '%%wheel ALL=(ALL:ALL) ALL\n' > /mnt/etc/sudoers.d/10-wheel
chown root:root /mnt/etc/sudoers.d/10-wheel
chmod 0440 /mnt/etc/sudoers.d/10-wheel
if ! grep -qE '^[[:space:]]*@includedir[[:space:]]+/etc/sudoers\.d' /mnt/etc/sudoers; then
    printf '\n@includedir /etc/sudoers.d\n' >> /mnt/etc/sudoers
fi
if [ -x /mnt/usr/bin/visudo ]; then
    arch-chroot /mnt visudo -cf /etc/sudoers >/dev/null \
        || die "generated sudoers configuration failed validation"
fi
sed -i 's/^# %wheel ALL=(ALL:ALL) ALL/%wheel ALL=(ALL:ALL) ALL/' /mnt/etc/sudoers

say "Installing the bootloader..."
if [ -d /sys/firmware/efi ]; then
    if ! arch-chroot /mnt grub-install --target=x86_64-efi \
        --efi-directory=/boot --bootloader-id=KOVA --recheck; then
        arch-chroot /mnt grub-install --target=x86_64-efi \
            --efi-directory=/boot --bootloader-id=KOVA --removable --recheck
    fi
    arch-chroot /mnt grub-install --target=x86_64-efi \
        --efi-directory=/boot --bootloader-id=KOVA --removable --recheck \
        >/dev/null 2>&1 || true
else
    arch-chroot /mnt grub-install --target=i386-pc --recheck "$DISK"
fi

arch-chroot /mnt mkinitcpio -P
arch-chroot /mnt grub-mkconfig -o /boot/grub/grub.cfg

say "Cleaning downloaded package caches..."
if [ -d /mnt/var/cache/pacman/pkg ]; then
    find /mnt/var/cache/pacman/pkg -mindepth 1 -maxdepth 1 \
        -exec rm -rf {} +
fi
rm -rf /mnt/var/cache/kova /mnt/var/cache/paccache /mnt/usr/share/kova/local

mkdir -p /mnt/var/log
install -m 644 "$LOG_FILE" /mnt/var/log/kova-install.log
sync
umount -R /mnt
say "KOVA is installed on $DISK."
printf 'Log saved to /var/log/kova-install.log.\n'
printf 'Remove the installation media and reboot into KOVA.\n'
