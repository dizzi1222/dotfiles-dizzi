#!/bin/bash
# webview2.sh — helper para instalar WebView2 Evergreen en prefijos Proton
# Se puede reutilizar desde la shell:
#   source ~/scripts/lib/webview2.sh
#   install_webview2_prefix 5019180   # Epic Seven / STOVE
#
# Requiere Steam/Proton y Protontricks (nativo o Flatpak). Para lanzar el
# juego con WebView2 en Wine/Proton, usa en opciones de lanzamiento de Steam:
#   WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS="--no-sandbox --disable-gpu" %command%

install_webview2_prefix() {
  local appid="${1:-}"
  local installer="${2:-$HOME/Descargas/MicrosoftEdgeWebView2RuntimeInstallerX64.exe}"
  local guid='{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}'
  local pv="${WEBVIEW2_PV:-159.0.4402.78}"
  local detected key value_dir
  local -a launch_cmd protontricks_cmd

  if [ -z "$appid" ]; then
    echo "Uso: install_webview2_prefix <APPID> [ruta_instalador.exe]" >&2
    return 1
  fi

  if command -v protontricks-launch >/dev/null 2>&1 &&
    command -v protontricks >/dev/null 2>&1; then
    launch_cmd=(protontricks-launch)
    protontricks_cmd=(protontricks)
  elif command -v flatpak >/dev/null 2>&1 &&
    { flatpak info --system com.github.Matoking.protontricks >/dev/null 2>&1 ||
      flatpak info --user com.github.Matoking.protontricks >/dev/null 2>&1; }; then
    launch_cmd=(flatpak run --command=protontricks-launch com.github.Matoking.protontricks)
    protontricks_cmd=(flatpak run --command=protontricks com.github.Matoking.protontricks)
  else
    echo "  ⚠️  Protontricks no está instalado (nativo ni Flatpak)." >&2
    return 1
  fi

  if [ ! -f "$installer" ]; then
    mkdir -p "$(dirname "$installer")"
    echo "  Descargando WebView2 Evergreen Standalone Installer x64..."
    if ! curl -fL --retry 3 -o "$installer" \
      "https://go.microsoft.com/fwlink/?linkid=2124701"; then
      echo "  ⚠️  No se pudo descargar el instalador de WebView2." >&2
      return 1
    fi
  fi

  echo "  Instalando WebView2 en el prefijo $appid..."
  if ! "${launch_cmd[@]}" --appid "$appid" "$installer" /silent /install; then
    echo "  ⚠️  Falló el instalador de WebView2 (prueba sin /silent /install)." >&2
    return 1
  fi

  # Las comillas simples son intencionales: $WINEPREFIX se expande dentro del
  # shell que ejecuta Protontricks, no en este script.
  # shellcheck disable=SC2016
  detected=$("${protontricks_cmd[@]}" -c \
    'ls "$WINEPREFIX/drive_c/Program Files (x86)/Microsoft/EdgeWebView/Application" 2>/dev/null | grep -E "^[0-9]+(\\.[0-9]+)+$" | sort -V | tail -n1' \
    "$appid" 2>/dev/null | tr -d '\r' | tail -n1 || true)
  [ -n "$detected" ] && pv="$detected"

  value_dir="C:\\Program Files (x86)\\Microsoft\\EdgeWebView\\Application\\$pv"
  for key in \
    "HKCU\\Software\\Microsoft\\EdgeUpdate\\Clients\\$guid" \
    "HKCU\\Software\\WOW6432Node\\Microsoft\\EdgeUpdate\\Clients\\$guid" \
    "HKLM\\Software\\Microsoft\\EdgeUpdate\\Clients\\$guid" \
    "HKLM\\Software\\WOW6432Node\\Microsoft\\EdgeUpdate\\Clients\\$guid"; do
    if ! "${protontricks_cmd[@]}" -c \
      "wine reg add '$key' /v pv /t REG_SZ /d '$pv' /f" "$appid"; then
      echo "  ⚠️  No se pudo escribir $key" >&2
      return 1
    fi
  done

  for key in \
    "HKCU\\Software\\Microsoft\\EdgeUpdate\\ClientState\\$guid" \
    "HKCU\\Software\\WOW6432Node\\Microsoft\\EdgeUpdate\\ClientState\\$guid" \
    "HKLM\\Software\\Microsoft\\EdgeUpdate\\ClientState\\$guid" \
    "HKLM\\Software\\WOW6432Node\\Microsoft\\EdgeUpdate\\ClientState\\$guid"; do
    if ! "${protontricks_cmd[@]}" -c \
      "wine reg add '$key' /v pv /t REG_SZ /d '$pv' /f && wine reg add '$key' /v EBWebView /t REG_SZ /d '$value_dir' /f" "$appid"; then
      echo "  ⚠️  No se pudo escribir $key" >&2
      return 1
    fi
  done

  echo "  ✓ WebView2 listo en prefijo $appid (pv=$pv)."
  echo '    Steam → Opciones de lanzamiento: WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS="--no-sandbox --disable-gpu" %command%'
}
