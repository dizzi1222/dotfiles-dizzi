<#
.SYNOPSIS
  Instala el montaje automatico del SSD Kimtigo (btrfs) en WSL2 al iniciar sesion.

.DESCRIPTION
  - Copia mount-kimtigo.ps1 a %USERPROFILE%\Scripts
  - Crea la tarea programada "Mount Kimtigo (WSL btrfs)" (permisos de administrador)
  - Copia wslconfig a %USERPROFILE%\.wslconfig SOLO si no existe
  No instala WSL, no monta nada ahora y nunca ejecuta wsl --shutdown.

.EXAMPLE
  .\install-mount-kimtigo.ps1 -WhatIf
  .\install-mount-kimtigo.ps1
#>
#Requires -Version 7.0
[CmdletBinding(SupportsShouldProcess)]
param()

$ErrorActionPreference = 'Stop'
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not ([Security.Principal.WindowsPrincipal]$identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Ejecuta este instalador en PowerShell 7 como administrador.'
}

$taskName = 'Mount Kimtigo (WSL btrfs)'
$source   = Join-Path $PSScriptRoot 'mount-kimtigo.ps1'
$destDir  = Join-Path $env:USERPROFILE 'Scripts'
$dest     = Join-Path $destDir 'mount-kimtigo.ps1'
$wslCfg   = Join-Path $env:USERPROFILE '.wslconfig'

# 1. Script de montaje
if ($PSCmdlet.ShouldProcess($dest, 'Copiar mount-kimtigo.ps1')) {
    New-Item -ItemType Directory -Path $destDir -Force | Out-Null
    Copy-Item -LiteralPath $source -Destination $dest -Force
}

# 2. Limite de memoria de WSL (nunca pisa una configuracion existente)
if (Test-Path -LiteralPath $wslCfg) {
    Write-Host "Ya existe $wslCfg; no se toca."
} elseif ($PSCmdlet.ShouldProcess($wslCfg, 'Crear .wslconfig')) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'wslconfig') -Destination $wslCfg
}

# 3. Tarea programada
if ($PSCmdlet.ShouldProcess($taskName, 'Registrar tarea programada')) {
    $action = New-ScheduledTaskAction -Execute (Get-Command pwsh).Source `
        -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$dest`""
    $trigger = New-ScheduledTaskTrigger -AtLogOn -User $identity.Name
    $trigger.Delay = 'PT20S'
    $principal = New-ScheduledTaskPrincipal -UserId $identity.Name -LogonType Interactive -RunLevel Highest
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
        -ExecutionTimeLimit ([TimeSpan]::Zero) -StartWhenAvailable
    Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal `
        -Settings $settings -Description 'Mounts the Kimtigo btrfs SSD into WSL2 (archlinux) at logon.' -Force | Out-Null
    Write-Host "Tarea '$taskName' registrada. Se ejecutara en el proximo inicio de sesion."
}
