# 🐧 Dotfiles-Dizzi — Rama `termux`

Configuración lista para **Termux (Android)**: zsh, opencommit, nvim, starship, tmux, yazi, fastfetch y más.

> Para la config de escritorio (Arch/Hyprland/NixOS) ver la rama `main`.

---

## ⚡ Instalación rápida

Desde Termux, una vez con `termux-setup-storage` hecho:

```bash
pkg update && pkg upgrade -y
pkg install -y git

git clone -b termux https://github.com/dizzi1222/dotfiles-dizzi.git ~/dotfiles-dizzi
cd ~/dotfiles-dizzi
```

### Opción A — Setup completo (recomendado)

Script interactivo de **22 pasos** (pregunta antes de instalar): sistema, git (con auto-push), desarrollo, editores, CLIs modernas, GitHub CLI, **zsh + plugins**, prompts, pokemon-colorscripts, tmux, yazi, fastfetch, Termux-API, aliases, IA tools (**tgpt + opencommit**), Fira Code, stow + dotfiles, parcheo de `.zshrc`, `.gitignore` seguro, rama termux:

```bash
bash ~/dotfiles-dizzi/home/termux-basic-setup.sh
```

### Opción B — Setup mínimo

```bash
bash ~/dotfiles-dizzi/home/termux/quick_termux-setup.sh
# storage + update + git/curl/wget/android-tools + starship
```

---

## 🔤 Alias de Termux

El setup completo (paso 15) los agrega a `~/.termux_aliases`. Detalle en [`home/termux/README.md`](home/termux/README.md).

| Alias | Qué hace |
|---|---|
| `widget` | Abre el selector de Termux:Widget para crear un acceso de inicio (`TermuxCreateShortcutActivity`) |
| `sonido` | Abre el Asistente de sonido de MIUI (volumen por aplicación) |
| `home` | [`miui-home.sh`](home/termux/miui-home.sh): Home real de MIUI con el Ultra Ahorro activo (ADB + Lawnchair; requiere depuración inalámbrica) |

Los atajos de **Termux:Widget** reanudan la sesión anterior como los `.desktop` de `main`: `claude --resume`, `codex resume`, `opencode --continue`, Hermes `--continue` y `agy` vía [`agy-resume`](home/termux/agy-resume).

---

## 🔧 Scripts útiles (`home/termux/`)

| Script | Uso |
|---|---|
| `activar-todo.sh` | Configuración completa: ADB/Shizuku + PIN automático + activar servicios + install en **Termux:Boot** |
| `activar-servicios.sh` / `ver-servicios.sh` | Activar / verificar servicios de accesibilidad |
| `quick-connect.sh` | Conexión rápida ADB |
| [`audio-aplicaciones.sh`](home/termux/AUDIO-APLICACIONES.md) | Abre el control nativo de volumen por app de Xiaomi; funcionamiento confirmado en Redmi Note 9 Pro (`joyeuse`), MIUI 14 Global / Android 12, sin root ni Shizuku. |
| `start_shizuku.sh` / `start_shizuku_enhanced.sh` | Iniciar Shizuku |
| `ejecutar_comando_PIN_sin_ok.sh` | Ejecutar comando PIN sin OK manual |
| `miui-home.sh` | Home real de MIUI con el Ultra Ahorro activo: conecta ADB, alterna Lawnchair para soltar el Home fijado por el Ultra Ahorro y fija `com.miui.home` (alias `home`) |
| `agy-resume` | Abre agy y su selector `/resume` (port Termux del `agy-resume` de `main`) |

---

## 📝 Notas

- **Nunca commitear** `~/.opencommit` ni `*api-keys*` (el setup agrega `**/.opencommit` al `.gitignore`).
- Submódulo **nvim** apunta a la rama `termux` de `dizzi1222/nvim` (config adaptada a Android).
- Stow disponible para enlazar configs: `stow nvim starship --adopt`.

## 📦 Backup del sistema (Linux)

`setup-backup-system.sh` + `BACKUP-SYSTEM.md`: snapshots automáticos Timeshift (ext4) / Snapper (btrfs) antes de `pacman -Syu`.
