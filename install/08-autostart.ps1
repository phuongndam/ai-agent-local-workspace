# Registers the Windows task "AI-local-team watchdog" for the current user: at logon and every 5 minutes it runs
# scripts\watchdog.ps1, which starts llama-server and the Hermes gateway when they are down (24/7 operation).
#   powershell -ExecutionPolicy Bypass -File install\08-autostart.ps1            # install / update
#   powershell -ExecutionPolicy Bypass -File install\08-autostart.ps1 -Remove    # remove
# Runs only while the user is logged on (no stored password). After a reboot someone must log in.
# Pause without removing: create runtime\team.paused (stop-team.bat does), start-team.bat removes it.
param([switch]$Remove)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$name = 'AI-local-team watchdog'

if ($Remove) {
    Unregister-ScheduledTask -TaskName $name -Confirm:$false -ErrorAction SilentlyContinue
    Write-Host "removed task '$name'"
    exit 0
}

$script = Join-Path $root 'scripts\watchdog.ps1'
# conhost --headless: no console window flashes every 5 minutes (Windows 11).
$action = New-ScheduledTaskAction -Execute 'conhost.exe' `
    -Argument "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$script`"" -WorkingDirectory $root
$user = "$env:USERDOMAIN\$env:USERNAME"
$atLogon = New-ScheduledTaskTrigger -AtLogOn -User $user
$atLogon.Delay = 'PT1M'
$every5 = New-ScheduledTaskTrigger -Once -At (Get-Date).Date -RepetitionInterval (New-TimeSpan -Minutes 5)
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable `
    -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 30)
$principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
Register-ScheduledTask -TaskName $name -Action $action -Trigger @($atLogon, $every5) -Settings $settings `
    -Principal $principal -Description 'Keeps llama-server and the Hermes gateway running (F:\AI-local-workspace\scripts\watchdog.ps1).' -Force | Out-Null
Get-ScheduledTask -TaskName $name | Select-Object TaskName, State
Write-Host "OK: '$name' runs at logon and every 5 minutes. Log: $root\logs\watchdog.log"
