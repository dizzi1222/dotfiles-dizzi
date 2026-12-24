#!/bin/bash
# dwproton.sh — helper para instalar DWProton 11.0-20 en compatibilitytools.d
# Se puede reutilizar desde la shell:
#   source ~/scripts/lib/dwproton.sh
#   install_dwproton
#
# DWProton 11.0-20 añade los stubs de kernel32 que ACE necesita en Wuthering
# Waves desde el parche 4.0 (GE-Proton11-19 falla con "error al cargar
# kernel32.dll"). Se extrae en compatibilitytools.d/dwproton-11.0-20-x86_64 y
# se enlaza compatibilitytools.d/dwproton-11.0-20 (ruta que usa wuwa.sh).
# Requiere ~1,7 GB libres y reiniciar Steam para que aparezca en el menú.

install_dwproton() {
  local version="11.0-20"
  local tool_name="dwproton-${version}-x86_64"
  local alias_dir_name="dwproton-${version}"
  local tarball="${tool_name}.tar.xz"
  local sha512="91bfd795d8e79018f0690c9944d7f35196c37a4665610fcc9bd10f47d3ab829d58c50355aee670bfa7765710c21cb501987d64364056f3679f6223ba4e5e3908"
  local url_official="https://dawn.wine/dawn-winery/dwproton/releases/download/dwproton-${version}/${tarball}"
  local url_mirror="https://github.com/dawn-winery/dwproton-mirror/releases/download/dwproton-${version}/${tarball}"
  local steam_root compat_dir tool_dir alias_dir avail_mb tmp_dir

  steam_root="$HOME/.local/share/Steam"
  if [ ! -d "$steam_root" ] && [ -d "$HOME/.steam/root" ]; then
    steam_root="$HOME/.steam/root"
  fi
  compat_dir="$steam_root/compatibilitytools.d"
  tool_dir="$compat_dir/$tool_name"
  alias_dir="$compat_dir/$alias_dir_name"

  if [ -x "$alias_dir/proton" ]; then
    echo "  ✓ DWProton $version ya está instalado ($alias_dir)."
    return 0
  fi
  if [ -x "$tool_dir/proton" ]; then
    [ -e "$alias_dir" ] || [ -L "$alias_dir" ] || ln -s "$tool_name" "$alias_dir"
    echo "  ✓ DWProton $version ya está instalado ($tool_dir)."
    return 0
  fi

  avail_mb=$(df -Pm "$HOME" 2>/dev/null | awk 'NR==2 {print $4}')
  if [ "${avail_mb:-0}" -lt 1800 ]; then
    echo "  ⚠️  Espacio libre en \$HOME: ${avail_mb:-?} MB; DWProton descomprimido ocupa ~1,7 GB." >&2
    echo "    Extrae el tarball en otro disco y enlaza $alias_dir." >&2
    return 1
  fi

  tmp_dir="$(mktemp -d)" || return 1
  echo "  Descargando DWProton $version (~337 MB)…"
  if ! curl -fL --retry 3 --retry-delay 2 -o "$tmp_dir/$tarball" "$url_official" &&
    ! curl -fL --retry 3 --retry-delay 2 -o "$tmp_dir/$tarball" "$url_mirror"; then
    echo "  ⚠️  No se pudo descargar DWProton." >&2
    rm -rf "$tmp_dir"
    return 1
  fi

  if ! printf '%s  %s\n' "$sha512" "$tmp_dir/$tarball" | sha512sum -c -; then
    echo "  ⚠️  SHA-512 de DWProton no coincide; se aborta la instalación." >&2
    rm -rf "$tmp_dir"
    return 1
  fi

  mkdir -p "$compat_dir"
  echo "  Extrayendo DWProton en $compat_dir…"
  if ! tar -xJf "$tmp_dir/$tarball" -C "$compat_dir"; then
    echo "  ⚠️  Falló la extracción de DWProton." >&2
    rm -rf "$tmp_dir"
    return 1
  fi
  rm -rf "$tmp_dir"

  if [ ! -x "$tool_dir/proton" ]; then
    echo "  ⚠️  No se encontró $tool_dir/proton tras extraer." >&2
    return 1
  fi
  [ -e "$alias_dir" ] || [ -L "$alias_dir" ] || ln -s "$tool_name" "$alias_dir"

  echo "  ✓ DWProton $version instalado en $tool_dir"
  echo "    Enlace para wuwa.sh: $alias_dir"
  echo "    Reinicia Steam para que aparezca en el menú de compatibilidad."
}
