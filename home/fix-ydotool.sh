#!/bin/bash
# fix-ydotool.sh
# Repara el daemon de ydotool (ydotoold) en Bazzite/Fedora y en Arch/CachyOS.
#
# Contexto: ydotool >= 1.0 eliminó el "modo directo" (uinput desde el cliente).
# Ahora el cliente SIEMPRE habla con ydotoold por un socket unix y, si el daemon
# no está escuchando donde el cliente lo busca, falla con:
#   failed to connect socket `/run/user/1000/.ydotool_socket': No such file or directory
#   Please check if ydotoold is running.
#
# Punto clave: el cliente usa $XDG_RUNTIME_DIR/.ydotool_socket por defecto, así que
# el daemon se configura con --socket-path=%t/.ydotool_socket (%t = XDG_RUNTIME_DIR
# en unidades systemd de usuario) y NO hace falta exportar YDOTOOL_SOCKET.

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

SOCK_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
SOCK="${YDOTOOL_SOCKET:-$SOCK_DIR/.ydotool_socket}"
UNIT_DIR="$HOME/.config/systemd/user"
UNIT="$UNIT_DIR/ydotool.service"

echo -e "${CYAN}╔══════════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║   🔧 ARREGLANDO YDOTOOL / YDOTOOLD 🔧            ║${NC}"
echo -e "${CYAN}╚══════════════════════════════════════════════════╝${NC}"
echo

# ═══════════════════════════════════════════════════════════
# 1. COMPROBAR BINARIOS Y ENTORNO
# ═══════════════════════════════════════════════════════════
echo -e "${YELLOW}[1/6]${NC} Comprobando binarios..."
for bin in ydotool ydotoold; do
  if ! command -v "$bin" >/dev/null 2>&1; then
    echo -e "${RED}❌ Falta ${BOLD}$bin${NC}"
    if command -v rpm-ostree >/dev/null 2>&1; then
      echo -e "${CYAN}   Instala con: ${YELLOW}sudo rpm-ostree install ydotool${NC}"
    else
      echo -e "${CYAN}   Instala con: ${YELLOW}sudo pacman -S ydotool${NC}"
    fi
    exit 1
  fi
done
echo -e "  ${GREEN}✓${NC} $(command -v ydotool) / $(command -v ydotoold)"

if [ ! -w /dev/uinput ]; then
  echo -e "${YELLOW}  ⚠️  Sin permiso de escritura en /dev/uinput${NC}"
  echo -e "${CYAN}     Bazzite/Fedora: el ACL de uaccess se aplica al iniciar sesión gráfica.${NC}"
  echo -e "${CYAN}     Si persiste: ${YELLOW}sudo usermod -aG input \$USER${NC} y vuelve a entrar."
fi

if systemctl is-active --quiet ydotool.service 2>/dev/null; then
  echo -e "${YELLOW}  ⚠️  ydotool.service (sistema, root) está activo y pelea por el socket.${NC}"
  echo -e "${CYAN}     Desactívalo una vez: ${YELLOW}sudo systemctl disable --now ydotool.service${NC}"
fi

# ═══════════════════════════════════════════════════════════
# 2. DETENER DAEMON Y LIMPIAR SOCKETS VIEJOS
# ═══════════════════════════════════════════════════════════
echo -e "${YELLOW}[2/6]${NC} Deteniendo daemon y limpiando sockets..."
systemctl --user stop ydotool.service 2>/dev/null || true
pkill -x ydotoold 2>/dev/null || true
sleep 0.5

# Solo se borran ficheros de socket (no existen datos ahí); si un daemon sigue vivo,
# el paso siguiente falla con "Address already in use" y se reporta tal cual.
for s in "$SOCK" "$SOCK_DIR/.ydotool_socket" /tmp/.ydotool_socket; do
  [ -S "$s" ] && rm -f "$s" && echo -e "  ${GREEN}✓${NC} socket viejo eliminado: $s"
done
echo -e "  ${GREEN}✓${NC} limpieza terminada"

# ═══════════════════════════════════════════════════════════
# 3. ESCRIBIR LA UNIDAD DE USUARIO (socket en %t)
# ═══════════════════════════════════════════════════════════
echo -e "${YELLOW}[3/6]${NC} Escribiendo $UNIT ..."
mkdir -p "$UNIT_DIR"
cat >"$UNIT" <<'EOF'
[Unit]
Description=ydotool daemon (ydotoold)
Documentation=man:ydotoold(8)
After=default.target

[Service]
Type=simple
# ydotool >= 1.0 no tiene modo directo. El cliente busca %t/.ydotool_socket,
# así que el daemon escucha exactamente ahí (sin exportar YDOTOOL_SOCKET).
ExecStart=/usr/bin/ydotoold --socket-path=%t/.ydotool_socket --socket-perm=0600
Restart=always
RestartSec=3

[Install]
WantedBy=default.target
EOF
echo -e "  ${GREEN}✓${NC} unidad escrita"

# El socket unit antiguo (activación por socket) rompe a ydotoold: el daemon
# enlaza su propio socket y recibiría "Address already in use".
if [ -e "$UNIT_DIR/ydotool.socket" ]; then
  echo -e "${YELLOW}  ⚠️  Existe $UNIT_DIR/ydotool.socket (activación por socket).${NC}"
  echo -e "${CYAN}     Deshabilítalo: ${YELLOW}systemctl --user disable --now ydotool.socket${NC}"
  systemctl --user disable --now ydotool.socket 2>/dev/null || true
fi

# ═══════════════════════════════════════════════════════════
# 4. VARIABLE DE ENTORNO COHERENTE CON EL SOCKET
# ═══════════════════════════════════════════════════════════
echo -e "${YELLOW}[4/6]${NC} Revisando YDOTOOL_SOCKET en los rc..."
for rc in "$HOME/.zshrc" "$HOME/.bashrc"; do
  [ -f "$rc" ] || continue
  if grep -q "YDOTOOL_SOCKET=/tmp/.ydotool_socket" "$rc" 2>/dev/null; then
    echo -e "${CYAN}     $rc apunta a /tmp (socket que ya nadie escucha) → se corrige.${NC}"
    sed -i "s|^export YDOTOOL_SOCKET=/tmp/.ydotool_socket\$|export YDOTOOL_SOCKET=\"\\\${XDG_RUNTIME_DIR:-/run/user/\$(id -u)}/.ydotool_socket\"|" "$rc"
  fi
done
echo -e "  ${GREEN}✓${NC} entorno coherente (abre una shell nueva o 'source ~/.zshrc')"

# ═══════════════════════════════════════════════════════════
# 5. ARRANCAR EL SERVICIO
# ═══════════════════════════════════════════════════════════
echo -e "${YELLOW}[5/6]${NC} Activando el servicio..."
systemctl --user daemon-reload
systemctl --user enable ydotool.service >/dev/null 2>&1 || true
systemctl --user restart ydotool.service

for _ in $(seq 20); do
  [ -S "$SOCK_DIR/.ydotool_socket" ] && break
  sleep 0.1
done

# ═══════════════════════════════════════════════════════════
# 6. VERIFICACIÓN
# ═══════════════════════════════════════════════════════════
echo -e "${YELLOW}[6/6]${NC} Verificando..."
echo
echo -e "${CYAN}═══════════════════════════════════════════════════${NC}"

if systemctl --user is-active --quiet ydotool.service; then
  echo -e "${GREEN}✅ Servicio ydotool.service: ${BOLD}ACTIVO${NC}"
else
  echo -e "${RED}❌ Servicio ydotool.service: ${BOLD}INACTIVO${NC}"
fi

if [ -S "$SOCK_DIR/.ydotool_socket" ]; then
  echo -e "${GREEN}✅ Socket: ${BOLD}$SOCK_DIR/.ydotool_socket${NC}"
else
  echo -e "${RED}❌ Socket no encontrado en $SOCK_DIR/.ydotool_socket${NC}"
fi

# Probe inocuo: máscara 0x00 no pulsa ningún botón, solo valida la conexión.
if ydotool click 0x00 >/dev/null 2>&1; then
  echo -e "${GREEN}✅ ydotool responde al daemon${NC}"
  echo
  echo -e "${GREEN}${BOLD}✨ ARREGLO COMPLETADO ✨${NC}"
  echo -e "${CYAN}Prueba:${NC} ${YELLOW}autoclicker${NC}  ·  ${YELLOW}autopress${NC}"
else
  echo -e "${RED}❌ ydotool no responde${NC}"
  echo -e "${CYAN}Logs del servicio:${NC}"
  journalctl --user -u ydotool.service -n 20 --no-pager || true
  echo
  echo -e "${YELLOW}Si el log dice 'Address already in use':${NC}"
  echo -e "  ${CYAN}sudo systemctl disable --now ydotool.service${NC}  (daemon de sistema residual)"
  echo -e "  ${CYAN}pkill -x ydotoold; rm -f $SOCK_DIR/.ydotool_socket${NC}"
  echo -e "  ${CYAN}systemctl --user restart ydotool.service${NC}"
fi
echo
