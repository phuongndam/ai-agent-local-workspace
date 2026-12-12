# Keeps the local AI team running 24/7. The Windows task "AI-local-team watchdog" (install\08-autostart.ps1)
# runs this at logon and every 5 minutes:
#   - llama-server down               -> start llama-server and the Hermes gateway (team.ps1 -Action start)
#   - llama-server up, gateway down   -> start the gateway
#   - llama-server process alive but /health failing for 20 minutes (hung) -> restart llama-server
# Paused while runtime\team.paused exists: stop-team.bat, stop-llama.bat and kill-all-ai.bat create it,
# start-team.bat removes it. Log: logs\watchdog.log
$ErrorActionPreference = 'Continue'
$root = Split-Path $PSScriptRoot -Parent
$logDir = Join-Path $root 'logs'
New-Item -ItemType Directory -Force $logDir | Out-Null
$log = Join-Path $logDir 'watchdog.log'
$flag = Join-Path $root 'runtime\team.paused'
$stateFile = Join-Path $root 'runtime\watchdog.state'
$team = Join-Path $PSScriptRoot 'team.ps1'
$llama = Join-Path $PSScriptRoot 'llama.ps1'

function Write-Log([string]$m) { Add-Content -Path $log -Value ('{0:yyyy-MM-dd HH:mm:ss} {1}' -f (Get-Date), $m) -Encoding UTF8 }
function Test-Llama { try { (Invoke-RestMethod 'http://127.0.0.1:8080/health' -TimeoutSec 5).status -eq 'ok' } catch { $false } }
function Get-GatewayCount {
    @(Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -and $_.CommandLine -match 'hermes' -and $_.CommandLine -match 'gateway\s+run' }).Count
}

if (Test-Path $flag) { exit 0 }

# Keep the log small (about 1 MB).
if ((Test-Path $log) -and (Get-Item $log).Length -gt 1MB) { Move-Item $log "$log.old" -Force }

$llamaOk = Test-Llama
$llamaProc = @(Get-Process -Name 'llama-server' -ErrorAction SilentlyContinue).Count -gt 0
$gateways = Get-GatewayCount

# Count consecutive failed health checks while the process exists (loading takes 1-3 minutes).
$fails = 0
if (Test-Path $stateFile) { [int]::TryParse((Get-Content $stateFile -Raw).Trim(), [ref]$fails) | Out-Null }
if ($llamaProc -and -not $llamaOk) { $fails++ } else { $fails = 0 }
Set-Content -Path $stateFile -Value $fails -Encoding ASCII

if ($llamaProc -and -not $llamaOk) {
    if ($fails -ge 4) {
        Write-Log "llama-server alive but /health failing for $fails checks -> restart"
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $llama -Action restart *>&1 | Out-File -FilePath $log -Append -Encoding utf8
        Set-Content -Path $stateFile -Value 0 -Encoding ASCII
    }
    exit 0   # still loading (or just restarted): check again next round
}

if (-not $llamaOk -or $gateways -eq 0) {
    Write-Log ("starting team: llama {0}, gateway processes {1}" -f $(if ($llamaOk) { 'ok' } else { 'down' }), $gateways)
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $team -Action start *>&1 | Out-File -FilePath $log -Append -Encoding utf8   # *>> would write UTF-16 into this UTF-8 log
    Write-Log ("after start: llama {0}, gateway processes {1}" -f $(if (Test-Llama) { 'ok' } else { 'down' }), (Get-GatewayCount))
}
