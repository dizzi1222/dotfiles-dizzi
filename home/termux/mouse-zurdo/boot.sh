#!/data/data/com.termux/files/usr/bin/bash
# Arranque automático de mouse-zurdo con Termux:Boot.
# Instalar: cp ~/dotfiles-dizzi/home/termux/mouse-zurdo/boot.sh ~/.termux/boot/mouse-zurdo.sh
# El vigilante espera a que ADB vuelva, así que sirve aunque el arranque sea más lento
# que la red o que la depuración inalámbrica.
STATE="$HOME/.cache/mouse-zurdo"
mkdir -p "$STATE"
exec /data/data/com.termux/files/usr/bin/bash \
  "$HOME/dotfiles-dizzi/home/termux/mouse-zurdo/mouse-zurdo.sh" watch >>"$STATE/log" 2>&1
