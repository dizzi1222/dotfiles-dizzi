# Mounts the Kimtigo btrfs SSD into WSL2 at logon.
# Used by the scheduled task "Mount Kimtigo (WSL btrfs)".
# Result: \\wsl.localhost\archlinux\mnt\wsl\PHYSICALDRIVE<N>p1
$ErrorActionPreference = 'Continue'
$env:WSL_UTF8 = 1
$log = Join-Path $PSScriptRoot 'mount-kimtigo.log'
function Write-Log($m) { "$(Get-Date -Format s)  $m" | Add-Content -Path $log -Encoding utf8 }

# Find the disk by name (its number can change), waiting up to 60 s for it to show up.
$disk = $null
for ($i = 0; $i -lt 12 -and -not $disk; $i++) {
    $disk = Get-Disk | Where-Object FriendlyName -like '*kimtigo*' | Select-Object -First 1
    if (-not $disk) { Start-Sleep -Seconds 5 }
}
if (-not $disk) { Write-Log 'Kimtigo not connected; nothing to mount.'; exit 0 }

$dev = "\\.\PHYSICALDRIVE$($disk.Number)"
$mnt = "/mnt/wsl/PHYSICALDRIVE$($disk.Number)p1"

# Already mounted? (ignore errors if no WSL VM is running yet)
$already = wsl.exe -d archlinux -u root -- findmnt -n $mnt 2>$null
if ($already) { Write-Log "Already mounted: $mnt"; exit 0 }

$out = wsl.exe --mount $dev --partition 1 --type btrfs 2>&1 | Out-String
Write-Log "wsl --mount $dev -> exit $LASTEXITCODE : $($out.Trim())"

# Keep the WSL VM alive so the mount doesn't disappear when idle.
Start-Process -WindowStyle Hidden wsl.exe -ArgumentList '-d','archlinux','-u','root','--','sleep','infinity'
Write-Log 'Keep-alive started.'
