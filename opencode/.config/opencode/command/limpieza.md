---
description: Libera espacio con la limpieza completa de Bazzite (cachés, papelera, Steam, Bottles, Hermes)
agent: build
---

Ejecuta la rutina oficial de limpieza y reporta cuánto espacio se liberó. El script
vive en `~/scripts/fedora-cleanup.sh` (symlink a
`dotfiles-dizzi/home/scripts/fedora-cleanup.sh`).

Modos disponibles:

| Uso                       | Efecto                                                                          |
| ------------------------- | ------------------------------------------------------------------------------- |
| `/limpieza`               | Pasada completa. Borra sin preguntar, incluida la **papelera** y `ujust clean-system` |
| `/limpieza --dry-run`     | Solo muestra qué borraría, no toca nada                                         |
| `/limpieza --quick`       | Pasada mínima de cachés (la del timer de cada minuto)                           |
| `/limpieza --select`      | Menú de casillas con `gum`: ESPACIO marca y ENTER ejecuta (node_modules, .next, pnpm store, git gc, volúmenes anónimos de Podman...) |

```bash
~/scripts/fedora-cleanup.sh $ARGUMENTS
```

Si `$ARGUMENTS` está vacío, ejecuta la pasada completa. Después resume en una tabla
breve: libre antes, libre ahora, liberado real y secciones que aportaron espacio.

Sin terminal el script omite lo que pregunta (despliegue pendiente, rollback, BD de
OpenCode y `/boot`). La contraseña se pide con un diálogo gráfico.

Reglas que el comando NO puede romper (ni con argumentos):

- Nada de cachés de shaders: Mesa, Qt, NVIDIA, DXVK, Steam, Wine, Bottles ni Flatpak.
- Nada de Ocarina of Time: CheezyEmu y Lichii (caché, datos, config) ni `~/Games`.
- Nada de juegos instalados: Steam (`common`, `compatdata`, `workshop`), Lutris,
  botellas de Bottles, Waydroid, `/var/mnt/games-swap`, `/run/media`.
- Nada de datos personales: `~/Descargas`, `~/Documentos`, `~/Vídeo*`, `~/Escritorio`,
  workspace, repos ni dotfiles. La papelera sí se vacía.
- Nada de Zen Browser (perfil, sesión ni caché).
- No borres nada a mano fuera del script ni añadas `docker ... --volumes`.
- `sudo` solo en modo no interactivo (`sudo -n`) para no colgar el comando.
