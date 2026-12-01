#!/usr/bin/env bash
# setup-iriun-v4l2loopback.sh — arreglo permanente de Iriun Webcam en Bazzite (root).
#
# Síntoma: tras cada arranque Iriun dice "Initialization failed. v4l2loopback missing".
# Causa:   el initramfs de Bazzite (generado en el servidor, sin el /etc local) carga
#          v4l2loopback con /usr/lib/modprobe.d/98-v4l2loopback.conf ("OBS Virtual
#          Camera"). Al llegar a /etc el módulo ya está cargado, así que
#          /etc/modprobe.d/iriunwebcam-options.conf nunca se aplica.
# Arreglo:
#   1. Instala iriun-v4l2loopback.service (copia) y la habilita: tras el switch-root
#      recarga el módulo si no existe el dispositivo "Iriun Webcam".
#   2. Cambia el symlink /etc/modprobe.d/98-v4l2loopback.conf -> /home/... por una copia
#      real: al arrancar, kmod no puede leerlo ("Cannot stat directory entry").
#   3. Arranca la unidad ya, sin reiniciar.
#
# Uso:      pkexec ~/scripts/iriun/setup-iriun-v4l2loopback.sh
# Revertir: systemctl disable --now iriun-v4l2loopback.service
#           rm /etc/systemd/system/iriun-v4l2loopback.service && systemctl daemon-reload
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Ejecuta como root: pkexec $(readlink -f "$0")" >&2
  exit 1
fi

REPO="$(cd "$(dirname "$(readlink -f "$0")")/../../.." && pwd)"
UNIT=iriun-v4l2loopback.service
UNIT_SRC="$REPO/etc/systemd/system/$UNIT"
CONF_SRC="$REPO/etc/modprobe.d/98-v4l2loopback.conf"
UNIT_DST="/etc/systemd/system/$UNIT"
CONF_DST=/etc/modprobe.d/98-v4l2loopback.conf

for f in "$UNIT_SRC" "$CONF_SRC"; do
  [ -f "$f" ] || { echo "Falta $f" >&2; exit 1; }
done

install -m 0644 -o root -g root "$UNIT_SRC" "$UNIT_DST"
rm -f "$CONF_DST"   # symlink a /home (o copia vieja)
install -m 0644 -o root -g root "$CONF_SRC" "$CONF_DST"
restorecon -F "$UNIT_DST" "$CONF_DST" 2>/dev/null || true

systemctl daemon-reload
systemctl enable "$UNIT"
systemctl restart "$UNIT"

echo "Dispositivos de vídeo:"
for n in /sys/class/video4linux/video*/name; do
  printf '  %s: %s\n' "$(basename "$(dirname "$n")")" "$(cat "$n")"
done
