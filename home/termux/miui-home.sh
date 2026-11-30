#!/data/data/com.termux/files/usr/bin/bash
# ═══════════════════════════════════════════════════════════════════════════════
# miui-home.sh — Home real de MIUI con el Ultra Ahorro activo (bypass)
# ═══════════════════════════════════════════════════════════════════════════════
# Receta verificada 2026-11-30 (Redmi Note 9 Pro, MIUI 14 / Android 12):
#   1. Conectar ADB inalámbrico local. Es obligatorio: los pasos previos son los
#      que sueltan el launcher del Ultra Ahorro. Si está apagado, abre Opciones
#      de desarrollador y espera a que lo actives.
#   2. Asegurar Lawnchair instalado (hace falta como segundo launcher).
#   3. Deshabilitar y rehabilitar Lawnchair: al aparecer un launcher "nuevo",
#      Android descarta el Home que el Ultra Ahorro había fijado.
#   4. Matar el launcher del Ultra Ahorro, fijar com.miui.home y pulsar Home.
#
# Uso: miui-home.sh [--no-install] [--port PUERTO]
# La depuración inalámbrica se apaga al reiniciar el teléfono.

set -u

MIUI_HOME="com.miui.home/com.miui.home.launcher.Launcher"
SUPERPOWER_PKG="com.miui.securityadd"
LAWN_PKG="app.lawnchair"
LAWN_REPO="LawnchairLauncher/lawnchair"
INSTALL=1
PORT=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-install) INSTALL=0 ;;
    --port) PORT="${2:-}"; shift ;;
    -h|--help) sed -n 2,17p "$0"; exit 0 ;;
  esac
  shift
done

ok()   { printf '\033[32m✔\033[0m %s\n' "$*"; }
info() { printf '\033[36m➜\033[0m %s\n' "$*"; }
warn() { printf '\033[33m⚠\033[0m %s\n' "$*"; }

# pm path funciona desde Termux sin ADB.
has_lawnchair() { [[ -n "$(pm path "$LAWN_PKG" 2>/dev/null)" ]]; }

#Conexión ADB
command -v adb >/dev/null || pkg install -y android-tools >/dev/null 2>&1

find_device() {
  timeout 10 adb devices 2>/dev/null | awk 'NR>1 && $2=="device"{print $1; exit}'
}

# Conecta con límite de tiempo: en puertos que no son ADB, adb se cuelga.
try_port() {
  timeout 5 adb connect "127.0.0.1:$1" >/dev/null 2>&1
  adb devices 2>/dev/null | awk -v d="127.0.0.1:$1" '$1==d && $2=="device"{f=1} END{exit !f}' && return 0
  adb disconnect "127.0.0.1:$1" >/dev/null 2>&1
  return 1
}

# Imprime los puertos locales que responden al saludo CNXN de ADB. Escanea en
# 4 procesos; el saludo descarta puertos ajenos sin llamar a adb.
scan_ports() {
  timeout 45 python3 - <<'PY'
import os, socket, struct

BANNER = b"host::miui-home\0"
CNXN = 0x4E584E43
HELLO = struct.pack("<6I", CNXN, 0x01000001, 0x100000, len(BANNER),
                    sum(BANNER), CNXN ^ 0xFFFFFFFF) + BANNER

def is_adb(port):
  with socket.socket() as sock:
    sock.settimeout(0.3)
    if sock.connect_ex(("127.0.0.1", port)) != 0:
      return False
    # Autoconexión TCP: el puerto efímero de origen coincidió con el destino
    # y el "servicio" es este mismo socket devolviendo el saludo.
    if sock.getsockname() == sock.getpeername():
      return False
    try:
      sock.settimeout(1.5)
      sock.sendall(HELLO)
      return sock.recv(4) in (b"STLS", b"AUTH", b"CNXN")
    except OSError:
      return False

WORKERS = 4
pids = []
for worker in range(WORKERS):
  pid = os.fork()
  if pid == 0:
    for port in range(30000 + worker, 61000, WORKERS):
      if is_adb(port):
        os.write(1, b"%d\n" % port)
    os._exit(0)
  pids.append(pid)
for pid in pids:
  os.waitpid(pid, 0)
PY
}

CACHE="$HOME/.cache/miui-home.port"
DEV=""

# Prueba device ya conectado, puerto pedido/guardado y, por último, escaneo.
connect_adb() {
  DEV="$(find_device)"
  [[ -n "$DEV" ]] && return 0
  local p last="$PORT"
  [[ -z "$last" && -r "$CACHE" ]] && last="$(<"$CACHE")"
  for p in $last; do
    try_port "$p" && { DEV="127.0.0.1:$p"; return 0; }
  done
  for p in $(scan_ports); do
    try_port "$p" && { DEV="127.0.0.1:$p"; return 0; }
  done
  return 1
}

info "Conectando ADB..."
if ! connect_adb; then
  warn "La depuración inalámbrica está apagada (se apaga al reiniciar)."
  info "Activa «Depuración inalámbrica» en la pantalla que se abre; sigo solo en cuanto conecte."
  am start -a android.settings.APPLICATION_DEVELOPMENT_SETTINGS \
    --es ":settings:fragment_args_key" toggle_adb_wireless >/dev/null 2>&1
  END=$((SECONDS + 150))
  until connect_adb; do
    [[ $SECONDS -ge $END ]] && { warn "Sin ADB tras 150 s. Reintenta."; exit 1; }
    sleep 2
  done
fi

a() { timeout 20 adb -s "$DEV" shell "$@" </dev/null; }

ok "ADB conectado: $DEV"
[[ "$DEV" == 127.0.0.1:* ]] && mkdir -p "${CACHE%/*}" && echo "${DEV##*:}" >"$CACHE"

#Lawnchair
if ! has_lawnchair; then
  if [[ $INSTALL -eq 0 ]]; then
    warn "Lawnchair no está instalado (--no-install)."; exit 1
  fi
  info "Descargando Lawnchair..."
  URL="$(curl -fsSL "https://api.github.com/repos/$LAWN_REPO/releases?per_page=10" |
    awk -F'"' '/browser_download_url/ && /\.apk"/ && !/nightly|Debug/ {print $4; exit}')"
  [[ -z "$URL" ]] && { warn "No encontré el APK de Lawnchair."; exit 1; }
  TMP="$(mktemp -d)"
  curl -fsSL -o "$TMP/lawnchair.apk" "$URL" && adb -s "$DEV" install -r "$TMP/lawnchair.apk" >/dev/null \
    && ok "Lawnchair instalado" || { warn "Falló la instalación de Lawnchair."; rm -rf "$TMP"; exit 1; }
  rm -rf "$TMP"
fi

#Soltar el Home del Ultra Ahorro
home_now() {
  a cmd package resolve-activity --brief \
    -a android.intent.action.MAIN -c android.intent.category.HOME 2>/dev/null | tail -1 | tr -d '\r'
}

if [[ "$(home_now)" != com.miui.home/* ]]; then
  # Lawnchair nunca debe quedar deshabilitado si el script se interrumpe.
  trap 'a pm enable "$LAWN_PKG" >/dev/null 2>&1' EXIT
  a pm disable-user --user 0 "$LAWN_PKG" >/dev/null 2>&1
  home_now >/dev/null
  # Consultar sin Lawnchair hace que Android guarde la lista reducida.
  a am start -a android.intent.action.MAIN -c android.intent.category.HOME >/dev/null 2>&1
  sleep 1
  a pm enable "$LAWN_PKG" >/dev/null 2>&1
  trap - EXIT
  sleep 1
  home_now >/dev/null
  a am force-stop "$SUPERPOWER_PKG" >/dev/null 2>&1 && ok "Launcher del Ultra Ahorro detenido"
  a cmd package set-home-activity "$MIUI_HOME" >/dev/null 2>&1
  sleep 1
fi

if [[ "$(home_now)" != com.miui.home/* ]]; then
  warn "El Home sigue siendo $(home_now)"; exit 1
fi
ok "Home fijado: com.miui.home"
a input keyevent KEYCODE_HOME
sleep 2
ok "Ultra Ahorro activo: $([[ "$(a settings get system power_supersave_mode_open | tr -d '\r')" == 1 ]] && echo sí || echo no)"
