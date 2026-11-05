#!/usr/bin/env bash
# fedora-cleanup.sh — Limpieza completa Bazzite/Fedora KDE
#
# Pasada completa (sin argumentos). Borra SIN preguntar:
#   - dnf5 clean, rpm-ostree cleanup -bm, coredumps y journal (> 200M)
#   - cachés de ~/.cache, caché VFS de rclone y cachés sandbox de Flatpak
#   - runtimes Flatpak sin usar (los fijados se respetan) + flatpak repair
#   - la PAPELERA entera y ~/.cache/tmp
#   - cachés de editores (Cursor, Antigravity) y de Discord (solo caché/logs)
#   - Steam: runtime viejo y htmlcache (NUNCA compatibilitytools.d/Proton-GE)
#   - Bottles (temp, templates, caché, runners sin usar), temporales de Wine y
#     runtime de Lutris (solo con Lutris cerrado)
#   - cachés de npm (incl. _npx), pip, bun, go, NuGet, cargo y Avante; restos de
#     Hermes y Codex; sesiones viejas de Delta/ACP y git gc
#   - Docker sin usar (si existe; nunca los volúmenes) y 'ujust clean-system'
# Pregunta antes de: descartar el despliegue pendiente (-p), borrar el rollback
# (-r), compactar o borrar la BD de OpenCode y abrir /boot. Sin terminal, esos
# pasos se omiten.
#
# NUNCA toca: cachés de shaders (Mesa, Qt, NVIDIA, DXVK, Steam, Wine, Bottles,
# Flatpak, Wuthering Waves), Ocarina of Time (CheezyEmu y Lichii: caché, datos,
# config y ~/Games), juegos instalados, Proton-GE (compatibilitytools.d),
# Zen Browser, Waydroid, TTS (piper-voices / uv), particiones de juegos
# (/var/mnt/games-swap, /run/media), dotfiles, repos ni archivos personales
# (salvo lo que ya esté en la papelera). El runtime de Lutris sí se limpia, solo
# con Lutris cerrado.
#
# Contraseña: sudo sin contraseña si está disponible; si no, un diálogo gráfico
# (pkexec) con límite de tiempo. Sin sesión gráfica, ese paso se omite.
#
# Uso: ./fedora-cleanup.sh [--dry-run] [--quick] [--select]
#   --dry-run  muestra qué haría sin borrar nada
#   --quick    pasada mínima para el timer de cada minuto: solo cachés
#              regenerables, y solo si el disco está por debajo del umbral
#   --select   menú de casillas con gum: ESPACIO marca, ENTER ejecuta

# Las "~" de las etiquetas son solo texto.
# shellcheck disable=SC2088
set -uo pipefail

ROOT_FS="/var/home"
DRY_RUN=0
QUICK=0
SELECT=0
SEL_GIT_DONE=0
# Umbral de presión: en --quick no se toca nada mientras haya margen.
QUICK_THRESHOLD_MB="${FEDORA_CLEANUP_THRESHOLD_MB:-3072}"
for arg in "$@"; do
  case "$arg" in
  --dry-run) DRY_RUN=1 ;;
  --quick) QUICK=1 ;;
  --select) SELECT=1 ;;
  # Un argumento mal escrito no puede acabar en una limpieza real.
  *)
    echo "Uso: $0 [--dry-run] [--quick] [--select] (argumento desconocido: $arg)" >&2
    exit 2
    ;;
  esac
done

# Toda la salida queda en un log (útil cuando la terminal se queda a medias).
# En --quick se usa un log aparte y compacto: guarda solo la última pasada.
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}"
if [ "$QUICK" -eq 1 ]; then
  LOG_FILE="$STATE_DIR/fedora-cleanup-quick.log"
  mkdir -p "$STATE_DIR" 2>/dev/null
  if [ "${FEDORA_CLEANUP_LOGGED:-0}" != "1" ]; then
    export FEDORA_CLEANUP_LOGGED=1
    # Solo la última ejecución: el fichero no crece con el timer.
    : >"$LOG_FILE"
    exec > >(tee -a "$LOG_FILE") 2>&1
  fi
else
  LOG_FILE="$STATE_DIR/fedora-cleanup.log"
  if [ "${FEDORA_CLEANUP_LOGGED:-0}" != "1" ]; then
    mkdir -p "$(dirname "$LOG_FILE")" 2>/dev/null
    export FEDORA_CLEANUP_LOGGED=1
    exec > >(tee -a "$LOG_FILE") 2>&1
  fi
fi

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

FREED_START=$(df -B1 --output=avail "$ROOT_FS" 2>/dev/null | tail -1 | tr -d '[:space:]')
[ -z "$FREED_START" ] && FREED_START=0
SEC_MARK=$FREED_START
FREED_TOTAL=0
SEC_LABELS=()
SEC_VALUES=()

# ── Protecciones ────────────────────────────────────────────────────────
# Rutas que jamás se tocan, ni por error de lista.
FORBIDDEN=(
  # Ocarina of Time (CheezyEmu / Lichii)
  "$HOME/.cache/cheezyemu"
  "$HOME/.cache/lichii"
  "$HOME/.local/share/cheezyemu"
  "$HOME/.local/share/cheezyemu-shader-cache"
  "$HOME/.local/share/lichii"
  "$HOME/.config/cheezyemu"
  "$HOME/.config/lichii"
  "$HOME/Games"
  # Cachés de shaders
  "$HOME/.cache/mesa_shader_cache"
  "$HOME/.cache/mesa_shader_cache_db"
  "$HOME/.cache/radv_builtin_shaders"
  "$HOME/.cache/qtshadercache-x86_64-little_endian-lp64"
  "$HOME/.nv"
  "$HOME/.wine/shadercache"
  "$HOME/.local/share/Steam/steamapps/shadercache"
  "$HOME/.cache/nvidia"
  "$HOME/.cache/wuthering-waves"
  # Proton-GE y compat tools (hay juegos que los usan)
  "$HOME/.local/share/Steam/compatibilitytools.d"
  # TTS: piper y su Python de uv
  "$HOME/.local/share/piper-voices"
  "$HOME/.local/share/uv"
  # Binarios globales de MCPs (figma, n8n, wordpress)
  "$HOME/.npm-global"
  # Juegos, navegador y datos
  "$HOME/.local/share/Steam/steamapps/common"
  "$HOME/.local/share/Steam/steamapps/compatdata"
  "$HOME/.var/app/com.usebottles.bottles/data/bottles/bottles"
  "$HOME/.local/share/lutris/games"
  "$HOME/.local/share/lutris/banners"
  "$HOME/.local/share/lutris/coverart"
  "$HOME/.local/share/waydroid"
  "$HOME/.var/app/app.zen_browser.zen"
  "/var/mnt/games-swap"
  "/run/media"
)
# En Fedora Atomic /home es un enlace a /var/home: se comparan ambas formas.
for f in "${FORBIDDEN[@]}"; do
  real=$(realpath -m -- "$f" 2>/dev/null) && [ "$real" != "$f" ] && FORBIDDEN+=("$real")
done

# Nombres que se conservan aunque estén DENTRO de una caché que se vacía
# (p. ej. el mesa_shader_cache de la caché sandbox de un Flatpak).
KEEP=('(' -iname '*shader*' -o -iname '*glcache*' -o -iname '*.dxvk-cache'
  -o -iname 'dxvk_state*' -o -iname 'fozpipelines*' -o -iname '*.foz'
  -o -iname '*cheezyemu*' -o -iname '*lichii*' ')')

human() { numfmt --to=iec --suffix=B "${1:-0}" 2>/dev/null || echo "${1:-0}B"; }
disk_free() { df -B1 --output=avail "$ROOT_FS" 2>/dev/null | tail -1 | tr -d '[:space:]' || echo 0; }
dir_size() {
  local s
  s=$(du -sh "$1" 2>/dev/null | cut -f1)
  echo "${s:-0B}"
}
opencode_running() { pgrep -u "$UID" -f 'opencode' >/dev/null 2>&1; }

is_forbidden() {
  local p="$1" f
  for f in "${FORBIDDEN[@]}"; do
    case "$p" in "$f" | "$f"/*) return 0 ;; esac
  done
  return 1
}

# 0 si dentro de la ruta cuelga algo protegido (nunca se vacía su "padre").
contains_forbidden() {
  local p="$1" f
  for f in "${FORBIDDEN[@]}"; do
    case "$f" in "$p"/*) return 0 ;; esac
  done
  return 1
}

# 0 si el directorio existe, no es un enlace y se puede vaciar.
guard_dir() {
  local label="$1" path="$2" real
  [ -d "$path" ] && [ ! -L "$path" ] || return 1
  real=$(realpath -- "$path" 2>/dev/null) || return 1
  if is_forbidden "$path" || is_forbidden "$real" || contains_forbidden "$real"; then
    echo -e "   ${RED}✗ $label: ruta protegida, omitida${NC}"
    return 1
  fi
}

# Vacía una caché conservando los shaders y lo de Ocarina que contenga.
clear_cache() {
  local label="$1" path="$2" size
  guard_dir "$label" "$path" || return 0
  size=$(dir_size "$path")
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "   [dry-run] $label ($size)"
    return 0
  fi
  echo -ne "   $label ($size)..."
  find "$path" -xdev -mindepth 1 "${KEEP[@]}" -prune -o ! -type d -print0 2>/dev/null |
    xargs -0 -r rm -f -- 2>/dev/null
  # Directorios que quedaron vacíos (rmdir no borra nada que tenga contenido).
  find "$path" -xdev -mindepth 1 "${KEEP[@]}" -prune -o -type d -print0 2>/dev/null |
    sort -rz | xargs -0 -r rmdir --ignore-fail-on-non-empty -- 2>/dev/null
  echo -e " ${GREEN}✓${NC}"
}

# Vacía un directorio entero (papelera, instalaciones viejas, cachés de
# paquetes): borrarlos a medias los dejaría rotos.
wipe_dir() {
  local label="$1" path="$2" size
  guard_dir "$label" "$path" || return 0
  size=$(dir_size "$path")
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "   [dry-run] $label ($size)"
    return 0
  fi
  echo -ne "   $label ($size)..."
  if find "$path" -xdev -mindepth 1 -delete 2>/dev/null; then
    echo -e " ${GREEN}✓${NC}"
  else
    echo -e " ${YELLOW}parcial${NC}"
  fi
}

sec_mark() { SEC_MARK=$(disk_free); }

sec_end() {
  local label="$1" after freed
  after=$(disk_free)
  freed=$((after - SEC_MARK))
  [ "$freed" -lt 0 ] && freed=0
  FREED_TOTAL=$((FREED_TOTAL + freed))
  SEC_LABELS+=("$label")
  SEC_VALUES+=("$freed")
  if [ "$freed" -gt 0 ]; then
    printf "   %-34s %10b\n" "$label" "${GREEN}$(human "$freed")${NC}"
  else
    printf "   %-34s %10s\n" "$label" "0B"
  fi
  SEC_MARK=$after
}

# ── Contraseña: sudo sin contraseña o diálogo gráfico (pkexec) ──────────
has_gui() { command -v pkexec >/dev/null && [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; }

# Ejecuta "$@" como root. Nunca se queda colgado: límite de tiempo y, sin
# forma de autenticar, se omite.
as_root() {
  if sudo -n true 2>/dev/null; then
    timeout 300 sudo -n "$@"
  elif has_gui; then
    echo "   (autoriza el diálogo, máx 5 min)" >&2
    timeout 300 pkexec "$@"
  else
    echo -e "   ${YELLOW}omitido: sin sudo ni sesión gráfica${NC}" >&2
    return 1
  fi
}

# ── 1. Sistema: dnf5, rpm-ostree y coredumps (una sola contraseña) ──────
# Un despliegue pendiente puede ser una capa que no querías (p. ej. un
# 'rpm-ostree install' de más) o una actualización legítima de uupd: por eso
# solo se descarta (cleanup -p) con confirmación explícita y con terminal.

# Versión/diff del pendiente y capas que añade o quita frente al booteado.
pending_deployment_info() {
  rpm-ostree status 2>/dev/null |
    awk '/^Deployments:/{f=1; next} f && /^$/{exit} f' |
    grep -E 'Version:|Diff:' | sed 's/^ */     /'
  command -v jq >/dev/null || return 0
  rpm-ostree status --json 2>/dev/null | jq -r '
    (.deployments[0]["requested-packages"] // []) as $p
    | ([.deployments[] | select(.booted)][0]["requested-packages"] // []) as $b
    | (if ($p - $b) != [] then "     Capas nuevas:   \(($p - $b) | join(" "))" else empty end),
      (if ($b - $p) != [] then "     Capas quitadas: \(($b - $p) | join(" "))" else empty end)'
}

# 0 si hay un despliegue pendiente y aceptas descartarlo (60 s; por defecto, no).
confirm_discard_pending() {
  local rc=0 ans=""
  rpm-ostree status --pending-exit-77 &>/dev/null || rc=$?
  [ "$rc" -eq 77 ] || return 1
  echo -e "   ${YELLOW}Hay un despliegue pendiente (se activa al reiniciar):${NC}"
  pending_deployment_info
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "   [dry-run] se preguntaría si descartarlo (rpm-ostree cleanup -p)"
    return 1
  fi
  if [ ! -t 0 ]; then
    echo -e "   ${YELLOW}sin terminal: se conserva (a mano: 'sudo rpm-ostree cleanup -p')${NC}"
    return 1
  fi
  if ! read -r -t 60 -p "   ¿Descartarlo con 'rpm-ostree cleanup -p'? [s/N] " ans; then
    echo
    return 1
  fi
  [[ "$ans" =~ ^[sSyY]$ ]]
}

cleanup_system() {
  local flags="-bm"
  confirm_discard_pending && flags="-pbm"
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "   [dry-run] dnf5 clean all; rpm-ostree cleanup $flags; coredumps"
    return
  fi
  # shellcheck disable=SC2016  # el guion se expande ya dentro de root
  as_root /bin/bash -c '
    run() { local n="$1"; shift; if "$@" >/dev/null 2>&1; then echo "   $n ✓"; else echo "   $n ✗"; fi; }
    command -v dnf5 >/dev/null && run "dnf5 clean all" dnf5 clean all
    run "rpm-ostree cleanup $1" rpm-ostree cleanup "$1"
    run "coredumps" find /var/lib/systemd/coredump -xdev -mindepth 1 -type f -delete
  ' _ "$flags" ||
    echo -e "   ${YELLOW}incompleto; a mano: sudo rpm-ostree cleanup $flags${NC}"
}

# ── 2. Flatpak sin usar y journal ───────────────────────────────────────
cleanup_flatpak_system() {
  command -v flatpak >/dev/null || return 0
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "   [dry-run] flatpak uninstall --unused -y; flatpak repair --user"
    return
  fi
  timeout 600 flatpak uninstall --unused -y </dev/null 2>&1 | sed 's/^/     /'
  if timeout 600 flatpak repair --user </dev/null &>/dev/null; then
    echo -e "   repair ${GREEN}✓${NC}"
  else
    echo -e "   ${YELLOW}repair omitido${NC}"
  fi
}

cleanup_journal() {
  [ "$DRY_RUN" -eq 1 ] && {
    echo "   [dry-run] journal vacuum 200M"
    return
  }
  journalctl --vacuum-size=200M &>/dev/null && echo -e "   journal <= 200M ${GREEN}✓${NC}" || true
}

# ── 3. ~/.cache ─────────────────────────────────────────────────────────
# Común a --quick y a la pasada completa.
cleanup_user_cache() {
  local p
  for p in ksvg-elements kwin plasmashell thumbnails fontconfig flatpak; do
    clear_cache "~/.cache/$p" "$HOME/.cache/$p"
  done
  for p in libdnf5 uv go-build huggingface Homebrew pnpm tracker3 \
    io.github.kolunmi.Bazaar dotnet48-shims; do
    wipe_dir "~/.cache/$p" "$HOME/.cache/$p"
  done
  # Indexador de Vicinae: se hincha hasta ~450 MB y se reconstruye solo.
  clear_cache "vicinae/file-indexer" "$HOME/.cache/vicinae/file-indexer"
  clear_cache "vicinae/images" "$HOME/.cache/vicinae/images"
  [ "$DRY_RUN" -eq 1 ] || rm -f "$HOME/.cache"/ksycoca6_* "$HOME"/.cache/*.kcache 2>/dev/null
  [ "$DRY_RUN" -eq 1 ] || rm -f "$HOME/.cache/ibus/bus/registry" 2>/dev/null
}

# Solo en la pasada completa.
cleanup_user_cache_full() {
  clear_cache "~/.cache/plasma" "$HOME/.cache/plasma"
  clear_cache "~/.cache/vicinae" "$HOME/.cache/vicinae"
  wipe_dir "~/.cache/codex-runtimes" "$HOME/.cache/codex-runtimes"
  # Contiene los plugins instalados: borrarla en caliente los rompe.
  if opencode_running; then
    echo -e "   ${YELLOW}OpenCode abierto: se conserva ~/.cache/opencode${NC}"
  else
    wipe_dir "~/.cache/opencode" "$HOME/.cache/opencode"
  fi
  clear_cache "~/.cache/tmp" "$HOME/.cache/tmp"
}

# ── 4. Caché VFS de rclone (Drive montado con --vfs-cache-mode full) ────
# Es la causa típica de quedarse a 0 B: un video de Drive se cachea entero en
# ~/.cache/rclone/vfs. Se borran solo ficheros sin actividad reciente (10 min)
# para no cortar una reproducción en curso; rclone los re-descarga si hacen falta.
cleanup_rclone_vfs() {
  local vfs="$HOME/.cache/rclone/vfs"
  is_forbidden "$vfs" && return 0
  [ -d "$vfs" ] || return 0
  local size
  size=$(dir_size "$vfs")
  if [ "$DRY_RUN" -eq 1 ]; then
    echo -e "   [dry-run] rclone vfs ($size, solo ficheros >10 min)"
    return 0
  fi
  echo -ne "   rclone vfs ($size)..."
  find "$vfs" -xdev -type f -mmin +10 -delete 2>/dev/null
  find "$vfs" -xdev -type d -empty -delete 2>/dev/null
  echo -e " ${GREEN}✓${NC}"
}

# ── 5. Cachés sandbox de Flatpak (nunca Zen) ────────────────────────────
cleanup_flatpak_caches() {
  local app
  for app in \
    org.waywallen.waywallen \
    com.brave.Browser \
    com.moonlight_stream.Moonlight \
    io.github.hmlendea.geforcenow-electron \
    dev.lizardbyte.app.Sunshine \
    online.hatsune_miku.tachidesk-vaadinui \
    io.github.frostlinuxdev.Nadare; do
    clear_cache "flatpak:$app" "$HOME/.var/app/$app/cache"
  done
}

# ── 6. Papelera, editores, Steam ────────────────────────────────────────
cleanup_trash() { wipe_dir "Papelera" "$HOME/.local/share/Trash"; }

cleanup_editors() {
  local d
  for d in "Cursor/Cache" "Cursor/Code Cache" "Cursor/GPUCache" "Cursor/logs" \
    "Antigravity IDE/Cache" "Antigravity IDE/CachedData" "Antigravity IDE/GPUCache"; do
    clear_cache "$d" "$HOME/.config/$d"
  done
}

# Solo caché y registros: nunca Cookies, sesión ni los clientes de Discord.
cleanup_discord() {
  local d
  for d in "Cache" "Code Cache" "logs" "GPUPersistentCache" "Shared Dictionary"; do
    wipe_dir "Discord/$d" "$HOME/.config/discord/$d"
  done
}

# steamapps/shadercache no se toca. Tampoco Steam/package (manifiesto).
cleanup_steam() {
  local root="$HOME/.local/share/Steam"
  # Proton-GE se conserva: hay juegos que lo usan (ver FORBIDDEN).
  wipe_dir "Steam runtime.old" "$root/ubuntu12_32/steam-runtime.old"
  clear_cache "Steam htmlcache" "$root/config/htmlcache"
}

# ── 7. Bottles y Wine ───────────────────────────────────────────────────
# La caché de cada botella (bottles/<nombre>/cache) son shaders: no se toca.
cleanup_bottles() {
  local b="$HOME/.var/app/com.usebottles.bottles"
  wipe_dir "Bottles temp" "$b/data/bottles/temp"
  wipe_dir "Bottles templates" "$b/data/bottles/templates"
  clear_cache "Bottles cache" "$b/cache"
}

cleanup_bottles_runners() {
  local bbase="$HOME/.var/app/com.usebottles.bottles/data/bottles" y r name used=""
  [ -d "$bbase/runners" ] || return 0
  # De una botella en ruta externa no se puede leer el runner: no se toca nada.
  if compgen -G "$bbase/bottles/*/placeholder.yml" >/dev/null; then
    echo -e "   ${YELLOW}hay botellas en rutas externas: se conservan los runners${NC}"
    return 0
  fi
  for y in "$bbase"/bottles/*/bottle.yml; do
    [ -f "$y" ] || continue
    r=$(sed -n 's/^Runner:[[:space:]]*//p' "$y" 2>/dev/null)
    [ -n "$r" ] && used="$used $r"
  done
  echo -e "   ${YELLOW}Runners en uso:${NC}${used:- (ninguno)}"
  for r in "$bbase/runners"/*; do
    [ -d "$r" ] && [ ! -L "$r" ] || continue
    name=$(basename "$r")
    case " $used " in *" $name "*) continue ;; esac
    if [ "$DRY_RUN" -eq 1 ]; then
      echo "   [dry-run] runner sin usar $name ($(dir_size "$r"))"
      continue
    fi
    echo -ne "   runner sin usar $name ($(dir_size "$r"))..."
    if rm -rf -- "$r" 2>/dev/null; then echo -e " ${GREEN}✓${NC}"; else echo -e " ${YELLOW}parcial${NC}"; fi
  done
}

cleanup_wine() {
  local u
  clear_cache "Wine windows/temp" "$HOME/.wine/drive_c/windows/temp"
  for u in "$HOME"/.wine/drive_c/users/*/; do
    [ -d "$u" ] && clear_cache "Wine Temp de $(basename "$u")" "${u}Temp"
  done
  wipe_dir "Wine cache (instaladores)" "$HOME/.cache/wine"
}

# El runtime de Lutris se re-descarga; solo se borra con Lutris cerrado.
cleanup_lutris_runtime() {
  if pgrep -u "$UID" -x lutris >/dev/null 2>&1; then
    echo -e "   ${YELLOW}Lutris abierto: se conserva el runtime${NC}"
    return 0
  fi
  wipe_dir "Lutris runtime" "$HOME/.local/share/lutris/runtime"
}

# ── 8. Gestores de paquetes y compilación ───────────────────────────────
cleanup_pkg_managers() {
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "   [dry-run] npm/pip/bun/go/nuget cache"
  else
    command -v npm >/dev/null && npm cache clean --force &>/dev/null && echo -e "   npm ${GREEN}✓${NC}" || true
    command -v pip3 >/dev/null && pip3 cache purge &>/dev/null && echo -e "   pip ${GREEN}✓${NC}" || true
    command -v bun >/dev/null && bun pm cache rm &>/dev/null && echo -e "   bun ${GREEN}✓${NC}" || true
    command -v go >/dev/null && go clean -modcache &>/dev/null && echo -e "   go modcache ${GREEN}✓${NC}" || true
    command -v dotnet >/dev/null && dotnet nuget locals all --clear &>/dev/null && echo -e "   nuget ${GREEN}✓${NC}" || true
  fi
  # 'npm cache clean' no borra _npx ni _logs; NuGet puede quedar sin dotnet.
  wipe_dir "npm _npx" "$HOME/.npm/_npx"
  wipe_dir "npm _logs" "$HOME/.npm/_logs"
  wipe_dir "NuGet packages" "$HOME/.nuget/packages"
  wipe_dir "NuGet cache" "$HOME/.local/share/NuGet"
}

cleanup_rust_caches() {
  local avante="${XDG_DATA_HOME:-$HOME/.local/share}/nvim/lazy/avante.nvim"
  local module lib runtime_ok=1
  if pgrep -u "$UID" -x cargo >/dev/null || pgrep -u "$UID" -x rustc >/dev/null; then
    echo -e "   ${YELLOW}Cargo/Rustc activo: se conservan las cachés de compilación${NC}"
    return 0
  fi
  if [ -d "$avante/target/release" ] && [ ! -L "$avante/lua" ]; then
    # El plugin usa las copias de lua/, no los archivos de target/release.
    for module in tokenizers templates repo_map html2md; do
      lib="$avante/lua/avante_$module.so"
      if [ ! -f "$lib" ] || [ ! -s "$lib" ] || [ -L "$lib" ]; then
        runtime_ok=0
        break
      fi
    done
    [ "$runtime_ok" -eq 1 ] && wipe_dir "Avante (compilación Rust)" "$avante/target/release"
  fi
  # Cargo vuelve a extraer las fuentes desde los .crate.
  wipe_dir "Cargo (fuentes extraídas)" "${CARGO_HOME:-$HOME/.cargo}/registry/src"
}

# Sesiones viejas de agentes ACP (claude/codex): cada una guarda su propio
# binario. Solo se borran las sin actividad en 7 días.
cleanup_delta_acp() {
  local base="$HOME/.local/share/delta/acp" a d
  [ -d "$base" ] || return 0
  wipe_dir "delta acp npm-cache" "$base/npm-cache"
  for a in claude-acp codex-acp; do
    for d in "$base/$a"/agent-*; do
      [ -d "$d" ] && [ ! -L "$d" ] || continue
      [ -n "$(find "$d" -xdev -mtime -7 -print -quit 2>/dev/null)" ] && continue
      wipe_dir "delta $(basename "$a")/$(basename "$d")" "$d"
    done
  done
}

# Compacta dotfiles y submódulos de workspace; no toca el árbol de trabajo.
cleanup_git_gc() {
  local repo
  if pgrep -u "$UID" -x git >/dev/null 2>&1; then
    echo -e "   ${YELLOW}git activo: se omite gc${NC}"
    return 0
  fi
  for repo in "$HOME/dotfiles-dizzi" "$HOME/workspace"; do
    [ -d "$repo/.git" ] || continue
    if [ "$DRY_RUN" -eq 1 ]; then
      echo "   [dry-run] git gc $repo"
      continue
    fi
    if git -C "$repo" gc --prune=now --quiet 2>/dev/null; then
      echo -e "   git gc $(basename "$repo") ${GREEN}✓${NC}"
    else
      echo -e "   ${YELLOW}git gc $(basename "$repo") falló${NC}"
    fi
    [ "$repo" = "$HOME/workspace" ] &&
      git -C "$repo" submodule foreach --recursive 'git gc --prune=now --quiet' 2>/dev/null
  done
}

# ── 9. Hermes / Codex: restos, cachés y versiones viejas ────────────────
cleanup_hermes_leftovers() {
  local d
  for d in "$HOME"/.hermes/.hermes-clone-*; do
    [ -d "$d" ] || continue
    if pgrep -u "$UID" -f 'hermes-agent|hermes.*install' >/dev/null 2>&1; then
      echo -e "   ${YELLOW}Hermes activo: se conserva $d${NC}"
      continue
    fi
    wipe_dir "hermes:$(basename "$d")" "$d"
  done
  [ "$DRY_RUN" -eq 1 ] || find "$HOME/.hermes/logs" -maxdepth 1 -type f -name '*.log' -delete 2>/dev/null
}

# Cachés de paquetes: se vuelven a descargar cuando hagan falta.
cleanup_hermes_caches() {
  local p
  for p in pnpm uv; do
    wipe_dir "hermes cache:$p" "$HOME/.hermes/cache/$p"
  done
  [ "$DRY_RUN" -eq 1 ] || rm -rf "$HOME/.hermes/cache/spillover" 2>/dev/null
}

# Borra los entornos Python que facts.json ya no referencia (los deja
# 'hermes update'). El activo se conserva siempre.
cleanup_hermes_stale_envs() {
  local facts envdir active e
  for facts in "$HOME"/.hermes/installs/*/facts.json; do
    [ -f "$facts" ] || continue
    envdir="$(dirname "$facts")/environments"
    [ -d "$envdir" ] || continue
    active=$(grep -o 'environments/[0-9a-fA-F-]\{16,\}' "$facts" 2>/dev/null | head -1 | cut -d/ -f2)
    if [ -z "$active" ]; then
      echo -e "   ${YELLOW}hermes envs: no se pudo leer el activo, se omite${NC}"
      continue
    fi
    for e in "$envdir"/*; do
      [ -d "$e" ] || continue
      [ "$(basename "$e")" = "$active" ] && continue
      is_forbidden "$e" && continue
      local size
      size=$(dir_size "$e")
      if [ "$DRY_RUN" -eq 1 ]; then
        echo -e "   [dry-run] hermes env obsoleto $(basename "$e") ($size)"
      else
        echo -ne "   hermes env obsoleto $(basename "$e") ($size)..."
        if rm -rf "$e" 2>/dev/null; then echo -e " ${GREEN}✓${NC}"; else echo -e " ${YELLOW}parcial${NC}"; fi
      fi
    done
  done
}

# Releases del app-server de Codex: solo se conserva el de 'current'.
cleanup_codex_old_releases() {
  local base="$HOME/.codex/packages/app-server-daemon" cur r
  [ -d "$base/releases" ] || return 0
  cur=$(readlink -f "$base/current" 2>/dev/null || true)
  [ -n "$cur" ] || {
    echo -e "   ${YELLOW}codex: 'current' no resuelve, se omite${NC}"
    return 0
  }
  for r in "$base/releases"/*; do
    [ -d "$r" ] || continue
    [ "$(readlink -f "$r")" = "$cur" ] && continue
    if pgrep -u "$UID" -f "$(basename "$r")" >/dev/null 2>&1; then
      echo -e "   ${YELLOW}codex: $(basename "$r") en uso, se conserva${NC}"
      continue
    fi
    wipe_dir "codex $(basename "$r")" "$r"
  done
}

# ── 10. OpenCode: VACUUM / WIPE (solo si eliges) ────────────────────────
prune_opencode() {
  local oc_share="$HOME/.local/share/opencode" db mode wipe=0
  [ -d "$oc_share" ] || return 0
  echo "   OpenCode ocupa $(dir_size "$oc_share")"
  # Con OpenCode abierto la BD está en uso: VACUUM/WAL fallan y borrar
  # snapshot o shell puede romper la sesión activa.
  if opencode_running; then
    echo -e "   ${YELLOW}OpenCode abierto: se omite (ciérralo para compactar)${NC}"
    return 0
  fi
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "   [dry-run] se preguntaría: VACUUM / WIPE / nada"
    return 0
  fi
  if [ ! -t 0 ]; then
    echo -e "   ${YELLOW}sin terminal: omitido${NC}"
    return 0
  fi
  echo "   [v] VACUUM: compacta y conserva historial   [w] WIPE: borra sesiones   [n] nada"
  read -r -p "   Elige [v/w/n]: " mode || mode=n
  case "$mode" in
  v | V) ;;
  w | W) wipe=1 ;;
  *)
    echo -e "   ${YELLOW}OpenCode: omitido${NC}"
    return 0
    ;;
  esac
  for db in "$oc_share"/*.db; do
    [ -f "$db" ] || continue
    echo -ne "   $(basename "$db"):"
    python3 -I -c '
import sqlite3, sys
try:
    con = sqlite3.connect(sys.argv[1])
    con.execute("PRAGMA wal_checkpoint(TRUNCATE)")
    if sys.argv[2] == "1":
        tables = {r[0] for r in con.execute("select name from sqlite_master where type=?", ("table",))}
        if {"session", "event_sequence"} <= tables:
            con.execute("PRAGMA foreign_keys = ON")
            con.execute("DELETE FROM session")
            con.execute("DELETE FROM event_sequence")
            con.commit()
            print(" sesiones borradas,", end="")
        else:
            print(" WIPE no disponible (cambió el esquema), nada borrado,", end="")
    con.execute("VACUUM")
    con.close()
    print(" compactada")
except Exception as e:
    print(" ERROR:", e)
' "$db" "$wipe"
  done
  wipe_dir "OpenCode log" "$oc_share/log"
  wipe_dir "OpenCode snapshot" "$oc_share/snapshot"
  wipe_dir "OpenCode session_diff" "$oc_share/storage/session_diff"
  wipe_dir "OpenCode cache packages" "$HOME/.cache/opencode/packages"
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "   [dry-run] OpenCode shell (salidas > 14 días)"
  else
    find "$oc_share/shell" -xdev -type f -mtime +14 -delete 2>/dev/null
  fi
}

# ── 11. Enlaces rotos, Docker, rollback, ujust y /boot ──────────────────
cleanup_stale_symlinks() {
  local l count=0
  for l in "$HOME/result" "$HOME/.nix-defexpr"; do
    [ -L "$l" ] && [ ! -e "$l" ] || continue
    count=$((count + 1))
    if [ "$DRY_RUN" -eq 1 ]; then
      echo "   [dry-run] enlace roto $(basename "$l")"
    else
      rm -f -- "$l" && echo -e "   enlace roto $(basename "$l") ${GREEN}✓${NC}"
    fi
  done
  [ "$count" -eq 0 ] && echo -e "   ${GREEN}sin enlaces rotos${NC}"
}

cleanup_docker() {
  if ! command -v docker >/dev/null || ! docker info &>/dev/null; then
    echo "   docker no disponible"
    return 0
  fi
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "   [dry-run] docker system prune -a -f"
    return
  fi
  # Sin --volumes a propósito: ahí viven las bases de datos.
  if docker system prune -a -f &>/dev/null; then
    echo -e "   docker prune ${GREEN}✓${NC}"
  else
    echo -e "   ${YELLOW}docker prune falló${NC}"
  fi
}

# Solo volúmenes anónimos (nombre de 64 hex) que ningún contenedor use.
# Los volúmenes con nombre (bases de datos, HTML subido) no se tocan.
cleanup_podman_anon_volumes() {
  if ! command -v podman >/dev/null 2>&1; then
    echo "   podman no disponible"
    return 0
  fi
  local v n=0
  while IFS= read -r v; do
    [ -n "$v" ] || continue
    if [ -n "$(podman ps -a --filter "volume=$v" -q 2>/dev/null)" ]; then
      echo -e "   ${YELLOW}volumen anónimo en uso: ${v:0:12}…${NC}"
      continue
    fi
    if [ "$DRY_RUN" -eq 1 ]; then
      echo "   [dry-run] podman volume rm ${v:0:12}…"
    elif podman volume rm "$v" &>/dev/null; then
      echo -e "   volumen anónimo ${v:0:12}… ${GREEN}✓${NC}"
    else
      echo -e "   ${YELLOW}no se pudo borrar ${v:0:12}…${NC}"
    fi
    n=$((n + 1))
  done < <(podman volume ls --format '{{.Name}}' 2>/dev/null | grep -E '^[0-9a-f]{64}$')
  [ "$n" -eq 0 ] && echo -e "   ${GREEN}sin volúmenes anónimos${NC}"
  return 0
}

# Versiones de los despliegues: $1 = booted | rollback
deployment_versions() {
  rpm-ostree status --json 2>/dev/null | python3 -I -c '
import json, sys
want = sys.argv[1]
for d in json.load(sys.stdin).get("deployments", []):
    kind = "booted" if d.get("booted") else "staged" if d.get("staged") else "rollback"
    if kind == want:
        print(d.get("version"))
' "$1" 2>/dev/null
}

cleanup_rpm_ostree_rollback() {
  local current rollback ans=""
  current=$(deployment_versions booted)
  rollback=$(deployment_versions rollback)
  if [ -z "$rollback" ]; then
    echo -e "   ${GREEN}sin rollback deployment${NC}"
    return 0
  fi
  echo -e "   Actual: ${GREEN}$current${NC} | Rollback: ${YELLOW}$rollback${NC}"
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "   [dry-run] se preguntaría si borrarlo (rpm-ostree cleanup -r)"
    return 0
  fi
  if [ ! -t 0 ]; then
    echo -e "   ${YELLOW}sin terminal: se conserva${NC}"
    return 0
  fi
  read -r -p "   ¿Eliminar rollback? [s/N] " ans || ans=""
  if [[ ! "$ans" =~ ^[sSyY]$ ]]; then
    echo -e "   ${YELLOW}conservado${NC}"
    return 0
  fi
  if as_root rpm-ostree cleanup -r; then
    echo -e "   rollback eliminado ${GREEN}✓${NC}"
  else
    echo -e "   ${YELLOW}no se eliminó${NC}"
  fi
}

cleanup_ujust() {
  command -v ujust >/dev/null || return 0
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "   [dry-run] ujust clean-system (podman images, flatpak, brew)"
    return
  fi
  timeout 900 ujust clean-system </dev/null 2>&1 | sed 's/^/     /' ||
    echo -e "   ${YELLOW}ujust clean-system terminó con errores${NC}"
}

# ncdu es interactivo: va directo a la terminal y sin límite de tiempo.
offer_clean_boot() {
  local ans=""
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "   [dry-run] se preguntaría si abrir ncdu en /boot"
    return 0
  fi
  if [ ! -t 0 ]; then
    echo -e "   ${YELLOW}sin terminal: omitido${NC}"
    return 0
  fi
  read -r -p "   ¿Limpiar /boot a mano con ncdu? [s/N] " ans || ans=""
  if [[ ! "$ans" =~ ^[sSyY]$ ]]; then
    echo -e "   ${YELLOW}omitido${NC}"
    return 0
  fi
  if sudo -n true 2>/dev/null; then
    # shellcheck disable=SC2024  # redirigir como usuario es lo que se quiere
    sudo -n TERM=xterm-256color /usr/bin/ncdu /boot </dev/tty >/dev/tty
  elif has_gui; then
    pkexec /usr/bin/env TERM=xterm-256color /usr/bin/ncdu /boot </dev/tty >/dev/tty
  else
    ls -la /boot
  fi
}

# ── 12. Informes (no borran nada) ───────────────────────────────────────
PROTECTED_GAMES="Hollow Knight Hollow Knight Silksong"

report_bottles_space() {
  local bbase="$HOME/.var/app/com.usebottles.bottles/data/bottles" y g name gname mark
  [ -d "$bbase" ] || return 0
  echo -e "\n${BLUE}═══════════ Bottles: ocupación ═══════════${NC}"
  printf "   %-42s %10s\n" "Bottles total" "$(dir_size "$bbase")"
  for y in "$bbase"/bottles/*/; do
    [ -d "$y" ] || continue
    name=$(basename "$y")
    printf "   %-42s %10s\n" "  botella: $name" "$(dir_size "$y")"
    for g in "$y"drive_c/Games/*/; do
      [ -d "$g" ] || continue
      gname=$(basename "$g")
      case " $PROTECTED_GAMES " in *" $gname "*) mark="[PROTEGIDO]" ;; *) mark="" ;; esac
      printf "     %-40s %10s %s\n" "$gname" "$(dir_size "$g")" "$mark"
    done
  done
}

report_var_space() {
  local vard="$HOME/.var/app" p bytes
  [ -d "$vard" ] || return 0
  echo -e "\n${BLUE}═══════════ ~/.var/app: ocupación (> 100 MB) ═══════════${NC}"
  printf "   %-42s %10s\n" "Apps flatpak (datos)" "$(dir_size "$vard")"
  for p in "$vard"/*/; do
    [ -d "$p" ] || continue
    bytes=$(du -sb "$p" 2>/dev/null | cut -f1)
    [ "${bytes:-0}" -ge 104857600 ] || continue
    printf "   %-42s %10s\n" "  $(basename "$p")" "$(human "$bytes")"
  done
}

report_only() {
  echo -e "\n${BLUE}══ Solo informe (no se borra nada) ══${NC}"
  printf "   %-34s %10s\n" "Shaders de Ocarina (CheezyEmu)" "$(dir_size "$HOME/.cache/cheezyemu")"
  printf "   %-34s %10s\n" "Shaders de Steam" "$(dir_size "$HOME/.local/share/Steam/steamapps/shadercache")"
  printf "   %-34s %10s\n" "Zen Browser" "$(dir_size "$HOME/.var/app/app.zen_browser.zen")"
  printf "   %-34s %10s\n" "Steam (juegos)" "$(dir_size "$HOME/.local/share/Steam/steamapps/common")"
  printf "   %-34s %10s\n" "Waydroid" "$(dir_size "$HOME/.local/share/waydroid")"
  printf "   %-34s %10s\n" "/var/log/wtmp" "$(dir_size /var/log/wtmp)"
}

print_summary() {
  local now delta
  now=$(disk_free)
  delta=$((now - FREED_START))
  [ "$delta" -lt 0 ] && delta=0
  echo -e "\n${BLUE}═══════════ ESPACIO ═══════════${NC}"
  for i in "${!SEC_LABELS[@]}"; do
    printf "    %-38s %10s\n" "${SEC_LABELS[$i]}" "$(human "${SEC_VALUES[$i]}")"
  done
  printf "    %-38s %10s\n" "Suma por secciones" "$(human "$FREED_TOTAL")"
  printf "    %-38s %10b\n" "LIBERADO REAL (delta disco)" "${GREEN}$(human "$delta")${NC}"
  printf "    %-38s %10s\n" "Libre antes" "$(human "$FREED_START")"
  printf "    %-38s %10s\n" "Libre ahora" "$(human "$now")"
  df -h "$ROOT_FS" | sed -n '1,2p'
}

# ── Limpieza selectiva (--select): casillas con gum ─────────────────────
# Cada elemento apunta a un tipo y una ruta; solo se ejecuta lo marcado.
SEL_KIND=()
SEL_PATH=()
SEL_LABEL=()

add_select_item() {
  local i=$((${#SEL_LABEL[@]} + 1))
  SEL_KIND[$i]="$1"
  SEL_PATH[$i]="$2"
  SEL_LABEL[$i]="$3"
}

# Añade directorios de proyecto (node_modules, .next, bin/obj/dist...) con su tamaño.
selective_add_dirs() {
  local root="$1" depth="$2"
  shift 2
  local names=() d rel
  [ -d "$root" ] || return 0
  for d in "$@"; do names+=(-name "$d" -o); done
  unset 'names[${#names[@]}-1]'
  while IFS= read -r d; do
    [ -n "$d" ] || continue
    # Menos de 1 MB no merece una casilla (ruido en el menú).
    [ "$(du -sx --block-size=1 "$d" 2>/dev/null | cut -f1)" -ge 1048576 ] || continue
    rel="${d#"$HOME/workspace"/}"
    add_select_item wipe "$d" "$rel — $(dir_size "$d")"
  done < <(find "$root" -maxdepth "$depth" -type d \( "${names[@]}" \) -prune -print 2>/dev/null | sort)
}

selective_build_menu() {
  SEL_KIND=()
  SEL_PATH=()
  SEL_LABEL=()
  selective_add_dirs "$HOME/workspace" 4 node_modules .next
  selective_add_dirs "$HOME/workspace/MultiPresence" 4 bin obj dist
  local p
  for p in "$HOME/.local/share/pnpm/store" "$HOME/.cache/node" "$HOME/.cache/uv"; do
    [ -d "$p" ] || continue
    case "$p" in
    */pnpm/store) add_select_item wipe "$p" "pnpm store — $(dir_size "$p") (se re-descarga)" ;;
    *) add_select_item wipe "$p" "${p#"$HOME"/} — $(dir_size "$p")" ;;
    esac
  done
  add_select_item git_gc "" "git gc en dotfiles-dizzi y workspace"
  if command -v podman >/dev/null 2>&1 &&
    podman volume ls --format '{{.Name}}' 2>/dev/null | grep -qE '^[0-9a-f]{64}$'; then
    add_select_item podman_anon "" "Podman: volúmenes anónimos (conserva los nombrados)"
  fi
}

# Muestra el menú (ESPACIO alterna, ENTER confirma) y devuelve las líneas marcadas.
selective_pick() {
  local i line
  local lines=()
  [ "${#SEL_LABEL[@]}" -gt 0 ] || {
    echo "   Nada que ofrecer." >&2
    return 1
  }
  for i in "${!SEL_LABEL[@]}"; do
    lines+=("$i  ${SEL_LABEL[$i]}")
  done
  # La salida de gum va a /dev/tty para no mezclarse con el tee del log.
  gum choose --no-limit --ordered --height 20 \
    --header "Limpieza selectiva: x marca/desmarca · ENTER ejecuta (+ limpieza general) · ESC cancela" \
    --cursor "▸ " --selected-prefix "✓ " --unselected-prefix "○ " \
    "${lines[@]}" </dev/tty 2>/dev/tty
}

selective_run() {
  local selected idx kind path label line
  selected=$(selective_pick) || {
    echo -e "   ${YELLOW}selección cancelada${NC}"
    return 0
  }
  [ -n "$selected" ] || {
    echo -e "   ${YELLOW}nada seleccionado${NC}"
    return 0
  }
  sec_mark
  echo -e "\n${BLUE}Limpieza selectiva${NC}"
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    idx="${line%% *}"
    [ -n "${SEL_KIND[$idx]:-}" ] || continue
    kind="${SEL_KIND[$idx]}"
    path="${SEL_PATH[$idx]}"
    label="${SEL_LABEL[$idx]}"
    printf '   → %s\n' "$label"
    case "$kind" in
    wipe) wipe_dir "$label" "$path" ;;
    git_gc) cleanup_git_gc; SEL_GIT_DONE=1 ;;
    podman_anon) cleanup_podman_anon_volumes ;;
    *) echo -e "   ${YELLOW}tipo desconocido: $kind${NC}" ;;
    esac
  done <<<"$selected"
  sec_end "selección"
}

# Restaurar dependencias de MCP en ~/.npm-global y ~/.cargo/env.
restore_dependencies() {
  [ "$DRY_RUN" -eq 1 ] && return 0
  echo -e "\n${BLUE}Dependencias MCP y entorno${NC}"

  # 1. Asegurar ~/.cargo/env (referenciado en ~/.bashrc línea 37)
  mkdir -p "$HOME/.cargo" 2>/dev/null || true
  if touch "$HOME/.cargo/env" 2>/dev/null; then
    echo -e "   ~/.cargo/env ${GREEN}✓${NC}"
  else
    echo -e "   ${YELLOW}no se pudo crear ~/.cargo/env${NC}"
  fi

  # 2. Asegurar paquetes globales de figma, n8n y wordpress en ~/.npm-global
  command -v npm >/dev/null 2>&1 || return 0
  mkdir -p "$HOME/.npm-global"

  if [ ! -x "$HOME/.npm-global/bin/figma-developer-mcp" ]; then
    echo -ne "   reinstalando figma-developer-mcp..."
    NPM_CONFIG_PREFIX="$HOME/.npm-global" npm install -g figma-developer-mcp &>/dev/null && echo -e " ${GREEN}✓${NC}" || echo -e " ${YELLOW}⚠${NC}"
  else
    echo -e "   figma-developer-mcp ${GREEN}✓${NC}"
  fi

  if [ ! -f "$HOME/.npm-global/lib/node_modules/n8n-mcp/dist/mcp/stdio-wrapper.js" ]; then
    echo -ne "   reinstalando n8n-mcp..."
    NPM_CONFIG_PREFIX="$HOME/.npm-global" npm install -g n8n-mcp &>/dev/null && echo -e " ${GREEN}✓${NC}" || echo -e " ${YELLOW}⚠${NC}"
  else
    echo -e "   n8n-mcp ${GREEN}✓${NC}"
  fi

  if [ ! -x "$HOME/.npm-global/bin/mcp-wordpress" ]; then
    echo -ne "   reinstalando mcp-wordpress..."
    NPM_CONFIG_PREFIX="$HOME/.npm-global" npm install -g mcp-wordpress &>/dev/null && echo -e " ${GREEN}✓${NC}" || echo -e " ${YELLOW}⚠${NC}"
  else
    echo -e "   mcp-wordpress ${GREEN}✓${NC}"
  fi
  opencode service restart
}

# ── Main ────────────────────────────────────────────────────────────────
[ "$(id -u)" -eq 0 ] && {
  echo -e "${RED}No ejecutar como root.${NC}"
  exit 1
}

free_mb() { echo $(($(disk_free) / 1048576)); }

# Mide cuánto libera un paso: step "etiqueta" "Título" función...
step() {
  local label="$1" title="$2" fn
  shift 2
  sec_mark
  echo -e "\n${BLUE}$title${NC}"
  for fn in "$@"; do "$fn"; done
  sec_end "$label"
}

# Modo selectivo (--select): ejecuta extras marcados y continúa con la pasada completa.
if [ "$SELECT" -eq 1 ]; then
  if [ "$QUICK" -eq 1 ]; then
    echo -e "${RED}--select y --quick son excluyentes.${NC}" >&2
    exit 2
  fi
  if ! command -v gum >/dev/null 2>&1; then
    echo -e "${RED}--select necesita 'gum' (ujust o brew install gum).${NC}" >&2
    exit 1
  fi
  if [ ! -t 0 ]; then
    echo -e "${RED}--select necesita una terminal interactiva.${NC}" >&2
    exit 2
  fi
  echo -e "${YELLOW}═══ Limpieza selectiva (extras) ═══${NC}"
  selective_build_menu
  selective_run
  echo ""
fi

# Modo rápido (timer de cada minuto): barato y con guarda de presión.
if [ "$QUICK" -eq 1 ]; then
  restore_dependencies
  FREE_MB=$(free_mb)
  if [ "$FREE_MB" -ge "$QUICK_THRESHOLD_MB" ]; then
    echo "[$(date '+%F %T')] quick: ${FREE_MB} MB libres (>= ${QUICK_THRESHOLD_MB} MB), nada que hacer"
    exit 0
  fi
  echo -e "${YELLOW}[$(date '+%F %T')] quick: ${FREE_MB} MB libres → limpiando cachés${NC}"
  step "~/.cache" "~/.cache (lista blanca)" cleanup_user_cache
  step "rclone vfs" "rclone VFS" cleanup_rclone_vfs
  step "flatpak caches" "Cachés Flatpak (sin Zen)" cleanup_flatpak_caches
  step "hermes caches" "Cachés de paquetes Hermes" cleanup_hermes_caches
  print_summary
  exit 0
fi

[ "$DRY_RUN" -eq 1 ] && echo -e "${YELLOW}MODO DRY-RUN: no se borra nada${NC}"

echo -e "${YELLOW}═══ Bazzite — Limpieza completa ═══${NC}"
echo "Libre al inicio: $(human "$FREED_START")"
echo "Log: $LOG_FILE"

step "sistema" "Sistema: dnf5, rpm-ostree, coredumps" cleanup_system
step "flatpak" "Flatpak sin usar" cleanup_flatpak_system
step "journal" "Journal" cleanup_journal
step "~/.cache" "~/.cache" cleanup_user_cache cleanup_user_cache_full
step "rclone vfs" "rclone VFS" cleanup_rclone_vfs
step "flatpak caches" "Cachés Flatpak (sin Zen)" cleanup_flatpak_caches
step "papelera" "Papelera" cleanup_trash
step "editores" "Editores y Discord" cleanup_editors cleanup_discord
step "steam" "Steam (sin shaders)" cleanup_steam
step "bottles/wine" "Bottles y Wine" cleanup_bottles cleanup_bottles_runners cleanup_wine cleanup_lutris_runtime
if [ "$SEL_GIT_DONE" -eq 1 ]; then
  step "paquetes" "Gestores de paquetes" cleanup_pkg_managers cleanup_rust_caches cleanup_delta_acp
else
  step "paquetes" "Gestores de paquetes" cleanup_pkg_managers cleanup_rust_caches cleanup_delta_acp cleanup_git_gc
fi
step "hermes/codex" "Hermes / Codex" \
  cleanup_hermes_leftovers cleanup_hermes_caches cleanup_hermes_stale_envs cleanup_codex_old_releases
step "opencode" "OpenCode" prune_opencode
step "enlaces" "Enlaces rotos" cleanup_stale_symlinks
step "docker" "Docker" cleanup_docker
step "rollback" "rpm-ostree rollback" cleanup_rpm_ostree_rollback
step "ujust" "ujust clean-system" cleanup_ujust
step "boot" "/boot" offer_clean_boot
restore_dependencies

report_bottles_space
report_var_space
report_only
print_summary

echo -e "\n${GREEN}✓ Limpieza completada${NC}"
echo -e "${YELLOW}Shaders, Ocarina, Zen y juegos intactos.${NC}"
echo "Log: $LOG_FILE"
