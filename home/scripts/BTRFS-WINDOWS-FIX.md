# Btrfs en Windows con WinBtrfs (Kimtigo 128 GB / Sharge 512 GB)

**Fecha:** 2026-12-07  
**Equipo:** Lenovo 20QV0008US — Windows 11 Pro 26200 — Secure Boot ON

---

## 1. Discos detectados

| # | Modelo | Bus | Tamaño | Estado |
|---|---|---|---|---|
| 0 | KXG60ZNV512G KIOXIA | NVMe | 476,9 GB | Online (Windows C:) |
| 1 | kimtigo SSD 128GB | SATA | 119,2 GB | Btrfs (1 partición) |
| 2 | SHARGE DISK | USB | 476,9 GB | Btrfs (1 partición) |

Particiones Btrfs confirmadas por superbloque `_BHRfS_M`.

---

## 2. Instalación de WinBtrfs v1.10

```powershell
# Descarga
Invoke-WebRequest -Uri 'https://github.com/maharmstone/btrfs/releases/download/v1.10/btrfs-1.10.zip' -OutFile "$env:TEMP\btrfs-1.10.zip"
Expand-Archive "$env:TEMP\btrfs-1.10.zip" "$env:TEMP\btrfs-1.10" -Force

# Instalar (admin)
pnputil /add-driver "$env:TEMP\btrfs-1.10\btrfs.inf" /install
```

Servicio resultante: `btrfs` (KERNEL_DRIVER). Estado esperado tras reiniciar: **RUNNING**.

---

## 3. Secure Boot (sin desactivarlo)

El driver está firmado por Mark Harmstone (certificado **Certum**), pero Secure Boot exige firma Microsoft/WHCP. Solución aplicada: **enrolar la clave en MOK** desde Linux (hecho por el usuario).

Referencia oficial (alternativa):  
`HKLM\SYSTEM\CurrentControlSet\Control\CI\Policy` → DWORD `UpgradedSystem` = `1` → reiniciar.

---

## 4. Fix de registro de las imágenes (YA APLICADO)

Objetivo: que los archivos creados desde Windows aparezcan con **uid/gid 1000** en Linux (tu usuario Arch), vía SID de Windows → UID de Linux.

**SID del usuario:** `S-1-5-21-3698312090-3879378563-2792109022-500`

### Mappings (usuario → uid Linux)
`HKLM\SYSTEM\CurrentControlSet\Services\btrfs\Mappings`

| Nombre | Tipo | Valor |
|---|---|---|
| `S-1-5-21-3698312090-3879378563-2792109022-500` | REG_DWORD | `1000` (0x3e8) |

### GroupMappings (grupos → gid Linux)
`HKLM\SYSTEM\CurrentControlSet\Services\btrfs\GroupMappings`

| Nombre | Tipo | Valor |
|---|---|---|
| `S-1-5-32-545` (BUILTIN\Users) | REG_DWORD | `1000` (0x3e8) |
| `S-1-5-21-3698312090-3879378563-2792109022-500` | REG_DWORD | `1000` (0x3e8) |

### Comandos equivalentes (admin)
```powershell
reg add "HKLM\SYSTEM\CurrentControlSet\Services\btrfs\Mappings" /v "S-1-5-21-3698312090-3879378563-2792109022-500" /t REG_DWORD /d 1000 /f

reg add "HKLM\SYSTEM\CurrentControlSet\Services\btrfs\GroupMappings" /v "S-1-5-32-545" /t REG_DWORD /d 1000 /f
reg add "HKLM\SYSTEM\CurrentControlSet\Services\btrfs\GroupMappings" /v "S-1-5-21-3698312090-3879378563-2792109022-500" /t REG_DWORD /d 1000 /f
```

> Los mappings se leen **al cargar el driver** → requieren reinicio.

### Referencias
- **Video:** https://www.youtube.com/watch?v=h6fc-3CCXbA&t=41s
- **Captura 1 — `GroupMappings`:**

  ![Regedit GroupMappings](assets/regedit-groupmappings.png)

- **Captura 2 — `Mappings`:**

  ![Regedit Mappings](assets/regedit-mappings.png)

---

## 5. Opciones por volumen (opcional)

Subclaves por UUID bajo `HKLM\SYSTEM\CurrentControlSet\Services\btrfs\`:

| Valor | Tipo | Efecto |
|---|---|---|
| `Readonly` | DWORD | 1 = solo lectura |
| `CompressType` | DWORD | 1=zlib, 2=lzo, 3=zstd |
| `ZstdLevel` | DWORD | nivel zstd (default 3) |
| `FlushInterval` | DWORD | segundos entre flushes (default 30) |
| `NoRootDir` | DWORD | 1 = oculta `$Root` |

UUIDs actuales detectados:
- `1128449c-9902-474b-8aca-c12f16f23af7`
- `899cb816-cf81-4bfe-b4c9-11dd97e10978`
- `d7044517-1cbe-4726-b391-43e48ff2bc1e`

---

## 6. Nota importante: disco "Offline" por `wsl --mount`

`wsl --mount \\.\PHYSICALDRIVE1` mantiene el disco **offline en Windows** (`OfflineReason: Policy`) mientras WSL lo tiene montado en `/mnt/wsl/PHYSICALDRIVE1p1`. Por eso `Set-Disk`/`diskpart online` dan **Acceso denegado**.

Antes de usar el disco con WinBtrfs:
```powershell
wsl --unmount \\.\PHYSICALDRIVE1
```
o desinstalar WSL (hecho en esta sesión).

---

## 7. Desinstalación de WSL (2026-12-07)

```powershell
wsl --unregister archlinux
Get-AppxPackage *WindowsSubsystemForLinux* | Remove-AppxPackage
dism.exe /online /disable-feature /featurename:Microsoft-Windows-Subsystem-Linux /norestart
```

- **VirtualMachinePlatform se conserva** (lo usa MuMuPlayer / virtualización).
- VHDX liberado: `ext4.vhdx` ~0,73 GB.
- Requiere reinicio para completar.

---

## 8. Resultado esperado tras reiniciar

1. `sc query btrfs` → RUNNING
2. Kimtigo y Sharge visibles en Explorer con letra (p. ej. `D:`, `E:`)
3. Archivos creados desde Windows → owner `1000:1000` en Linux
4. Chrome → Guardar como… → letra del Kimtigo

---

## 9. Fix: SHARGE (y otros USB) no montan en WinBtrfs 1.10

### Problema
- WinBtrfs 1.10 **no monta particiones Btrfs en USB** si el tipo GPT es `0fc63daf-8483-4772-8e79-3d69d8477de4` ("Linux filesystem").
- Windows marca la partición como `IsHidden: True` y el driver escanea al boot pero ignora ese tipo en medios removibles.
- Issue upstream: https://github.com/maharmstone/btrfs/issues/805 (abierto desde v1.10, confirmado en Windows 11 26200).

### Solución permanente
Cambiar el tipo GPT a **Microsoft basic data** (`ebd0a0a2-b9e5-4433-87c0-68b6b72699c7`). **No borra datos**, solo cambia la etiqueta de la partición.

```powershell
# (Admin) Identifica el disco USB (ej. 2)
Get-Disk | Where FriendlyName -match 'SHARGE'

# Cambia el tipo de la partición 1
Set-Partition -DiskNumber 2 -PartitionNumber 1 -GptType '{ebd0a0a2-b9e5-4433-87c0-68b6b72699c7}'

# Verifica
Get-Partition -DiskNumber 2 | Select PartitionNumber,GptType,IsHidden
# Debe mostrar: GptType = ebd0a0a2-...  IsHidden = False
```

### Verificación
1. Desconecta y reconecta el USB → debe montar al momento (hot-plug).
2. Si no, reinicia una vez → monta al arranque.
3. En `mountvol` y Explorer aparece con letra (ej. `F:`).

> El fix persiste en la partición; no hay que repetirlo salvo que reformatees.
