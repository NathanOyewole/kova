#!/usr/bin/env bash
# Enable Wi-Fi/Bluetooth radios only when the machine actually has hardware.
# VMs and desktops without adapters must boot cleanly without a failed unit.
set -euo pipefail

has_wifi=0
if compgen -G '/sys/class/ieee80211/*' >/dev/null 2>&1 \
    || compgen -G '/sys/class/net/*/wireless' >/dev/null 2>&1; then
    has_wifi=1
elif command -v rfkill >/dev/null 2>&1 \
    && rfkill list wifi 2>/dev/null | grep -q .; then
    has_wifi=1
fi

if [ "$has_wifi" -eq 1 ]; then
    if command -v rfkill >/dev/null 2>&1; then
        rfkill unblock wifi >/dev/null 2>&1 || true
    fi
    if command -v nmcli >/dev/null 2>&1; then
        nmcli radio wifi on >/dev/null 2>&1 || true
    fi
else
    echo "kova-radio-init: no Wi-Fi hardware detected; skipping"
fi

has_bluetooth=0
if compgen -G '/sys/class/bluetooth/hci*' >/dev/null 2>&1; then
    has_bluetooth=1
elif command -v rfkill >/dev/null 2>&1 \
    && rfkill list bluetooth 2>/dev/null | grep -q .; then
    has_bluetooth=1
fi

if [ "$has_bluetooth" -eq 1 ]; then
    if command -v rfkill >/dev/null 2>&1; then
        rfkill unblock bluetooth >/dev/null 2>&1 || true
    fi
    if command -v bluetoothctl >/dev/null 2>&1; then
        if command -v timeout >/dev/null 2>&1; then
            timeout 5 bluetoothctl power on >/dev/null 2>&1 || true
        else
            bluetoothctl power on >/dev/null 2>&1 || true
        fi
    fi
else
    echo "kova-radio-init: no Bluetooth hardware detected; skipping"
fi

exit 0
