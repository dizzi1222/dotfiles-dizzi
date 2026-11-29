# Kimtigo (btrfs) en Windows con WSL2

Monta el SSD Kimtigo al iniciar sesión, sin WinBtrfs y sin desactivar Secure Boot.

## Requisitos

- WSL2 y la distro `archlinux`: `wsl --install archlinux --no-launch`
- PowerShell 7 como administrador

## Instalar

```powershell
.\install-mount-kimtigo.ps1 -WhatIf
.\install-mount-kimtigo.ps1
```

La carpeta queda en `\\wsl.localhost\archlinux\mnt\wsl\PHYSICALDRIVE1p1` (el número puede cambiar; no tiene letra de unidad).

## Uso

```powershell
# Montar a mano
Start-ScheduledTask -TaskName 'Mount Kimtigo (WSL btrfs)'
# Desmontar antes de desconectar el SSD (cambia el número si hace falta)
wsl --unmount \\.\PHYSICALDRIVE1
```

## Importante

- `wsl --shutdown` **desmonta el disco**. No lo uses mientras se copian archivos.
- Solo monta al iniciar sesión: no remonta si WSL se cierra o conectas el disco después.
- Mientras está montado, Windows lo muestra como "Offline". Es normal: no lo inicialices.
- `wslconfig` limita WSL a 2 GB. Se copia como `.wslconfig` solo si no existe, y se aplica cuando WSL reinicia.
- Log: `%USERPROFILE%\Scripts\mount-kimtigo.log`
