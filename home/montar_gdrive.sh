#!/usr/bin/env bash
# Montaje de gdrive con diagnóstico visible, log persistente y endpoint de control
# (rc) para monitorear el VFS del montaje desde el navegador o con rclone rc.
# Robusto para auto-montaje al arranque: mata procesos previos y libera puertos.
set -euo pipefail

mountpoint="$HOME/mi_gdrive"
log_dir="${XDG_STATE_HOME:-$HOME/.local/state}/rclone"
log_file="$log_dir/gdrive-mount.log"
rc_addr="127.0.0.1:5570"
mkdir -p "$mountpoint" "$log_dir"

# 1. Matar cualquier rclone mount previo para ESTE remote (evita puerto 5570 ocupado)
pkill -f "rclone mount gdrive:" 2>/dev/null || true
pkill -f "rclone.*--rc-addr $rc_addr" 2>/dev/null || true

# 2. Forzar desmontaje si hay montaje previo (incluso obsoleto con E/S error)
fusermount -uz "$mountpoint" 2>/dev/null || true

# 3. Validar OAuth antes de montar: un 401 en background parece éxito pero deja
# el directorio vacío sin explicación.
if ! rclone lsd gdrive: --max-depth 1 > /dev/null 2> "$log_file"; then
  echo "No se pudo autenticar gdrive:. Diagnóstico: $log_file" >&2
  if grep -qE 'Error 401|Invalid Credentials|invalid_grant' "$log_file"; then
    echo 'Credenciales de Google Drive inválidas: ejecuta rclone config reconnect gdrive: y vuelve a intentar.' >&2
  elif grep -qE 'Error 403|access_denied' "$log_file"; then
    echo 'App de OAuth en estado Prueba: añade la cuenta como usuario de prueba en Google Auth Platform > Público.' >&2
  else
    tail -n 8 "$log_file" >&2
  fi
  exit 1
fi

if ! rclone mount gdrive: "$mountpoint" \
  --vfs-cache-mode full \
  --vfs-cache-max-size 2G --vfs-cache-max-age 24h \
  --stats 30s \
  --rc --rc-addr "$rc_addr" \
  --log-file "$log_file" --log-level INFO \
  --daemon --daemon-wait 20s; then
  echo "Falló el montaje. Consulta $log_file" >&2
  tail -n 8 "$log_file" >&2
  exit 1
fi

echo "Google Drive montado en $mountpoint"
echo "Log:    tail -f $log_file"
echo "Stats:  curl -s -X POST http://$rc_addr/vfs/stats"
