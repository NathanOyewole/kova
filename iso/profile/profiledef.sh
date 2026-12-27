#!/usr/bin/env bash
# shellcheck disable=SC2034

iso_name="kova"
iso_label="KOVA_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"
iso_publisher="KOVA Linux <https://github.com/NathanOyewole/kova>"
iso_application="KOVA Linux Live"
iso_version="$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y.%m.%d)"
install_dir="arch"
bootmodes=('bios.syslinux'
           'uefi.systemd-boot')
pacman_conf="pacman.conf"
airootfs_image_type="erofs"
airootfs_image_tool_options=('-zlzma,level=9,dictsize=8388608' '-E' 'ztailpacking')
bootstrap_tarball_compression=('zstd' '-c' '-T0' '--auto-threads=logical' '--long' '-19')
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/root"]="0:0:750"
  ["/usr/local/bin/kova"]="0:0:755"
  ["/usr/local/bin/kova-session"]="0:0:755"
  ["/usr/local/bin/kova-install"]="0:0:755"
  ["/usr/local/bin/kova-postinstall"]="0:0:755"
  ["/usr/local/bin/kova-screenshot"]="0:0:755"
  ["/usr/local/bin/kova-install-helium"]="0:0:755"
  ["/usr/libexec/kova/kova-telemetry"]="0:0:755"
)
