#!/usr/bin/env bash
# KOVA Linux installer — guided, destructive, UEFI + BIOS via GRUB.
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    if command -v sudo >/dev/null 2>&1; then
        exec sudo -- "$0" "$@"
    fi
    echo "kova-install: must be run as root" >&2
    exit 1
fi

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

for cmd in pacstrap genfstab arch-chroot sgdisk partprobe mkfs.vfat \
           mkfs.ext4 lsblk mountpoint blkid ip getent; do
    need_cmd "$cmd"
done

PKG_FILE="/usr/share/kova/packages-installed.txt"
[ -f "$PKG_FILE" ] || die "missing $PKG_FILE"
[ -x /usr/local/bin/kova-postinstall ] \
    || die "missing /usr/local/bin/kova-postinstall"

# Preflight: the installer needs a default route and working package metadata.
if ! ip route show default 2>/dev/null | grep -q .; then
    die "no default network route; connect to Wi-Fi or Ethernet first"
fi
if ! getent hosts archlinux.org >/dev/null 2>&1; then
    warn "DNS lookup for archlinux.org failed; package download may fail"
fi
if ! command -v pacman >/dev/null 2>&1; then
    die "pacman is not available"
fi

FIRMWARE_MODE="BIOS"
[ -d /sys/firmware/efi ] && FIRMWARE_MODE="UEFI"
MEM_TOTAL_MIB="$(awk '/^MemTotal:/ {print int($2 / 1024)}' /proc/meminfo 2>/dev/null || echo 0)"
if [ "${MEM_TOTAL_MIB:-0}" -gt 0 ] && [ "$MEM_TOTAL_MIB" -lt 1536 ]; then
    warn "only ${MEM_TOTAL_MIB} MiB RAM detected; package installation may be slow"
fi

printf '\n\033[1;32mKOVA LINUX INSTALLER\033[0m\n\n'
say "Preflight: ${FIRMWARE_MODE} firmware, ${MEM_TOTAL_MIB} MiB RAM, network route present."
warn "This will ERASE the selected disk completely."
warn "Windows dual-boot and encryption are not supported by this alpha installer."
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
partprobe "$DISK" || true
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

say "Installing packages (this takes a few minutes)..."
mapfile -t PKGS < <(grep -vE '^[[:space:]]*(#|$)' "$PKG_FILE")
pacstrap -K /mnt "${PKGS[@]}"
[ -x /mnt/usr/bin/grub-install ] || die "grub was not installed into the target"

say "Generating fstab..."
genfstab -U /mnt >> /mnt/etc/fstab

say "Setting timezone, locale, keymap, and hostname..."
read -rp "Timezone [UTC]: " TIMEZONE
TIMEZONE="${TIMEZONE:-UTC}"
[ -f "/usr/share/zoneinfo/$TIMEZONE" ] || die "unknown timezone: $TIMEZONE"
arch-chroot /mnt ln -sf "/usr/share/zoneinfo/$TIMEZONE" /etc/localtime
arch-chroot /mnt hwclock --systohc 2>/dev/null || warn "hwclock failed (ok in VMs)"

read -rp "Locale [en_US.UTF-8]: " LOCALE
LOCALE="${LOCALE:-en_US.UTF-8}"
if grep -q "^#${LOCALE} UTF-8$" /mnt/etc/locale.gen; then
    sed -i "s/^#${LOCALE} UTF-8$/${LOCALE} UTF-8/" /mnt/etc/locale.gen
elif ! grep -q "^${LOCALE} UTF-8$" /mnt/etc/locale.gen; then
    die "locale not listed in /mnt/etc/locale.gen: $LOCALE"
fi
printf 'LANG=%s\n' "$LOCALE" > /mnt/etc/locale.conf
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
arch-chroot /mnt passwd "$USERNAME"
arch-chroot /mnt runuser -u "$USERNAME" -- xdg-user-dirs-update \
    >/dev/null 2>&1 || warn "xdg-user-dirs-update skipped"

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

if [ -x /mnt/usr/bin/paccache ]; then
    arch-chroot /mnt paccache -rk1 >/dev/null 2>&1 \
        || warn "package cache cleanup skipped"
fi

mkdir -p /mnt/var/log
install -m 644 "$LOG_FILE" /mnt/var/log/kova-install.log
sync
umount -R /mnt
say "KOVA is installed on $DISK."
printf 'Log saved to /var/log/kova-install.log.\n'
printf 'Remove the installation media and reboot into KOVA.\n'
