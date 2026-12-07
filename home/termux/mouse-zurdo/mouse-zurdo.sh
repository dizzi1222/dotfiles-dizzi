#!/data/data/com.termux/files/usr/bin/bash
# Invierte los clics de un mouse Logitech (M190) en Android sin root, vía ADB local.
# Funciona igual con el receptor en un puerto directo o colgado del dock JSAUX.
# Uso: mouse-zurdo.sh [on|off|status|diag]
# Al reiniciarse adbd, Android mata el daemon (mismo cgroup): un vigilante en
# Termux lo relanza en cuanto ADB vuelve.
set -uo pipefail

SELF="$(readlink -f "${BASH_SOURCE[0]}")"
SRC="$(dirname "$SELF")/mouse-zurdo.c"
REMOTE=/data/local/tmp/mouse-zurdo
STATE="$HOME/.cache/mouse-zurdo"
LOG="$STATE/log"
PIDFILE="$STATE/pid"
DEVLIST="$STATE/devices"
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
# Último recurso: levantar ADB con el helper de Shizuku/depuración inalámbrica del repo.
adb_up() {
  local qc; qc="$(dirname "$(dirname "$SELF")")/quick-connect.sh"
  wait_device 5 && return 0
  [ -f "$qc" ] || return 1
  echo "ADB caído: levantándolo con $(basename "$qc")..."
  timeout 90 bash "$qc" </dev/null >/dev/null 2>&1
  wait_device 10
}
remote() { timeout 15 adb -s "$DEVICE" shell "$@" </dev/null; }
daemon_pid() { remote 'pidof mouse-zurdo'; }
kill_daemon() { remote 'pkill -x mouse-zurdo; sleep 1; true'; }
# Guarda qué nodos de entrada ve Android (con y sin dock) para poder diagnosticar.
dump_devices() { remote "$REMOTE --list" >"$DEVLIST" 2>&1; }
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
    adb_up || { echo "ADB no conectado (activa la depuración inalámbrica / tcpip 5555)"; exit 1; }
    kill_daemon
    adb -s "$DEVICE" push "$BIN" "$REMOTE" >/dev/null </dev/null || exit 1
    remote "chmod 755 $REMOTE && $REMOTE --selftest" || exit 1
    dump_devices
    : >"$LOG"
    termux-wake-lock 2>/dev/null || true
    setsid "$SELF" watch >>"$LOG" 2>&1 </dev/null &
    sleep 6
    exec "$SELF" status
    ;;
  watch)
    if watcher_alive; then echo "ya hay un vigilante activo"; exit 0; fi
    echo $$ >"$PIDFILE"
    while true; do
      if wait_device 10; then
        if [ -z "$(remote "[ -x $REMOTE ] && echo ok")" ]; then
          echo "$(date '+%F %T') falta $REMOTE: ejecuta '$SELF on' una vez"
          sleep 10
          continue
        fi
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
    if wait_device 10 && [ -n "$(daemon_pid)" ]; then echo "daemon: activo"; else echo "daemon: apagado"; fi
    tail -n 3 "$LOG" 2>/dev/null
    if [ -n "$DEVICE" ]; then remote "tail -n 3 $REMOTE.log 2>/dev/null"; fi
    ;;
  diag)
    # Todo lo necesario para entender por qué el clic sale mal (dock, hub, permisos).
    echo "== ADB =="
    wait_device 10 && echo "dispositivo: $DEVICE" || echo "ADB no conectado"
    if [ -n "$DEVICE" ]; then
      echo "== nodos de entrada (/dev/input) =="
      dump_devices; cat "$DEVLIST"
      echo "== duplicados del receptor =="
      remote 'for d in /sys/class/input/event*; do n=$(cat $d/device/name 2>/dev/null); case "$n" in *[Ll]ogitech*|*[Mm]ouse*) printf "%s %s\n" "${d##*/}" "$n";; esac; done'
      echo "== daemon =="
      remote "tail -n 5 $REMOTE.log 2>/dev/null"
    fi
    echo "== vigilante (Termux) =="
    tail -n 5 "$LOG" 2>/dev/null || echo "sin log"
    ;;
  *)
    echo "Uso: $(basename "$0") [on|off|status|diag]"
    exit 1
    ;;
esac
