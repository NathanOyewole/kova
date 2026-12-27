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

say() { printf '\033[1;32m::\033[0m \033[1m%s\033[0m\n' "$*"; }
warn() { printf '\033[1;33mwarning:\033[0m %s\n' "$*"; }
die() { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

PKG_FILE="/usr/share/kova/packages-installed.txt"
[ -f "$PKG_FILE" ] || die "missing $PKG_FILE"
command -v pacstrap >/dev/null 2>&1 || die "arch-install-scripts is not installed"
command -v sgdisk >/dev/null 2>&1 || die "gptfdisk is not installed"

printf '\n\033[1;32mKOVA LINUX INSTALLER\033[0m\n\n'
warn "This will ERASE the selected disk completely."
warn "Windows dual-boot and encryption are not supported by this alpha installer."
echo

say "Available disks:"
lsblk -dpno NAME,SIZE,MODEL | sed 's/^/  /'
echo

read -rp "Target disk (e.g. /dev/vda or /dev/nvme0n1): " DISK
[ -b "$DISK" ] || die "$DISK is not a block device"
read -rp "Type YES to erase $DISK and continue: " CONFIRM
[ "$CONFIRM" = "YES" ] || die "aborted"

if lsblk -nr -o MOUNTPOINT "$DISK" | grep -q '[^ ]'; then
    die "$DISK has mounted partitions; unmount them first"
fi

say "Partitioning $DISK..."
sgdisk --zap-all "$DISK"
sgdisk --clear \
    --new=1:0:+1M --typecode=1:EF02 \
    --new=2:0:+512M --typecode=2:EF00 \
    --new=3:0:0 --typecode=3:8300 \
    "$DISK"
partprobe "$DISK"
sleep 2

mapfile -t PARTS < <(lsblk -nr -o PATH,TYPE "$DISK" | awk '$2 == "part" {print $1}')
[ "${#PARTS[@]}" -ge 3 ] || die "could not locate the new partitions"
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

say "Setting timezone and locale..."
read -rp "Timezone [UTC]: " TIMEZONE
TIMEZONE="${TIMEZONE:-UTC}"
[ -f "/usr/share/zoneinfo/$TIMEZONE" ] || die "unknown timezone: $TIMEZONE"
arch-chroot /mnt ln -sf "/usr/share/zoneinfo/$TIMEZONE" /etc/localtime
arch-chroot /mnt hwclock --systohc 2>/dev/null || warn "hwclock failed (ok in VMs)"
sed -i 's/^#en_US\.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /mnt/etc/locale.gen
echo 'LANG=en_US.UTF-8' > /mnt/etc/locale.conf
arch-chroot /mnt locale-gen
printf 'KEYMAP=us\n' > /mnt/etc/vconsole.conf

if [ ! -f /usr/local/bin/kova-postinstall ]; then
    die "missing /usr/local/bin/kova-postinstall"
fi
/usr/local/bin/kova-postinstall /mnt

say "Creating your user..."
while true; do
    read -rp "Username [kova]: " USERNAME
    USERNAME="${USERNAME:-kova}"
    if [[ "$USERNAME" =~ ^[a-z_][a-z0-9_-]*$ ]] && ! grep -q "^${USERNAME}:" /mnt/etc/passwd; then
        break
    fi
    warn "invalid or existing username"
done

GROUPS="wheel"
for g in video audio input seat storage bluetooth; do
    if grep -q "^${g}:" /mnt/etc/group; then
        GROUPS="${GROUPS},${g}"
    fi
done
arch-chroot /mnt useradd -m -G "$GROUPS" -s /bin/zsh "$USERNAME"
arch-chroot /mnt passwd "$USERNAME"
arch-chroot /mnt runuser -u "$USERNAME" -- xdg-user-dirs-update >/dev/null 2>&1 || warn "xdg-user-dirs-update skipped"

sed -i 's/^# %wheel ALL=(ALL:ALL) ALL/%wheel ALL=(ALL:ALL) ALL/' /mnt/etc/sudoers

say "Installing the bootloader..."
if [ -d /sys/firmware/efi ]; then
    if ! arch-chroot /mnt grub-install --target=x86_64-efi \
        --efi-directory=/boot --bootloader-id=KOVA --recheck; then
        arch-chroot /mnt grub-install --target=x86_64-efi \
            --efi-directory=/boot --bootloader-id=KOVA --removable --recheck
    fi
    arch-chroot /mnt grub-install --target=x86_64-efi \
        --efi-directory=/boot --bootloader-id=KOVA --removable --recheck >/dev/null 2>&1 || true
else
    arch-chroot /mnt grub-install --target=i386-pc --recheck "$DISK"
fi

arch-chroot /mnt mkinitcpio -P
arch-chroot /mnt grub-mkconfig -o /boot/grub/grub.cfg

sync
umount -R /mnt
say "KOVA is installed on $DISK."
printf 'Remove the installation media and reboot into KOVA.\n'
