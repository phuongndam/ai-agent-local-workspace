# Control script for the Hermes agent team. Actions:
#   start   make sure llama-server is up, then open the HERMES-TEAM window (one gateway for all 4 agents)
#   run     (used by start) run the gateway in the current window
#   stop    stop the gateway (graceful, then force)
#   status  gateway + agents + kanban board
#   chat    open an interactive chat with one agent: -Agent lead|content|researcher|sales|coder|operator
param(
    [ValidateSet('start', 'run', 'stop', 'status', 'chat')]
    [string]$Action = 'status',
    [ValidateSet('lead', 'default', 'content', 'researcher', 'sales', 'coder', 'operator')]
    [string]$Agent = 'lead'
)
$ErrorActionPreference = 'Stop'
$Root = Split-Path $PSScriptRoot -Parent
$env:HERMES_HOME = Join-Path $Root 'runtime\hermes'
$HermesExe = Join-Path $env:HERMES_HOME 'bin\hermes.exe'
if (-not (Test-Path $HermesExe)) { throw "Hermes not installed. Run install\04-install-hermes.ps1" }
$env:Path = (Join-Path $env:HERMES_HOME 'bin') + ';' + $env:Path
# Drive rule: C: is for Windows and the owner's main software, F: only for local AI. The gateway and everything
# it starts (MCP servers, opencode, python tools) inherit these, so their tools, temp files and caches stay on F:.
# npm tools (opencode, playwright-mcp, chrome-devtools-mcp) live in runtime\npm (install\03-install-tools.ps1).
$Runtime = Join-Path $Root 'runtime'
$env:Path = (Join-Path $Runtime 'npm') + ';' + $env:Path
$env:TEMP = Join-Path $Runtime 'tmp'
$env:TMP = $env:TEMP
$env:npm_config_cache = Join-Path $Runtime 'cache\npm'
$env:UV_CACHE_DIR = Join-Path $Runtime 'cache\uv'
$env:XDG_CACHE_HOME = Join-Path $Runtime 'cache\xdg'
foreach ($d in $env:TEMP, $env:npm_config_cache, $env:UV_CACHE_DIR, $env:XDG_CACHE_HOME) { New-Item -ItemType Directory -Force $d | Out-Null }
# Hermes prints UTF-8 (Vietnamese text, check marks, box lines). Without this, Windows PowerShell decodes it
# with the console's OEM code page (437) and shows mojibake such as "Tß║ío" instead of "Tạo".
$utf8 = New-Object System.Text.UTF8Encoding $false
[Console]::OutputEncoding = $utf8
$OutputEncoding = $utf8

function Invoke-Hermes { & $HermesExe @args 2>&1 | ForEach-Object { "$_" } }
function Get-GatewayProcs {
    @(Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -and $_.CommandLine -match 'hermes' -and $_.CommandLine -match 'gateway\s+run' })
}
function Test-Llama {
    try { return (Invoke-WebRequest -UseBasicParsing -TimeoutSec 3 'http://127.0.0.1:8080/health').StatusCode -eq 200 } catch { return $false }
}

switch ($Action) {
    'start' {
        Remove-Item (Join-Path (Split-Path $PSScriptRoot -Parent) 'runtime\team.paused') -ErrorAction SilentlyContinue   # resume the 24/7 watchdog
        if (-not (Test-Llama)) {
            Write-Host 'llama-server is not running -> starting it first ...' -ForegroundColor Yellow
            & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'llama.ps1') -Action start
            if (-not (Test-Llama)) { throw 'llama-server did not become ready; see the LLAMA-SERVER window.' }
        }
        if ((Get-GatewayProcs).Count -gt 0) {
            Write-Host 'Hermes team gateway is already running.' -ForegroundColor Green
        } else {
            $argLine = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Action run"
            Start-Process powershell.exe -ArgumentList $argLine -WindowStyle Normal | Out-Null
            Start-Sleep -Seconds 8
            Write-Host 'HERMES-TEAM window opened (Mattermost + kanban dispatcher for all 4 agents).' -ForegroundColor Green
        }
        Invoke-Hermes gateway list
    }
    'run' {
        $Host.UI.RawUI.WindowTitle = 'HERMES-TEAM gateway (lead, content, researcher, sales, coder, operator)'
        Write-Host 'HERMES-TEAM gateway. Stop with scripts\stop-team.bat or Ctrl+C.' -ForegroundColor White
        & $HermesExe gateway run
        if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne -1073741510) {
            Write-Host "Gateway exited with code $LASTEXITCODE (logs: $env:HERMES_HOME\logs)" -ForegroundColor Red
            & cmd.exe /c timeout /t 120
        }
    }
    'stop' {
        New-Item -ItemType File -Force (Join-Path (Split-Path $PSScriptRoot -Parent) 'runtime\team.paused') | Out-Null   # pause the 24/7 watchdog (start-team.bat resumes it)
        Invoke-Hermes gateway stop | Select-Object -Last 3
        $deadline = (Get-Date).AddSeconds(15)
        while ((Get-GatewayProcs).Count -gt 0 -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 500 }
        foreach ($proc in Get-GatewayProcs) {
            Write-Host "Force-stopping gateway PID $($proc.ProcessId)" -ForegroundColor Yellow
            & cmd.exe /c "taskkill /PID $($proc.ProcessId) /T /F >nul 2>&1"
        }
        Write-Host 'Hermes team gateway stopped. (llama-server keeps running: stop-llama.bat / kill-all-ai.bat)' -ForegroundColor Green
    }
    'status' {
        Invoke-Hermes gateway status | Select-Object -First 3
        Invoke-Hermes profile list
        Write-Host '--- kanban (latest tasks) ---'
        Invoke-Hermes kanban list | Select-Object -First 15
        if (Test-Llama) { Write-Host 'llama-server: OK' -ForegroundColor Green } else { Write-Host 'llama-server: NOT running' -ForegroundColor Yellow }
    }
    'chat' {
        if (-not (Test-Llama)) { Write-Host 'Start the model first: scripts\start-llama.bat' -ForegroundColor Yellow; exit 1 }
        $p = $Agent; if ($p -eq 'lead') { $p = 'default' }
        $Host.UI.RawUI.WindowTitle = "HERMES chat: $Agent"
        & $HermesExe -p $p chat
    }
}
