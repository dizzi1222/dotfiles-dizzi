#!/usr/bin/env bash
# GPU Vulkan por defecto (juegos Proton/DXVK) para toda la sesión.
# Uso: gpu-default.sh [vega|gtx|auto|status]   (sin argumento: menú)
# MESA_VK_DEVICE_SELECT es una preferencia: si la eGPU no está conectada,
# Vulkan la ignora y usa la GPU de siempre.
set -euo pipefail

CONF="$HOME/.config/environment.d/50-gpu-default.conf"
VAR=MESA_VK_DEVICE_SELECT

notify() { echo "$1"; notify-send "GPU por defecto" "$1" 2>/dev/null || true; }

# Guarda la preferencia y la aplica a las apps que se abran desde ahora.
set_gpu() {
  local id=$1 name=$2
  mkdir -p "${CONF%/*}"
  printf '%s=%s\n' "$VAR" "$id" >"$CONF"
  systemctl --user set-environment "$VAR=$id"
  dbus-update-activation-environment "$VAR=$id" 2>/dev/null || true
  if [ -z "$(lspci -d "$id")" ]; then
    notify "$name guardada, pero no está conectada ahora"
  else
    notify "$name. Reinicia Steam y los juegos abiertos"
  fi
}

action=${1:-}
if [ -z "$action" ]; then
  action=$(kdialog --title "GPU por defecto" --menu "GPU para juegos" \
    vega "Radeon RX Vega 56 (eGPU)" gtx "GeForce GTX 1650" auto "Automática") || exit 0
fi

case "$action" in
vega) set_gpu 1002:687f "Vega 56" ;;
gtx) set_gpu 10de:1f91 "GTX 1650" ;;
auto)
  rm -f "$CONF"
  systemctl --user unset-environment "$VAR"
  dbus-update-activation-environment "$VAR=" 2>/dev/null || true
  notify "Automática"
  ;;
status) cat "$CONF" 2>/dev/null || echo "auto" ;;
*) echo "uso: ${0##*/} [vega|gtx|auto|status]" >&2; exit 2 ;;
esac
