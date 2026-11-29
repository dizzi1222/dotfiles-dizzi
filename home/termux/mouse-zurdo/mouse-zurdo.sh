#!/data/data/com.termux/files/usr/bin/bash
# Invierte los clics del Logitech M190 en Android (sin root, vía ADB local).
# Uso: mouse-zurdo.sh [on|off|status]
# Al reiniciarse adbd, Android mata el daemon (mismo cgroup): un vigilante en
# Termux lo relanza en cuanto ADB vuelve.
set -uo pipefail

SELF="$(readlink -f "${BASH_SOURCE[0]}")"
SRC="$(dirname "$SELF")/mouse-zurdo.c"
REMOTE=/data/local/tmp/mouse-zurdo
STATE="$HOME/.cache/mouse-zurdo"
LOG="$STATE/log"
PIDFILE="$STATE/pid"
mkdir -p "$STATE"

find_device() { adb devices 2>/dev/null </dev/null | awk '$2 == "device" && !d {d = $1} END {print d}'; }
DEVICE=""
# Espera hasta $1 segundos a que ADB esté listo ("offline" es normal al arrancar).
wait_device() {
  local i
  for ((i = 0; i < $1; i++)); do
    DEVICE="$(find_device)"
    [ -n "$DEVICE" ] && return 0
    ((i % 5 == 4)) && timeout 5 adb connect 127.0.0.1:5555 </dev/null >/dev/null 2>&1
    sleep 1
  done
  return 1
}
remote() { timeout 15 adb -s "$DEVICE" shell "$@" </dev/null; }
kill_daemon() { remote 'pkill -x mouse-zurdo; sleep 1; true'; }
watcher_alive() {
  local pid
  pid="$(cat "$PIDFILE" 2>/dev/null)" && [ -n "$pid" ] &&
    [ -r "/proc/$pid/cmdline" ] && tr '\0' ' ' <"/proc/$pid/cmdline" | grep -q 'mouse-zurdo.sh watch'
}
stop_watcher() {
  if watcher_alive; then kill -- "-$(cat "$PIDFILE")" 2>/dev/null; fi
  rm -f "$PIDFILE"
}

case "${1:-on}" in
  on)
    BIN="$(mktemp)"
    trap 'rm -f "$BIN"' EXIT
    clang -O2 -Wall -Wextra "$SRC" -o "$BIN" || exit 1
    stop_watcher
    wait_device 20 || { echo "ADB no conectado (activa la depuración inalámbrica / tcpip 5555)"; exit 1; }
    kill_daemon
    adb -s "$DEVICE" push "$BIN" "$REMOTE" >/dev/null </dev/null || exit 1
    remote "chmod 755 $REMOTE && $REMOTE --selftest" || exit 1
    : >"$LOG"
    termux-wake-lock 2>/dev/null || true
    setsid "$SELF" watch >>"$LOG" 2>&1 </dev/null &
    sleep 6
    exec "$SELF" status
    ;;
  watch)
    echo $$ >"$PIDFILE"
    while true; do
      if wait_device 10; then
        # Desacoplado (setsid): sobrevive si Android cierra Termux y el vigilante.
        remote "pidof mouse-zurdo >/dev/null || (setsid $REMOTE >$REMOTE.log 2>&1 </dev/null &)"
        echo "$(date '+%F %T') daemon en marcha"
        # Bloquea hasta que el daemon o la conexión ADB caen.
        adb -s "$DEVICE" shell 'while pidof mouse-zurdo >/dev/null; do sleep 5; done' </dev/null
        echo "$(date '+%F %T') daemon caído, reintentando"
      fi
      sleep 2
    done
    ;;
  off)
    stop_watcher
    if wait_device 10; then kill_daemon; fi
    echo "clic invertido: apagado"
    ;;
  status)
    if watcher_alive; then echo "vigilante: activo"; else echo "vigilante: apagado"; fi
    if wait_device 10 && [ -n "$(remote 'pidof mouse-zurdo')" ]; then echo "daemon: activo"; else echo "daemon: apagado"; fi
    tail -n 3 "$LOG" 2>/dev/null
    if [ -n "$DEVICE" ]; then remote "tail -n 3 $REMOTE.log 2>/dev/null"; fi
    ;;
  *)
    echo "Uso: $(basename "$0") [on|off|status]"
    exit 1
    ;;
esac
