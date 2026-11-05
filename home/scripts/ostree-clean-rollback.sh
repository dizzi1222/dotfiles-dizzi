#!/usr/bin/env bash
# ostree-clean-rollback.sh — System Control: 󰹎 Clean Fedora Plasma (ostree:1)
#
# Borra el despliegue de rollback de rpm-ostree, la entrada "(ostree:1)" de GRUB,
# con `rpm-ostree cleanup -r`. Antes muestra los despliegues y pide confirmación
# (por defecto No). No toca el despliegue arrancado ni el staged (actualización
# pendiente de uupd), y rpm-ostree conserva los despliegues fijados (pin).
# Sin sudo: rpm-ostree pide la autorización por polkit (diálogo de KDE).
#
# Uso: ~/scripts/ostree-clean-rollback.sh
set -uo pipefail

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'

# Lo que borraría `rpm-ostree cleanup -r`: los despliegues del mismo SO que van
# detrás del arrancado y no están fijados. Una versión por línea; vacío = nada.
rollback_versions() {
  # shellcheck disable=SC2016  # $d y $b son variables de jq, no de bash
  rpm-ostree status --json | jq -r '
    .deployments as $d
    | ($d | map(.booted) | index(true)) as $b
    | if $b == null then error("no hay despliegue arrancado") else
        $d[$b + 1:][]
        | select((.pinned | not) and .osname == $d[$b].osname)
        | .version // .checksum[0:12]
      end'
}

# Espacio libre en el btrfs del sistema (el mismo que /var/home).
avail() { df -h --output=avail /sysroot 2>/dev/null | tail -1 | tr -d ' '; }

echo -e "${YELLOW}═══ Clean Fedora Plasma: rollback de rpm-ostree (ostree:1) ═══${NC}"
rpm-ostree status
echo

if ! rollback=$(rollback_versions); then
  echo -e "${RED}No se pudo leer 'rpm-ostree status --json'.${NC}"
  exit 1
fi
if [ -z "$rollback" ]; then
  echo -e "${GREEN}Sin rollback (ostree:1): nada que borrar.${NC}"
  exit 0
fi

echo -e "Rollback a borrar: ${YELLOW}$(paste -sd ' ' <<<"$rollback")${NC}"
read -r -p "¿Borrarlo con 'rpm-ostree cleanup -r'? [s/N] " ans || ans=""
if [[ ! "$ans" =~ ^[sSyY]$ ]]; then
  echo -e "${YELLOW}Conservado.${NC}"
  exit 0
fi

before=$(avail)
if rpm-ostree cleanup -r; then
  echo -e "${GREEN}✓ Rollback borrado.${NC} Libre en /sysroot: $before → $(avail)"
else
  echo -e "${RED}rpm-ostree cleanup -r falló.${NC}"
  exit 1
fi
