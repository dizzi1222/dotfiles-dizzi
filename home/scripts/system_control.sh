#!/bin/bash

# #######################################################################################
# CONFIG de ZENITIES- THEMES - hayyaoe
# #######################################################################################

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/platform.sh"

# Los íconos se muestran, las descripciones son para búsqueda (invisibles con color transparente)

# Extraer solo el ícono (antes del meta tag)
# Modo dual: si se llama con un argumento (desde eww system-menu), se usa ese
# ícono directamente; sin argumentos abre el wofi grid con categorías.
MANIFEST="$HOME/.config/eww/scripts/system-menu-manifest.tsv"
KW_FILE="$HOME/.config/eww/scripts/system-menu-kw.tsv"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/system-control"
RECENT_FILE="$STATE_DIR/recent"

# Historial MRU de iconos invocados. Se usa para ordenar "Todos".
record_recent() {
  local icon="$1" tmp
  [ -n "$icon" ] || return 0
  mkdir -p "$STATE_DIR" || return 0
  tmp=$(mktemp "$STATE_DIR/recent.XXXXXX") || return 0
  {
    printf '%s\n' "$icon"
    if [ -f "$RECENT_FILE" ]; then
      awk -v i="$icon" '$0 != i' "$RECENT_FILE"
    fi
  } | head -n 32 >"$tmp"
  mv -f "$tmp" "$RECENT_FILE" || rm -f "$tmp"
}

if [ -n "$1" ]; then
  ICON="$1"
else
  WOFI_CONF="$HOME/.config/wofi/system-control.conf"
  WOFI_STYLE="$HOME/.config/wofi/system-control.css"

  # Keywords invisibles (búsqueda recursiva como el \0meta de rofi): el texto
  # viaja en la línea pero se renderiza transparente vía pango markup
  # (requiere allow_markup=true en system-control.conf).
  kw_span() {
    local icon="$1"
    local kw
    kw=$(awk -F'\t' -v i="$icon" '$1==i {print $2; exit}' "$KW_FILE" 2>/dev/null)
    [ -n "$kw" ] && printf '<span alpha="1" font_size="1">%s</span>' "$kw"
  }

  # Iconos por categoría para el primer grid (wofi --columns 3)
  CATEGORY_ICONS="Todos:󰁍
Apps:󰀄
Trigger:󰳾
Style:󰑐
Setup:󰒓
System:󰣇
Audio:󰓃
About:󰊖
Herramientas:󰊢
Android:󰀲
Multimedia:󰝚
Instalar:󰌓
Sistema:󰠅"

  cat_icon() {
    echo "$CATEGORY_ICONS" | awk -F: -v c="$1" '$1==c {print $2; exit}'
  }

  # Paso 1 — elegir categoría (grid 3 columnas). "Todos" = búsqueda recursiva.
  # Cada categoría lleva chevron ' ' a la derecha (estilo Omarchy).
  CAT_LIST=$(
    printf 'Todos\n'
    awk -F'\t' '!seen[$1]++ {print $1}' "$MANIFEST"
  )
  CHOICE=$(printf '%s\n' "$CAT_LIST" | while read -r cat; do
    [ -n "$cat" ] && printf '%s\t%s\t<span letter_spacing="40000"> </span>%s\n' "$(cat_icon "$cat")" "$cat" ""
  done | wofi --dmenu -m -l center --conf "$WOFI_CONF" --style "$WOFI_STYLE" --columns 3 --prompt "󱍕 󰣇 Categoría")
  [ -z "$CHOICE" ] && exit 0
  CATEGORY=$(echo "$CHOICE" | awk -F'\t' '{print $2}')

  # Paso 2 — elegir item (grid 2 columnas). Con keywords invisibles para
  # búsqueda recursiva ("nixconf cleanup" encuentra "Nix Cleanup").
  # Cada entrada lleva el chevron ' ' a la derecha (estilo Omarchy).
  # "Todos" ordena primero los iconos usados recientemente (MRU); el resto
  # conserva el orden del manifest. En las demás categorías no se altera.
  CHOICE=$(awk -F'\t' -v c="$CATEGORY" -v recent="$RECENT_FILE" '
    BEGIN {
      while ((getline line < recent) > 0)
        if (line != "") rank[line] = ++n
    }
    $1==c || c=="Todos" {
      r = (c=="Todos" && ($2 in rank)) ? rank[$2] : 9999
      printf "%d\t%06d\t%s\t%s\n", r, NR, $2, $3
    }
  ' "$MANIFEST" | LC_ALL=C sort -t $'\t' -k1,1n -k2,2n | while IFS=$'\t' read -r _ _ icon label; do
    printf '%s\t%s %s %s\n' "$icon" "$label" "" "$(kw_span "$icon")"
  done | wofi --dmenu -m -l center --conf "$WOFI_CONF" --style "$WOFI_STYLE" --columns 2 --prompt "󱍕 $CATEGORY")
  [ -z "$CHOICE" ] && exit 0
  ICON=$(echo "$CHOICE" | awk -F'\t' '{print $1}')
fi

# Registrar la invocación (wofi o eww) para el orden MRU de "Todos".
record_recent "$ICON"

case "$ICON" in
"")
  nohup pavucontrol >/dev/null 2>&1 &
  ;;
"")
  # networkmanager_dmenu
  kitty -e bash -c 'impala || wlctl'
  ;;
"☠")
  kitty -e ~/scripts/save-point.sh
  ;;
"󱛍")
  for path in "$HOME/mi_gdrive/Mi unidad/[Documentos]/wifi.docx" "$HOME/Descargas/wifi.docx" "$HOME/Downloads/wifi.docx"; do
    if [ -f "$path" ]; then
      libreoffice "$path"
      break
    fi
  done
  ;;
"󰋋")
  # Fix Bluetooth - Auto-detecta KZ/Vogek y fuerza A2DP
  sh ~/scripts/fix-bt.sh
  ;;
"")
  kitty -e tv
  ;;
"")
  wm_spawn "1000 700" kitty --title "NixGC" -- sh -c 'sudo nix-collect-garbage -d && sudo nix-store --optimise; read -p "Presiona Enter para cerrar..."'
  ;;
"")
  wm_spawn "1000 700" kitty --title "NixCleanup" -- sh -c 'nixconf-cleanup; read -p "Presiona Enter para cerrar..."'
  ;;
"")
  # sh ~/.config/eww/scripts/bluetuith.sh
  kitty -e bluetui # Mejor para gestionar bluetooth
  ;;
"")
  sh ~/scripts/launch_widgets.sh
  ;;
"")
  pactl set-source-mute @DEFAULT_SOURCE@ toggle
  ;;
"")
  pactl set-sink-mute @DEFAULT_SINK@ toggle
  ;;
"󰺐")
  kitty -e ~/scripts/scrcpy-connect.sh
  ;;
"󰌑")
  # Panel overlay con los atajos de scrcpy (eww, config temporal en $XDG_RUNTIME_DIR).
  # Avisa si scrcpy no está abierto. Mismo script que Super+F1 en Hyprland.
  ~/.local/bin/scrcpy-hud
  ;;
"󰗃")
  kitty --hold -e bash -c "
    if ! command -v bindfs &>/dev/null; then
      if grep -qiE 'arch|cachyos' /etc/os-release; then
        yay -S bindfs --noconfirm
      elif grep -qiE 'bazzite|fedora' /etc/os-release; then
        echo '❌ bindfs no está instalado.'
        echo '   Ejecuta: sudo rpm-ostree install bindfs'
        read -p 'Presiona Enter para cerrar...'
        exit 1
      elif grep -qi 'nixos' /etc/os-release; then
        echo '❌ bindfs no está instalado en NixOS.'
        echo '   Usa: nix shell nixpkgs#bindfs'
        read -p 'Presiona Enter para cerrar...'
        exit 1
      else
        echo '❌ bindfs no está instalado.'
        read -p 'Presiona Enter para cerrar...'
        exit 1
      fi
    fi

    echo '🔧 Preparando montaje...'
    sudo mkdir -p /mnt/waydroid
    sudo umount /mnt/waydroid 2>/dev/null

    echo '🔗 Montando almacenamiento de Waydroid...'
    if command -v bindfs &>/dev/null; then
      sudo bindfs --mirror=\$(id -u) \$HOME/.local/share/waydroid/data/media/0 /mnt/waydroid
    else
      sudo mount --bind \$HOME/.local/share/waydroid/data/media/0 /mnt/waydroid
    fi

    echo '📂 Sincronizando canciones...'
    rsync -av /mnt/waydroid/Android/media/in.shabinder.soundbound/ \$HOME/Descargas/Soundbound/ 2>/dev/null
    rsync -av /mnt/waydroid/Soundbound/ \$HOME/Descargas/Soundbound/ 2>/dev/null

    echo '🧹 Limpiando...'
    sudo umount /mnt/waydroid

    echo ''
    echo '✅ Soundbound sincronizado en ~/Descargas/Soundbound/'
    xdg-open \$HOME/Descargas/Soundbound/
  "
  ;;
"")
  kitty --hold -e bash -c "
    if ! command -v bindfs &>/dev/null; then
      if grep -qiE 'arch|cachyos' /etc/os-release; then
        yay -S bindfs --noconfirm
      elif grep -qiE 'bazzite|fedora' /etc/os-release; then
        echo '❌ bindfs no está instalado.'
        echo '   Ejecuta: sudo rpm-ostree install bindfs'
        read -p 'Presiona Enter para cerrar...'
        exit 1
      elif grep -qi 'nixos' /etc/os-release; then
        echo '❌ bindfs no está instalado en NixOS.'
        echo '   Usa: nix shell nixpkgs#bindfs'
        read -p 'Presiona Enter para cerrar...'
        exit 1
      else
        echo '❌ bindfs no está instalado.'
        read -p 'Presiona Enter para cerrar...'
        exit 1
      fi
    fi

    echo '🔧 Preparando montajes...'
    sudo mkdir -p /mnt/waydroid /mnt/waydroid-viewonce
    sudo mkdir -p \$HOME/.local/share/waydroid/data/data/com.whatsapp/files/ViewOnce
    sudo umount /mnt/waydroid 2>/dev/null
    sudo umount /mnt/waydroid-viewonce 2>/dev/null

    echo '🔗 Montando almacenamiento de Waydroid (mapeo de UIDs a usuario)...'
    # Mapea TODOS los UIDs/GIDs de Android (1023, 10141, 10154...) al usuario actual
    sudo bindfs --map=@/\$(id -u)/\$(id -g) \$HOME/.local/share/waydroid/data/media/0 /mnt/waydroid
    sudo bindfs --map=@/\$(id -u)/\$(id -g) \$HOME/.local/share/waydroid/data/data/com.whatsapp/files/ViewOnce /mnt/waydroid-viewonce

    mkdir -p \$HOME/Descargas/Waydroid_Fotos

    echo '📂 Sincronizando imágenes...'
    # Desde bindfs (almacenamiento compartido)
    rsync -av --include='*/' --include='*.jpg' --include='*.jpeg' --include='*.png' --include='*.gif' --include='*.webp' --include='*.bmp' --exclude='*' /mnt/waydroid/DCIM/ \$HOME/Descargas/Waydroid_Fotos/DCIM/ 2>/dev/null
    rsync -av --include='*/' --include='*.jpg' --include='*.jpeg' --include='*.png' --include='*.gif' --include='*.webp' --include='*.bmp' --exclude='*' /mnt/waydroid/Pictures/ \$HOME/Descargas/Waydroid_Fotos/Pictures/ 2>/dev/null
    rsync -av --include='*/' --include='*.jpg' --include='*.jpeg' --include='*.png' --include='*.gif' --include='*.webp' --include='*.bmp' --exclude='*' /mnt/waydroid/Download/ \$HOME/Descargas/Waydroid_Fotos/Download/ 2>/dev/null
    rsync -av --include='*/' --include='*.jpg' --include='*.jpeg' --include='*.png' --include='*.gif' --include='*.webp' --include='*.bmp' --exclude='*' '/mnt/waydroid/WhatsApp/Media/WhatsApp Images/' \$HOME/Descargas/Waydroid_Fotos/WhatsApp/ 2>/dev/null
    rsync -av --include='*/' --include='*.jpg' --include='*.jpeg' --include='*.png' --include='*.gif' --include='*.webp' --include='*.bmp' --include='*.mp4' --include='*.mkv' --exclude='*' '/mnt/waydroid/Android/media/com.whatsapp/WhatsApp/Media/.Statuses/' \$HOME/Descargas/Waydroid_Fotos/Statuses/ 2>/dev/null
    rsync -av --include='*/' --include='*.jpg' --include='*.jpeg' --include='*.png' --include='*.gif' --include='*.webp' --include='*.bmp' --exclude='*' '/mnt/waydroid/Pictures/Screenshots/' \$HOME/Descargas/Waydroid_Fotos/Screenshots/ 2>/dev/null

    echo '👁️  Sincronizando ViewOnce (vía bindfs, sin sudo)...'
    rsync -av --include='*/' --include='*.jpg' --include='*.jpeg' --include='*.png' --include='*.gif' --include='*.webp' --include='*.mp4' --include='*.mkv' --exclude='*' /mnt/waydroid-viewonce/ \$HOME/Descargas/Waydroid_Fotos/ViewOnce/ 2>/dev/null

    echo '🧹 Limpiando bindfs...'
    sudo umount /mnt/waydroid
    sudo umount /mnt/waydroid-viewonce

    echo '🔑 Asegurando permisos (sin candados en file explorer)...'
    chmod -R u+rwX \$HOME/Descargas/Waydroid_Fotos/ 2>/dev/null

    echo ''
    echo '✅ Imágenes sincronizadas en ~/Descargas/Waydroid_Fotos/'
    xdg-open \$HOME/Descargas/Waydroid_Fotos/
  "
  ;;
"")
  sh ~/scripts/power_management.sh
  ;;
"󱓞")
  sh ~/.config/eww/scripts/power-modes-fuzzel.sh
  ;;
"󰂅")
  # Alterna el límite de carga de BAT0 entre 80 % y 100 %.
  # Notifica «Modo Casual normie» en ambos estados.
  ~/.local/bin/battery-charge-toggle
  ;;
"")
  sh ~/.config/eww/scripts/toggle-game-mode.sh
  ;;
"")
  # Return to Bazzite Game Mode
  steamos-session-select gamescope
  ;;
"󰂜")
  sh ~/.config/eww/scripts/toggle-dnd.sh
  swaync-client -t
  ;;
"")
  sh ~/.config/eww/scripts/toggle-night-mode.sh
  ;;
"")
  PID=$(pgrep -x hypridle | head -1)
  if [ -n "$PID" ]; then
    STATE=$(ps -o state= -p "$PID" 2>/dev/null | head -c1)
    if [ "$STATE" = "T" ]; then
      pkill -CONT hypridle
      notify-send " Hypridle" "Reanudado" -i /home/diego/.local/share/icons/Hyprland_logo.png
    else
      pkill -STOP hypridle
      notify-send " Hypridle" "Detenido (congelado)" -i /home/diego/.local/share/icons/Hyprland_logo.png
    fi
  else
    systemctl --user start hypridle
    notify-send " Hypridle" "Iniciado" -i /home/diego/.local/share/icons/Hyprland_logo.png
  fi
  ;;
"󰩫")
  sh -c "scripts/gyazo-wayland-captura-clip"

  ;;
"")
  sh -c "scripts/gyazo-wayland-captura-menu-rofi"
  ;;
"")
  kitty -e ~/scripts/limpiar_cache.sh
  ;;
"󱄓")
  wm_spawn "600 300" kitty --title "Desktop Cache" -- sh -c '
    echo "→ update-desktop-database..."
    update-desktop-database ~/.local/share/applications/ && echo "  ✓ desktop-database OK"
    echo "→ kbuildsycoca6 --noincremental..."
    kbuildsycoca6 --noincremental 2>&1 | tail -5 && echo "  ✓ kbuildsycoca6 OK"
    notify-send "Desktop Cache" "Caché de .desktop actualizada" --icon=system-restart
    read -p "Presiona Enter para cerrar..."
  '
  ;;
"󰍉")
  # WinBoot removido del menú wofi: ahora es automático vía systemd
  # alternar-a-windows.service (se ejecuta al apagar/reiniciar)
  ;;

"󰮮")
  wm_spawn "800 600" kitty --title "CleanBoot" -- sh -c 'sudo ~/.local/bin/clean-boot; read -p "Presiona Enter para cerrar..."'
  ;;
"󰃢")
  wm_spawn "1000 700" kitty --title "Fedora Cleanup" -- sh -c '~/scripts/fedora-cleanup.sh --select; read -p "Presiona Enter para cerrar..."'
  ;;
"󰹎")
  # Clean Fedora Plasma (ostree:1): borra el rollback de rpm-ostree tras confirmar.
  wm_spawn "1000 700" kitty --title "CleanOstree" -- sh -c '~/scripts/ostree-clean-rollback.sh; read -p "Presiona Enter para cerrar..."'
  ;;
"")
  wm_spawn "1000 700" kitty --title "NixRebuild" -- sh -c '~/.local/bin/nixconf-rebuild 2>&1 | tee ~/.cache/nixconf-rebuild.log; read -p "Presiona Enter para cerrar..."'
  ;;
"")
  sh ~/scripts/git_clean.sh
  ;;
"")
  if command -v stow >/dev/null 2>&1; then
    kitty --hold --title "Re stow" -e bash -c 'cd "$HOME/dotfiles-dizzi" && stow local --adopt'
  else
    notify-send "system-control" "stow no está instalado; instálalo con brew install stow"
  fi
  ;;
"󰜫")
  if [ -x ~/omarchy-arch-bin/omarchy-webapp-install ]; then
    kitty -e ~/omarchy-arch-bin/omarchy-webapp-install
  else
    notify-send "system-control" "omarchy-webapp-install: script no encontrado en ~/omarchy-arch-bin/"
  fi
  ;;
"")
  if [ -x ~/omarchy-arch-bin/omarchy-pkg-install ]; then
    kitty -e ~/omarchy-arch-bin/omarchy-pkg-install
  else
    notify-send "system-control" "omarchy-pkg-install: script no encontrado en ~/omarchy-arch-bin/"
  fi
  ;;
"󰏓")
  if [ -x "$HOME/scripts/flatpak-pkg-install" ]; then
    kitty --title "Flatpak Pkg" -e "$HOME/scripts/flatpak-pkg-install"
  else
    notify-send "system-control" "flatpak-pkg-install: script no encontrado en ~/scripts/"
  fi
  ;;
"")
  if [ -x "$HOME/scripts/fedora-pkg-install" ]; then
    kitty --title "Fedora Pkg" -e "$HOME/scripts/fedora-pkg-install"
  else
    notify-send "system-control" "fedora-pkg-install: script no encontrado en ~/scripts/"
  fi
  ;;
"󰍺")
  if [ -x "$HOME/scripts/brew-pkg-install" ]; then
    kitty --title "Brew Pkg" -e "$HOME/scripts/brew-pkg-install"
  else
    notify-send "system-control" "brew-pkg-install: script no encontrado en ~/scripts/"
  fi
  ;;
"󰒓")
  INSTALLER="$HOME/bazzite-install.sh"
  [ -f "$INSTALLER" ] || INSTALLER="$HOME/dotfiles-dizzi/home/bazzite-install.sh"
  if [ -f "$INSTALLER" ]; then
    konsole --hold --title "Bazzite Install" -e bash "$INSTALLER"
  else
    notify-send "system-control" "bazzite-install.sh no encontrado en ~/ ni en el repo"
  fi
  ;;
"")
  SPICETIFY_HELPER="$HOME/dotfiles-dizzi/home/scripts/spicetify-native-apply.sh"
  if [ -f "$SPICETIFY_HELPER" ]; then
    kitty --hold --title "Spicetify" -e bash "$SPICETIFY_HELPER"
  else
    notify-send "system-control" "spicetify-native-apply.sh no encontrado en el repo"
  fi
  ;;
"󰅴")
  if [ -x "$HOME/scripts/jobcopilot-install" ]; then
    wm_spawn "1100 750" kitty --title "JobCopilot Free" -e "$HOME/scripts/jobcopilot-install"
  else
    notify-send "system-control" "jobcopilot-install: script no encontrado en ~/scripts/"
  fi
  ;;
"")
  if ! command -v nix >/dev/null 2>&1; then
    kitty --hold -e bash -c 'echo "Nix no está disponible en este sistema"'
  elif [ -x "$HOME/omarchy-arch-bin/omarchy-nix-pkg-install" ]; then
    kitty -e "$HOME/omarchy-arch-bin/omarchy-nix-pkg-install"
  else
    kitty --hold -e bash -c 'echo "omarchy-nix-pkg-install: script no encontrado en ~/omarchy-arch-bin/"'
  fi
  ;;
"󰣇")
  if [ -x ~/omarchy-arch-bin/omarchy-pkg-aur-install ]; then
    kitty -e ~/omarchy-arch-bin/omarchy-pkg-aur-install
  else
    notify-send "system-control" "AUR (omarchy) solo disponible en Arch/CachyOS"
  fi
  ;;
"")
  kitty -e nvim ~/.config/wofi/README-wofi-system-control.md 2>/dev/null || zsh -c "sleep 0.5; cat ~/.config/wofi/README-wofi-system-control.md; read -p 'Presiona Enter para cerrar...'"
  ;;
"")
  kitty --hold -e bash -c 'cat ~/.config/wofi/README-wofi-system-control.md 2>/dev/null | grep -A30 "Créditos"; read -p "Presiona Enter para cerrar..."'
  ;;
"")
  kitty -e ~/scripts/show_githelp.sh
  ;;
"󰬺")
  if is_arch; then
    kitty -e ~/HYPER-arch-INSTALL.sh
  else
    notify-send "system-control" "Hyprland install (Arch) — NixOS usa flake en su lugar"
  fi
  ;;
"󰬻")
  if is_arch; then
    kitty -e ~/fase2-HyprInstall-full.sh
  else
    notify-send "system-control" "Hyprland install (Arch) — NixOS usa flake en su lugar"
  fi
  ;;
"󰋊󰬼")
  if is_arch; then
    kitty -e ~/fase2-HyprInstall-CachyOS-Edition.sh
  else
    notify-send "system-control" "CachyOS install — solo disponible en Arch"
  fi
  ;;
"󱄲󰖳")
  kitty -e ~/install-bottles.sh
  ;;
"󱦥")
  sh ~/scripts/sunshine-local-audio.sh on
  ;;

"")
  # Espanso lo arranca el compositor (niri exec-autostart.kdl:51 / hypr exec-autostart.conf:47),
  # no systemd: por eso el script mata el proceso vivo y lo relanza.
  espanso-restart
  ;;
"󰙯")
  # PreMiD Actividades: el servicio premid-dev manda todas sus actividades (Exercism, Mimo,
  # CodeCrafters, CryptoZombies, Speedrun Ethereum) a la extensión en cuanto se conecta;
  # cada una se activa sola al abrir su web. En segundo plano: avisa si la extensión no se
  # conecta (Activity Developer apagado) y espera hasta 3 min. Relanzarlo termina al anterior.
  setsid -f bash ~/scripts/premid-activity.sh all >/dev/null 2>&1
  ;;
"󰮤")
  # Cazar presas: selector de prospectos locales (~/workspace/cazar-presas, HTML estático).
  # Zen es Flatpak sin acceso a ~/workspace y por file:// no cargaría el CSS ni los datos, así
  # que se sirve en 127.0.0.1:8084 (solo local, en segundo plano) y se abre la pestaña. Si el
  # servidor ya está arriba, solo abre la pestaña.
  CAZAR_DIR="$HOME/workspace/cazar-presas"
  if [ ! -f "$CAZAR_DIR/index.html" ]; then
    notify-send "Cazar presas" "Falta ~/workspace/cazar-presas: cd ~/workspace && git submodule update --init cazar-presas"
  else
    if ! (: </dev/tcp/127.0.0.1/8084) 2>/dev/null; then
      setsid -f python3 -m http.server 8084 --bind 127.0.0.1 --directory "$CAZAR_DIR" >/dev/null 2>&1
      for _ in $(seq 20); do
        (: </dev/tcp/127.0.0.1/8084) 2>/dev/null && break
        sleep 0.1
      done
    fi
    setsid -f xdg-open "http://127.0.0.1:8084/" >/dev/null 2>&1
  fi
  ;;
"󰳾")
  kitty -e ~/wrapper/autoclicker-menu
  ;;
"󰌌 󱊮")
  kitty -e ~/wrapper/autopress-menu
  ;;
"")
  # ydotoold: ydotool >= 1.0 NO tiene "modo directo", el daemon es obligatorio.
  # Probe inocuo (máscara 0x00) para no disparar clicks reales al comprobar.
  if ydotool click 0x00 &>/dev/null; then
    notify-send 'ydotool' "✅ ydotoold activo — autoclicker y autopress operativos"
  else
    kitty -e ~/fix-ydotool.sh
  fi
  ;;
" 󱕴")
  if is_arch; then
    kitty -e ~/fix-brave-keyring-gnomev2.sh
  else
    notify-send "system-control" "Gnome keyring — en NixOS se configura en flake"
  fi
  ;;
" ")
  kitty -e ~/scripts/waydroid-scripts-launcher.sh
  ;;
"󰋚")
  if is_arch; then
    kitty -e nvim ~/.zsh_history
  else
    # kitty -e nvim ~/.local/share/fish/fish_history
    # NO USO Fish history por ahora.
    kitty -e nvim ~/.zsh_history
  fi
  ;;
"")
  # PLasma Bazzite Desktop
  kitty -e sudo ~/scripts/bazzite-desktop-boot-entry.sh
  ;;
"󰍹")
  # Menú Arzopa: abrir app, Zen en Game Mode o Zen en Desktop
  ~/scripts/arzopa-menu.sh
  ;;
"🦙")
  if [ -f ~/instalar-ollamaCloud.sh ]; then
    kitty --hold -e ~/instalar-ollamaCloud.sh
  else
    kitty --hold -e bash -c "echo '🤖  Ollama — Sin script instalador'; echo; ollama list 2>/dev/null || echo 'No hay modelos descargados'; echo; echo 'Usa: ollama pull <modelo>'; echo; read -p 'Presiona Enter para cerrar...'"
  fi
  ;;
"")
  sh ~/scripts/fix-gtk-fonts-icons.sh
  ;;
"󰐫")
  kitty --hold -e bash ~/scripts/design-extract-gum
  ;;
"")
  kitty --hold -e zsh -is -c "sleep 0.5; aicommitconfig"
  ;;
"󰊴")
  # Lanza cualquier app .desktop dentro de Gamescope con el cursor confinado.
  # Selector fuzzel/wofi + --force-grab-cursor (ver ~/scripts/gamescope-launcher.sh).
  bash ~/scripts/gamescope-launcher.sh
  ;;
"󰋩")
  # Extrae el Icon= de un .desktop a PNG 128x128 en hicolor/128x128/apps.
  bash ~/scripts/desktop-icon-extractor.sh
  ;;
"")
  kitty -e ~/scripts/kill-gamescope
  ;;
"󰊢")
  if is_arch; then
    kitty --hold -e zsh -is -c "sleep 0.5; cd ~/dotfiles-dizzi/ && gitflow"
  elif command -v git-flow &>/dev/null; then
    kitty --hold -e bash -c "cd ~/dotfiles-dizzi/ && git flow"
  else
    notify-send "system-control" "gitflow — instalar con: nix shell nixpkgs#gitflow"
  fi
  ;;
"")
  if is_arch; then
    kitty -e ~/scripts/setup-de-docker-desktop.sh
  else
    (
      if flatpak info com.docker.Desktop &>/dev/null 2>&1; then
        flatpak run com.docker.Desktop &
      elif command -v lazydocker &>/dev/null; then
        kitty -e lazydocker
      else
        notify-send "Docker" "⚠️  ni Docker Desktop flatpak ni lazydocker disponibles"
      fi
    ) &>/dev/null &
  fi
  ;;
"")
  # Google Drive rclone: montar los remotes gdrive y gd-musica
  kitty --hold -e bash -c "
    bash ~/montar_gdrive.sh || echo '⚠️  gdrive no montado: comprueba OAuth y el log mostrado arriba'
    bash ~/montar_gd-musica.sh
    findmnt -T ~/mi_gdrive -t fuse.rclone || echo '⚠️  mi_gdrive no está montado'
    findmnt -T ~/mi_gdmusica -t fuse.rclone || echo '⚠️  mi_gdmusica no está montado'
    read -p 'Presiona Enter para cerrar...'
  "
  ;;
"󱛟")
  # Disco externo (Seagate 500GB / JMicron): montar/desmontar particiones
  kitty -e ~/scripts/montar_disco_externo.sh
  ;;
"󰟝")
  # Instalar juegos desde ISOs del disco externo en la botella de Bottles
  kitty -e ~/scripts/instalar_juego.sh
  ;;
"󰋌")
  # Sync mi_gdlibros/📖Libros → Waydroid Documents
  kitty --hold -e bash ~/scripts/sync-libros-waydroid.sh
  ;;
"")
  # Suwayomi/Tachidesk backup: detectar org.suwayomi* en Descargas/Downloads, renombrar con timestamp y MOVER a GDrive
  kitty --hold -e bash -c '
    set -euo pipefail
    SRC_DIRS=("$HOME/Descargas" "$HOME/Downloads")
    DEST_DIR="$HOME/mi_gdrive/Mi unidad/[Documentos]"
    PREFIX="org.suwayomi"
    NEW_BASE="eu.PC.org.suwayomi.tachidesk"

    echo "🔍 Buscando archivos que empiecen por \"$PREFIX\" en Descargas/Downloads..."
    FOUND=()
    for dir in "${SRC_DIRS[@]}"; do
      if [ -d "$dir" ]; then
        while IFS= read -r -d "" file; do
          FOUND+=("$file")
        done < <(find "$dir" -maxdepth 1 -type f -name "${PREFIX}*" -print0 2>/dev/null)
      fi
    done

    if [ ${#FOUND[@]} -eq 0 ]; then
      echo "❌ No se encontraron archivos que empiecen por \"$PREFIX\""
      read -p "Presiona Enter para cerrar..."
      exit 0
    fi

    echo "📋 Archivos encontrados:"
    for f in "${FOUND[@]}"; do
      echo "  - $(basename "$f")"
    done

    if [ ! -d "$DEST_DIR" ]; then
      echo "❌ Directorio destino no existe o no está montado: $DEST_DIR"
      echo "   Asegúrate de haber montado Google Drive (󰋟 montar google drive rclone)"
      read -p "Presiona Enter para cerrar..."
      exit 1
    fi

    TIMESTAMP=$(date +"%Y-%m-%d_%H-%M")
    for file in "${FOUND[@]}"; do
      EXT="${file##*.}"
      NEW_NAME="${NEW_BASE}._${TIMESTAMP}.${EXT}"
      echo "📦 Procesando: $(basename "$file") → $NEW_NAME"
      mv -f "$file" "$DEST_DIR/$NEW_NAME"
      echo "✅ Movido a $DEST_DIR/$NEW_NAME"
    done

    echo ""
    echo "🎉 Backup completado. Archivos en: $DEST_DIR"
    read -p "Presiona Enter para cerrar..."
  '
  ;;

"")
  bash ~/scripts/zoom_menu.sh
  ;;
"󰝛")
  wm_spawn "1000 700" kitty --title "Convertir MP3 128kbps" -- sh -c '
    mkdir -p "$HOME/Descargas/128kbps"
    for f in $HOME/Descargas/*.mp3; do
      [ -f "$f" ] || continue
      outfile="$HOME/Descargas/128kbps/$(basename "$f")"
      tmpcover=$(mktemp /tmp/portada_XXXXXX.jpg)
      ffmpeg -y -v error -i "$f" -map 0:v -c copy -frames:v 1 "$tmpcover" 2>/dev/null
      if [ -s "$tmpcover" ]; then
        ffmpeg -i "$f" -i "$tmpcover" -map_metadata 0 -map 0:a -map 1:v -c:a libmp3lame -b:a 128k -c:v mjpeg -disposition:v attached_pic "$outfile" 2>&1
        rm -f "$tmpcover"
      else
        rm -f "$tmpcover"
        ffmpeg -i "$f" -vn -map 0:a -c:a libmp3lame -b:a 128k "$outfile" 2>&1
      fi
    done
    echo ""
    read -p "Conversión finalizada. Presiona Enter para cerrar..."
'
  ;;
"󰄀")
  ICON_LABEL=$(echo "$CHOICE" | awk -F'\t' '{print $3}')
  if [ "$ICON_LABEL" = "Captura Pantalla" ]; then
    kitty --hold -e bash ~/scripts/cinnamon-satty-fullscreen.sh
  elif [ "$ICON_LABEL" = "Captura Región" ]; then
    kitty --hold -e bash ~/scripts/cinnamon-satty-region.sh
  fi
  ;;
"󰸉")
  # Waywallen – forzar plugin de fondo y relanzar si está caído
  systemctl --user restart waywallen.service 2>/dev/null ||
    bash ~/.local/bin/waywallen-preset
  notify-send "Waywallen" "Reiniciado y plugin de fondo restaurado" --icon=video-display 2>/dev/null || true
  ;;
"󰊭")
  kitty --hold -e bash -c '~/scripts/antigravity-wipe-nuclear.sh'
  ;;
"")
  # Instalar extensiones en Antigravity/Cursor/VSCode/VSCodium
  # Detecta el editor disponible y usa extensions.txt del mismo dir del script
  kitty --hold -e bash -c '"$HOME/dotfiles-dizzi/home/Antigravity Setup/install extensions/install-vscode-extensions.sh"'
  ;;

"󰢮")
  # GPU Vulkan por defecto: Vega 56 (eGPU), GTX 1650 o automática
  bash ~/scripts/gpu-default.sh
  ;;

*)
  exit 1
  ;;
esac
