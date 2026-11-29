#!/data/data/com.termux/files/usr/bin/bash
# Invierte los clics del Logitech M190 en Android (sin root, vía ADB local).
# Uso: mouse-zurdo.sh [on|off|status]
set -euo pipefail

SRC="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/mouse-zurdo.c"
REMOTE=/data/local/tmp/mouse-zurdo
LOG="$REMOTE.log"

adb start-server >/dev/null 2>&1
DEVICE="$(adb devices | awk '$2 == "device" {print $1; exit}')"
if [ -z "$DEVICE" ]; then
  adb connect 127.0.0.1:5555 >/dev/null 2>&1 || true
  sleep 2
  DEVICE="$(adb devices | awk '$2 == "device" {print $1; exit}')"
fi
[ -n "$DEVICE" ] || { echo "ADB no conectado (activa la depuración inalámbrica / tcpip 5555)"; exit 1; }

# adb lee stdin: se cierra para no tragarse la entrada del script.
remote() { adb -s "$DEVICE" shell "$@" </dev/null; }
stop() { remote 'pkill -x mouse-zurdo; sleep 1; true'; }

case "${1:-on}" in
  on)
    BIN="$(mktemp)"
    trap 'rm -f "$BIN"' EXIT
    clang -O2 -Wall -Wextra "$SRC" -o "$BIN"
    stop
    adb -s "$DEVICE" push "$BIN" "$REMOTE" >/dev/null
    remote "chmod 755 $REMOTE && $REMOTE --selftest && (setsid $REMOTE >$LOG 2>&1 </dev/null &); sleep 2; cat $LOG"
    ;;
  off)
    stop
    echo "clic invertido: apagado"
    ;;
  status)
    if remote 'pidof mouse-zurdo' >/dev/null; then echo "activo"; else echo "apagado"; fi
    remote "cat $LOG 2>/dev/null || true"
    ;;
  *)
    echo "Uso: $(basename "$0") [on|off|status]"
    exit 1
    ;;
esac
