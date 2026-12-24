#!/usr/bin/env bash
# Lanza Wuthering Waves saltándose Steam.
#
# Por qué existe:
#   1) Steam tiene un update pendiente del appid 3513350 (50 GB) y el disco no
#      tiene espacio, así que aborta el lanzamiento con "Not enough disk space"
#      (state 0x224) y mata el proceso.
#   2) Wine en este equipo abre las ventanas de juego en x≈1920 (borde del
#      monitor HDMI), que wmctrl reporta al doble. Se recolocan solas.
#
# Uso:
#   wuwa            cliente del juego (recomendado para jugar)
#   wuwa --launcher launcher de Kuro en un Wine Desktop (parches / ajustes)
#
# Fallback: si el cliente se cierra en menos de 60 s (caso típico: el servidor
# exige una versión nueva y el cliente se cierra al validar), se abre el
# launcher automáticamente para que actualice.
set -euo pipefail

GAME="/run/media/diego/Linux Hynix/SteamLibrary/steamapps/common/Wuthering Waves"
GAME_EXE_DIR="$GAME/Wuthering Waves Game"
# DWProton 11.0-20 en compatibilitytools.d: añade los stubs de kernel32 que ACE
# necesita desde WuWa 4.0 (GE-Proton11-19 falla con "error al cargar kernel32.dll").
# Se puede probar otro runner sin editar el script:
#   WUWA_PROTON=/ruta/a/proton wuwa
PROTON="${WUWA_PROTON:-$HOME/.local/share/Steam/compatibilitytools.d/dwproton-11.0-20/proton}"
# Fix launcher (linux-game-fixes)
WUWA_FIX_DIR="/home/diego/.local/share/linux-game-fixes/wuthering-waves"
export WUWA_LAUNCHER_DECK=1
export WUWA_LAUNCHER_WINDOW=0
export STEAM_COMPAT_INSTALL_PATH="$GAME"
# WUWA_COMPAT_DIR permite probar un prefix nuevo sin tocar compatdata/3513350.
COMPAT="${WUWA_COMPAT_DIR:-/run/media/diego/Linux Hynix/SteamLibrary/steamapps/compatdata/3513350}"
LOG_DIR="$HOME/.cache/wuthering-waves"
LOG="$LOG_DIR/launch.log"
DIAG_DIR="$LOG_DIR/diag"

# Un cierre por debajo de este umbral se considera "falló antes de jugar".
# Una sesión real dura minutos; el cierre por versión desactualizada ocurre en
# los primeros segundos, no en el minuto uno.
FAST_EXIT_SECONDS=60

#//Helpers

# Escribe una línea con marca de tiempo en el log del lanzador.
log() {
  mkdir -p "$LOG_DIR"
  printf '[%s] %s\n' "$(date '+%F %T')" "$*" >>"$LOG"
}

# Ancho total del escritorio en píxeles (suma de monitores activos).
desktop_width() {
  local w
  w=$(xrandr --listactivemonitors 2>/dev/null |
    awk 'NR>1 { split($3, a, "+"); w = substr(a[1], 1, index(a[1], "/") - 1); if (a[2] + w > m) m = a[2] + w } END { print (m ? m : 3840) }')
  echo "${w:-3840}"
}

# Mueve al área visible cualquier ventana de Wine que haya quedado fuera.
reposition_windows() {
  local total id desk x y w h host title
  total=$(desktop_width)
  while read -r id desk x y w h host title; do
    case "$title" in
      *Wuthering* | *Client* | *"Wine Desktop"*) ;;
      *) continue ;;
    esac
    if [ "$((x + w))" -gt "$total" ] || [ "$x" -ge "$total" ]; then
      wmctrl -i -r "$id" -e "0,$((total - w)),0,$w,$h" 2>/dev/null || true
    fi
  done < <(wmctrl -lG 2>/dev/null)
}

# Vigila un proceso y recoloca sus ventanas mientras viva.
watch_windows() {
  local pid=$1
  while kill -0 "$pid" 2>/dev/null; do
    reposition_windows
    sleep 2
  done
}

#//Launchers

# Abre el launcher de Kuro usando el wrapper linux-game-fixes que aplica fixes de ventana/WebView2.
launch_launcher() {
  log "abriendo launcher de Kuro (via wuwa-launch fix)"
  mkdir -p "$DIAG_DIR/proton"
  local errlog="$DIAG_DIR/launcher_$(date '+%F_%T').log"
  log "diagnóstico: $errlog (PROTON_LOG en $DIAG_DIR/proton)"
  cd "$GAME"
  WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS="--disable-gpu --disable-gpu-compositing" \
    PROTON_LOG=1 PROTON_LOG_DIR="$DIAG_DIR/proton" \
    "$WUWA_FIX_DIR/wuwa-launch" "$PROTON" run "launcher.exe" \
    >"$errlog" 2>&1 &
  local l_pid=$!
  watch_windows "$l_pid"
  wait "$l_pid" 2>/dev/null || true
  log "launcher cerrado"
}

# Lanza el cliente del juego y devuelve cuántos segundos estuvo abierto.
# El código de salida no se usa: Wine devuelve valores raros incluso en cierres
# normales, así que el criterio es el tiempo.
# Se ejecuta directamente el binario real del motor (Client-Win64-Shipping.exe)
# desde Client/Binaries/Win64 para que las rutas relativas de Unreal Engine
# (ej. ./../../Client/Client.uproject) se resuelvan correctamente.
launch_client() {
  cd "$GAME_EXE_DIR/Client/Binaries/Win64"
  local start=$SECONDS
  mkdir -p "$DIAG_DIR/proton"
  local errlog="$DIAG_DIR/client_$(date '+%F_%T').log"
  log "lanzando cliente directo con $(basename "$(dirname "$PROTON")") (Client-Win64-Shipping.exe)"
  log "diagnóstico: $errlog (PROTON_LOG en $DIAG_DIR/proton)"
  PROTON_LOG=1 PROTON_LOG_DIR="$DIAG_DIR/proton" \
    "$PROTON" run "Client-Win64-Shipping.exe" -krqlv=uhd -krpkg=min \
    >"$errlog" 2>&1 &
  local c_pid=$!
  watch_windows "$c_pid"
  wait "$c_pid" 2>/dev/null || true
  local elapsed=$((SECONDS - start))
  log "cliente cerrado tras ${elapsed}s"
  echo "$elapsed"
}

#//Main

if [ ! -d "$GAME_EXE_DIR" ]; then
  echo "wuwa: no encuentro el juego (¿disco 'Linux Hynix' sin montar?)" >&2
  echo "  esperado: $GAME_EXE_DIR" >&2
  exit 1
fi

if [ ! -x "$PROTON" ]; then
  echo "wuwa: no encuentro el ejecutable de Proton: $PROTON" >&2
  exit 1
fi

# Proton necesita estas rutas; sin ellas crea un prefix nuevo y el
# anti-cheat (ACE) vuelve a fallar con KeAcquireGuardedMutex.
export STEAM_COMPAT_CLIENT_INSTALL_PATH="$HOME/.local/share/Steam"
export STEAM_COMPAT_DATA_PATH="$COMPAT"
export STEAM_COMPAT_APP_ID=3513350

# Config para wuwa-launch (linux-game-fixes)
export STEAM_COMPAT_INSTALL_PATH="$GAME"
# Proton solo crea la unidad S: (S:\steamapps\...) si recibe la ruta de la biblioteca.
# Sin ella el launcher no puede leer/escribir en S: y se queda en "Esperando".
export STEAM_COMPAT_LIBRARY_PATHS="/run/media/diego/Linux Hynix/SteamLibrary"
export WUWA_LAUNCHER_DECK=1
export WUWA_LAUNCHER_WINDOW=0

# GPU elegida con system-control (~/scripts/gpu-default.sh).
GPU_CONF="$HOME/.config/environment.d/50-gpu-default.conf"
if [ -f "$GPU_CONF" ]; then
  set -a
  . "$GPU_CONF"
  set +a
fi

case "${1:-}" in
  --launcher | -l) launch_launcher ;;
  -h | --help)
    sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'
    ;;
  *)
    elapsed=$(launch_client)
    if [ "$elapsed" -lt "$FAST_EXIT_SECONDS" ]; then
      log "cierre rápido (${elapsed}s < ${FAST_EXIT_SECONDS}s): se asume versión desactualizada"
      echo "wuwa: el cliente cerró en ${elapsed}s (posible actualización obligatoria)." >&2
      echo "wuwa: abriendo el launcher para actualizar..." >&2
      launch_launcher
    fi
    ;;
esac
