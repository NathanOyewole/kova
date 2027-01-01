#!/usr/bin/env bash
# KOVA session launcher — starts Hyprland or Niri with crash-guard and logging.
# Does NOT exec directly; pipes stderr to journald via systemd-cat.
# On compositor crash: stops respawning, shows exit status + logs, drops to interactive Zsh.

set -euo pipefail

KOVA_SHELL_PATH="/usr/share/kova/shell"

# ---------------------------------------------------------------------------
# Session / power subcommands (used by the Quickshell power menu and terminal)
# ---------------------------------------------------------------------------
power_usage() {
  cat <<'EOF' >&2
Usage: kova-session <command>

Power/session commands:
  lock        Lock the session via Quickshell ext-session-lock
  logout      Log out of the active Hyprland/Niri session
  suspend     Suspend the system (suspend to RAM)
  reboot      Reboot the system
  poweroff    Power off the system

Compositor launcher:
  kova-session [hyprland|niri]

Destructive power actions are confirmed in the Quickshell power menu before
this command is invoked. From a terminal they execute directly.
EOF
}

discover_runtime_dir() {
  if [ -z "${XDG_RUNTIME_DIR:-}" ]; then
    if [ -d "/run/user/$(id -u)" ]; then
      XDG_RUNTIME_DIR="/run/user/$(id -u)"
    else
      XDG_RUNTIME_DIR="${TMPDIR:-/tmp}"
    fi
    export XDG_RUNTIME_DIR
  fi
}

is_hypr_socket_live() {
  local sig="$1"
  [ -n "$sig" ] || return 1
  [ -S "$XDG_RUNTIME_DIR/hypr/$sig/.socket.sock" ] ||
    [ -S "$XDG_RUNTIME_DIR/hypr/$sig/.socket2.sock" ] ||
    [ -S "/tmp/hypr/$sig/.socket.sock" ] ||
    [ -S "/tmp/hypr/$sig/.socket2.sock" ]
}

discover_hypr_signature() {
  discover_runtime_dir
  local candidate="${HYPRLAND_INSTANCE_SIGNATURE:-}"
  if [ -n "$candidate" ] && ! is_hypr_socket_live "$candidate"; then
    candidate=""
  fi
  if [ -z "$candidate" ]; then
    local base dir m newest="" newest_m=0
    for base in "$XDG_RUNTIME_DIR/hypr" "/tmp/hypr"; do
      [ -d "$base" ] || continue
      for dir in "$base"/*; do
        [ -d "$dir" ] || continue
        [ -S "$dir/.socket.sock" ] || [ -S "$dir/.socket2.sock" ] || continue
        m="$(stat -c %Y "$dir" 2>/dev/null || echo 0)"
        if [ "$m" -gt "$newest_m" ]; then
          newest_m="$m"
          newest="${dir##*/}"
        fi
      done
    done
    candidate="$newest"
  fi
  if [ -n "$candidate" ] && is_hypr_socket_live "$candidate"; then
    HYPRLAND_INSTANCE_SIGNATURE="$candidate"
    export HYPRLAND_INSTANCE_SIGNATURE
    return 0
  fi
  unset HYPRLAND_INSTANCE_SIGNATURE
  return 1
}

discover_wayland_display() {
  discover_runtime_dir
  if [ -n "${WAYLAND_DISPLAY:-}" ] && [ -S "$XDG_RUNTIME_DIR/${WAYLAND_DISPLAY}" ]; then
    return 0
  fi
  local sock newest="" newest_m=0 m
  for sock in "$XDG_RUNTIME_DIR"/wayland-*; do
    [ -S "$sock" ] || continue
    case "$sock" in
    *.lock) continue ;;
    esac
    m="$(stat -c %Y "$sock" 2>/dev/null || echo 0)"
    if [ "$m" -ge "$newest_m" ]; then
      newest_m="$m"
      newest="${sock##*/}"
    fi
  done
  if [ -n "$newest" ]; then
    WAYLAND_DISPLAY="$newest"
    export WAYLAND_DISPLAY
    return 0
  fi
  return 1
}

sync_activation_env() {
  local vars=(XDG_RUNTIME_DIR WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE DBUS_SESSION_BUS_ADDRESS)
  if command -v systemctl >/dev/null 2>&1 && systemctl --user is-system-running >/dev/null 2>&1; then
    systemctl --user import-environment "${vars[@]}" >/dev/null 2>&1 || true
  fi
  if command -v dbus-update-activation-environment >/dev/null 2>&1; then
    dbus-update-activation-environment --systemd "${vars[@]}" >/dev/null 2>&1 || true
  fi
}

qs_ipc() {
  command -v qs >/dev/null 2>&1 || return 1
  qs -p "$KOVA_SHELL_PATH" ipc call kova "$@" >/dev/null 2>&1
}

cmd_lock() {
  if command -v qs >/dev/null 2>&1 &&
    qs -p "$KOVA_SHELL_PATH" ipc call kova lock >/dev/null 2>&1; then
    printf 'Session locked\n'
    return 0
  fi
  if command -v loginctl >/dev/null 2>&1 && [ -n "${XDG_SESSION_ID:-}" ]; then
    if loginctl lock-session "$XDG_SESSION_ID" >/dev/null 2>&1; then
      printf 'Session locked (loginctl)\n'
      return 0
    fi
  fi
  printf 'error: failed to lock session (is the Quickshell shell running?)\n' >&2
  return 1
}

cmd_logout() {
  discover_runtime_dir
  if command -v hyprctl >/dev/null 2>&1 && discover_hypr_signature; then
    if hyprctl dispatch 'hl.dsp.exit()' >/dev/null 2>&1; then
      printf 'Logout requested (Hyprland)\n'
      return 0
    fi
    if hyprctl dispatch exit >/dev/null 2>&1; then
      printf 'Logout requested (Hyprland)\n'
      return 0
    fi
  fi

  if command -v niri >/dev/null 2>&1 && { [ -n "${NIRI_SOCKET:-}" ] || pgrep -x niri >/dev/null 2>&1; }; then
    if niri msg action quit >/dev/null 2>&1; then
      printf 'Logout requested (Niri)\n'
      return 0
    fi
  fi

  if command -v loginctl >/dev/null 2>&1 && [ -n "${XDG_SESSION_ID:-}" ]; then
    if loginctl terminate-session "$XDG_SESSION_ID" >/dev/null 2>&1; then
      printf 'Logout requested (loginctl)\n'
      return 0
    fi
  fi

  qs_ipc notify "LOGOUT" "No active compositor session found" || true
  printf 'error: could not determine the active compositor session\n' >&2
  return 1
}

cmd_power_action() {
  local action="$1"
  case "$action" in
  suspend)
    printf 'Suspending system...\n'
    systemctl suspend
    ;;
  reboot)
    printf 'Rebooting system...\n'
    systemctl reboot
    ;;
  poweroff)
    printf 'Powering off system...\n'
    systemctl poweroff
    ;;
  esac
}

case "${1:-}" in
lock | logout | suspend | reboot | poweroff)
  _power_cmd="$1"
  shift || true
  _power_rc=0
  case "$_power_cmd" in
  lock) cmd_lock || _power_rc=$? ;;
  logout) cmd_logout || _power_rc=$? ;;
  suspend) cmd_power_action suspend || _power_rc=$? ;;
  reboot) cmd_power_action reboot || _power_rc=$? ;;
  poweroff) cmd_power_action poweroff || _power_rc=$? ;;
  esac
  exit "$_power_rc"
  ;;
-h | --help)
  power_usage
  exit 0
  ;;
esac

compositor="${1:-hyprland}"

release_plymouth() {
  if command -v pgrep >/dev/null 2>&1; then
    pgrep -x plymouthd >/dev/null 2>&1 || return 0
  fi
  command -v plymouth >/dev/null 2>&1 || return 0
  if plymouth quit >/dev/null 2>&1; then
    if command -v timeout >/dev/null 2>&1; then
      timeout 5 plymouth --wait >/dev/null 2>&1 || true
    else
      plymouth --wait >/dev/null 2>&1 || true
    fi
    return 0
  fi
  if command -v sudo >/dev/null 2>&1; then
    sudo -n /usr/bin/plymouth quit >/dev/null 2>&1 || true
    if command -v timeout >/dev/null 2>&1; then
      timeout 5 sudo -n /usr/bin/plymouth --wait >/dev/null 2>&1 || true
    else
      sudo -n /usr/bin/plymouth --wait >/dev/null 2>&1 || true
    fi
  fi
}

trap release_plymouth EXIT

resolve_profile() {
  local value="${KOVA_PROFILE:-}"
  if [ -z "$value" ] && [ -n "${HOME:-}" ] && [ -r "$HOME/.config/kova/profile" ]; then
    value="$(head -n 1 "$HOME/.config/kova/profile" | tr -d '[:space:]')"
  fi
  if [ -z "$value" ] && [ -r /etc/kova/profile ]; then
    value="$(head -n 1 /etc/kova/profile | tr -d '[:space:]')"
  fi
  case "$value" in
  eco | balanced | performance | auto) printf '%s\n' "$value" ;;
  *) printf 'auto\n' ;;
  esac
}
export KOVA_PROFILE="$(resolve_profile)"

user_config() {
  local user_path="$1" system_path="$2"
  if [ -n "${HOME:-}" ] && [ -f "$HOME/$user_path" ]; then
    printf '%s\n' "$HOME/$user_path"
  else
    printf '%s\n' "$system_path"
  fi
}

if [ "$(id -u)" -eq 0 ]; then
  printf 'kova-session: refusing to start the Wayland desktop as root; log in as a regular user.\n' >&2
  exit 1
fi

is_virtual_machine() {
  if command -v systemd-detect-virt >/dev/null 2>&1; then
    local virt="$(systemd-detect-virt 2>/dev/null || true)"
    [ "$virt" != "none" ] && [ -n "$virt" ] && return 0
  fi
  return 1
}

has_dri_card() {
    local d
    for d in /dev/dri/card*; do
        [ -e "$d" ] && return 0
    done
    return 1
}

is_virtualbox() {
  if command -v systemd-detect-virt >/dev/null 2>&1; then
    [ "$(systemd-detect-virt 2>/dev/null || true)" = "oracle" ] && return 0
  fi
  grep -qi 'virtualbox' /sys/class/dmi/id/product_name /sys/class/dmi/id/sys_vendor 2>/dev/null
}

software_requested=0
software_mode=0
if [ -n "${HOME:-}" ] && [ -f "$HOME/.config/kova/software-render" ]; then
  software_requested=1
fi
if [ "${KOVA_SOFTWARE_RENDER:-auto}" != "0" ] &&
  { is_virtualbox || [ "$software_requested" -eq 1 ]; }; then
  export LIBGL_ALWAYS_SOFTWARE=1
  export GALLIUM_DRIVER=llvmpipe
  export QT_QUICK_BACKEND=software
  export WLR_RENDERER_ALLOW_SOFTWARE=1
  export WLR_NO_HARDWARE_CURSORS=1
  export AQ_NO_ATOMIC=1
  export KOVA_ECO_MODE=1
  software_mode=1
fi

if ! has_dri_card; then
  if [ "${KOVA_SOFTWARE_RENDER:-}" = "0" ]; then
    printf 'kova-session: no DRM/KMS device (/dev/dri/card*) found.\n' >&2
    printf 'kova-session: Add "WLR_RENDERER_ALLOW_SOFTWARE=1" and retry, or\n' >&2
    printf 'kova-session: create /dev/dri/card0 for full hardware acceleration.\n' >&2
    exit 1
  fi
  printf 'kova-session: no DRM/KMS device detected; proceeding with software rendering.\n' >&2
fi

export XDG_CURRENT_DESKTOP="KOVA"
export XDG_SESSION_DESKTOP="kova"
export XDG_SESSION_TYPE="wayland"
export QT_QPA_PLATFORM="wayland"
export QT_QPA_PLATFORMTHEME="${QT_QPA_PLATFORMTHEME:-qt6ct}"
export GTK_THEME="${GTK_THEME:-Adwaita-dark}"
export MOZ_ENABLE_WAYLAND="1"
export ELECTRON_OZONE_PLATFORM_HINT="auto"

discover_runtime_dir
mkdir -p "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR" 2>/dev/null || true

if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -z "${KOVA_DBUS_WRAPPED:-}" ] &&
  command -v dbus-run-session >/dev/null 2>&1; then
  export KOVA_DBUS_WRAPPED=1
  exec dbus-run-session -- "$0" "$@"
fi

start_bluetooth_agent() {
  command -v bluetoothctl >/dev/null 2>&1 || return 0
  if pgrep -f '[b]luetoothctl --agent NoInputNoOutput' >/dev/null 2>&1; then
    return 0
  fi
  bluetoothctl --agent NoInputNoOutput >/dev/null 2>&1 &
}
start_bluetooth_agent

release_plymouth
trap - EXIT

build_compositor_cmd() {
  case "$compositor" in
  niri)
    printf 'niri -c %s' "$(user_config .config/niri/config.kdl /usr/share/kova/compositor/niri.kdl)"
    ;;
  hyprland | *)
    local hyprland_config="$(user_config .config/hypr/hyprland.lua /usr/share/kova/compositor/hyprland.lua)"
    if [ "$software_mode" -eq 1 ] && [ -x /usr/local/bin/start-hyprland ]; then
      printf '/usr/local/bin/start-hyprland -- -c %s' "$hyprland_config"
    else
      printf '/usr/bin/start-hyprland -- -c %s' "$hyprland_config"
    fi
    ;;
  esac
}

COMPOSITOR_CMD="$(build_compositor_cmd)"

start_quickshell_when_ready() {
  command -v qs >/dev/null 2>&1 || return 0

  local attempts=0 ready=0
  while [ "$attempts" -lt 80 ]; do
    discover_wayland_display || true
    if [ "$compositor" = "niri" ]; then
      if [ -n "${WAYLAND_DISPLAY:-}" ] && { [ -n "${NIRI_SOCKET:-}" ] || pgrep -x niri >/dev/null 2>&1; }; then
        ready=1
        break
      fi
    else
      if [ -n "${WAYLAND_DISPLAY:-}" ] && discover_hypr_signature; then
        ready=1
        break
      fi
    fi
    attempts=$((attempts + 1))
    sleep 0.25
  done

  if [ "$ready" -eq 0 ]; then
    printf 'kova-session: compositor sockets not ready in time; launching qs best-effort\n' >&2
  fi

  sync_activation_env

  systemd-cat --identifier=kova-session --stderr-priority=info \
    env XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
    WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-}" \
    HYPRLAND_INSTANCE_SIGNATURE="${HYPRLAND_INSTANCE_SIGNATURE:-}" \
    QT_QPA_PLATFORM=wayland \
    qs -p "$KOVA_SHELL_PATH" &
  QS_WATCHER_QS_PID=$!
  printf '%s\n' "$QS_WATCHER_QS_PID" >"$XDG_RUNTIME_DIR/kova-qs.pid" 2>/dev/null || true
}

run_session() {
  local compositor_exit=0
  QS_WATCHER_PID=""
  QS_PID=""

  start_quickshell_when_ready &
  QS_WATCHER_PID=$!

  # shellcheck disable=SC2086
  systemd-cat --identifier=kova-session --stderr-priority=info \
    bash -c "$COMPOSITOR_CMD" || compositor_exit=$?

  if [ -n "${QS_WATCHER_PID:-}" ] && kill -0 "$QS_WATCHER_PID" 2>/dev/null; then
    kill "$QS_WATCHER_PID" 2>/dev/null || true
    wait "$QS_WATCHER_PID" 2>/dev/null || true
  fi

  if [ -f "$XDG_RUNTIME_DIR/kova-qs.pid" ]; then
    QS_PID="$(cat "$XDG_RUNTIME_DIR/kova-qs.pid" 2>/dev/null || true)"
    rm -f "$XDG_RUNTIME_DIR/kova-qs.pid" 2>/dev/null || true
  fi
  if [ -n "${QS_PID:-}" ] && kill -0 "$QS_PID" 2>/dev/null; then
    kill "$QS_PID" 2>/dev/null || true
    wait "$QS_PID" 2>/dev/null || true
  fi
  pkill -x qs 2>/dev/null || true

  return "$compositor_exit"
}

run_session
SESSION_EXIT=$?

if [ "$SESSION_EXIT" -ne 0 ]; then
  printf '\n\033[1;31m[KOVA] Compositor exited with status %d.\033[0m\n' "$SESSION_EXIT"
else
  printf '\n\033[1;33m[KOVA] Compositor exited cleanly (status 0).\033[0m\n'
fi

printf '\n\033[1;36m=== Last 25 lines from journalctl -b -t kova-session ===\033[0m\n'
journalctl -b -t kova-session -n 25 --no-pager 2>/dev/null || true

printf '\n\033[1;36m=== Recent kernel DRM warnings (journalctl -b -k -p warning -n 10) ===\033[0m\n'
journalctl -b -k -p warning -n 10 --no-pager 2>/dev/null | grep -i drm || true

printf '\n\033[1;32mHint:\033[0m Run \033[1mkova doctor\033[0m to diagnose, or \033[1mkova logs\033[0m for full session logs.\n'
printf 'Dropping to interactive Zsh. Type \033[1mexit\033[0m to return to TTY login.\n\n'

exec zsh -i
