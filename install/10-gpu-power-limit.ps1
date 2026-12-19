# Caps the GPU power limit at every Windows start (nvidia-smi -pl resets on reboot).
# Why: the machine powered off hard 4 times on 2026-12-11..14 (Kernel-Power 41, BugcheckCode 0), twice while the
# RTX 3090 ran at full load. A lower limit cuts the card's power spikes, which can trip the power supply.
# LLM speed barely changes (token generation is limited by memory bandwidth, not by power).
#
# Run ONCE in an Administrator PowerShell:
#   powershell -ExecutionPolicy Bypass -File F:\AI-local-workspace\install\10-gpu-power-limit.ps1            # 280 W
#   powershell -ExecutionPolicy Bypass -File F:\AI-local-workspace\install\10-gpu-power-limit.ps1 -Watts 250
#   powershell -ExecutionPolicy Bypass -File F:\AI-local-workspace\install\10-gpu-power-limit.ps1 -Remove   # back to default
param([ValidateRange(100, 380)][int]$Watts = 280, [switch]$Remove)
$ErrorActionPreference = 'Stop'
$name = 'AI-local GPU power limit'
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) { throw 'Run this in an Administrator PowerShell (right-click PowerShell -> Run as administrator).' }
$smi = (Get-Command nvidia-smi -ErrorAction Stop).Source
# Only the model's card (most VRAM): a second, small card (display, side jobs) has a much lower power range.
$uuid = (@(& $smi --query-gpu=uuid,memory.total --format=csv,noheader,nounits |
    Sort-Object { [int](("$_" -split ',')[1]) } -Descending)[0] -split ',')[0].Trim()

if ($Remove) {
    Unregister-ScheduledTask -TaskName $name -Confirm:$false -ErrorAction SilentlyContinue
    $default = [int][double]((& $smi -i $uuid --query-gpu=power.default_limit --format=csv,noheader,nounits | Select-Object -First 1).Trim())
    & $smi -i $uuid -pl $default | Out-Null
    Write-Host "Removed task '$name'; power limit back to $default W."
    exit 0
}

$action = New-ScheduledTaskAction -Execute $smi -Argument "-i $uuid -pl $Watts"
$trigger = New-ScheduledTaskTrigger -AtStartup
$trigger.Delay = 'PT30S'   # let the NVIDIA driver load first
$principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 2)
Register-ScheduledTask -TaskName $name -Action $action -Trigger $trigger -Principal $principal -Settings $settings `
    -Description "nvidia-smi -pl $Watts at startup (F:\AI-local-workspace\install\10-gpu-power-limit.ps1)" -Force | Out-Null
& $smi -i $uuid -pl $Watts | Out-Null
$now = (& $smi -i $uuid --query-gpu=power.limit --format=csv,noheader | Select-Object -First 1).Trim()
Write-Host "Task '$name' registered (runs at every start). Power limit now: $now"
