# Control script for the Hermes agent team. Actions:
#   start   make sure llama-server is up, then open the HERMES-TEAM window (one gateway for all 4 agents)
#   run     (used by start) run the gateway in the current window
#   stop    stop the gateway (graceful, then force)
#   off     the owner's "turn the AI team off / free VRAM": pause the watchdog now, then after -DelaySeconds
#           stop llama-server + gateway + MCP (llama.ps1 -Action killall) and post [XONG] to ~ai-team as ai-lead
#           (-ReplyTo <post id> puts it in that thread). Returns at once, so ai-lead can run it on itself.
#           -DryRun: pause nothing, kill nothing, post nothing; log what would happen to logs\team-off.log.
#   status  gateway + agents + kanban board
#   chat    open an interactive chat with one agent: -Agent lead|content|researcher|sales|coder|operator
param(
    [ValidateSet('start', 'run', 'stop', 'off', 'off-now', 'status', 'chat')]
    [string]$Action = 'status',
    [ValidateSet('lead', 'default', 'content', 'researcher', 'sales', 'coder', 'operator')]
    [string]$Agent = 'lead',
    [ValidateRange(0, 600)]
    [int]$DelaySeconds = 20,
    [ValidatePattern('^[a-z0-9]{0,32}$')]
    [string]$ReplyTo = '',
    [switch]$DryRun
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
    # check the body, not just HTTP 200: on 2026-12-21 a Docker web app took port 8080 and answered 200 to every path
    try { return (Invoke-RestMethod -TimeoutSec 3 'http://127.0.0.1:8090/health').status -eq 'ok' } catch { return $false }
}

$PausedFlag = Join-Path $Root 'runtime\team.paused'   # while it exists the watchdog leaves the team off
$OffLog = Join-Path $Root 'logs\team-off.log'
function Write-OffLog([string]$Message) {
    New-Item -ItemType Directory -Force (Split-Path $OffLog) | Out-Null
    Add-Content -Path $OffLog -Value ('{0:yyyy-MM-dd HH:mm:ss} {1}' -f (Get-Date), $Message) -Encoding UTF8
}
# KEY=VALUE pairs from the gitignored config\hermes\mattermost.local.env. Tokens are never printed or logged.
function Get-MattermostEnv {
    $kv = @{}
    $file = Join-Path $Root 'config\hermes\mattermost.local.env'
    if (Test-Path $file) {
        foreach ($line in Get-Content $file -Encoding UTF8) {
            if ($line -match '^\s*([A-Z_]+)\s*=\s*(.*?)\s*$') { $kv[$Matches[1]] = $Matches[2].Trim('"', "'") }
        }
    }
    $kv
}
function Invoke-Mattermost([hashtable]$Mm, [string]$Method, [string]$Path, $Body = $null) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $req = @{
        Method = $Method; Uri = $Mm['MATTERMOST_URL'].TrimEnd('/') + $Path; TimeoutSec = 30; UseBasicParsing = $true
        Headers = @{ Authorization = 'Bearer ' + $Mm['LEAD_TOKEN'] }
    }
    if ($null -ne $Body) {
        $req.Body = [Text.Encoding]::UTF8.GetBytes(($Body | ConvertTo-Json -Compress))
        $req.ContentType = 'application/json; charset=utf-8'
    }
    Invoke-RestMethod @req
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
    'off' {
        # The shutdown runs in a process WMI starts (child of WmiPrvSE, outside this process tree and any job object):
        # ai-lead runs this from its own terminal tool, and killall then takes down the gateway with its whole tree.
        $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$PSCommandPath`"",
            '-Action', 'off-now', '-DelaySeconds', $DelaySeconds)
        if ($ReplyTo) { $argList += @('-ReplyTo', $ReplyTo) }
        if ($DryRun) { $argList += '-DryRun' }
        $cmd = '"' + (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') + '" ' + ($argList -join ' ')
        if (-not $DryRun) { New-Item -ItemType File -Force $PausedFlag | Out-Null }   # from now on the watchdog leaves the team off
        $startup = New-CimInstance -ClassName Win32_ProcessStartup -ClientOnly -Property @{ ShowWindow = [uint16]0 }
        $r = Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{
            CommandLine = $cmd; CurrentDirectory = $Root; ProcessStartupInformation = $startup }
        if ($r.ReturnValue -ne 0) { throw "Could not start the shutdown process (Win32_Process.Create returned $($r.ReturnValue))." }
        $tag = if ($DryRun) { ' (DRY RUN: nothing is paused, stopped or posted)' } else { '' }
        Write-OffLog ("off requested{0}: shutdown process PID {1} in {2} s, reply-to '{3}'" -f $tag, $r.ProcessId, $DelaySeconds, $ReplyTo)
        Write-Host ("AI team turns off in {0} s{1}: llama-server, the Hermes gateway (all 6 agents), MCP servers, agent browsers." -f $DelaySeconds, $tag) -ForegroundColor Yellow
        Write-Host 'The watchdog is paused, so nothing restarts by itself. ai-lead posts [XONG] to ~ai-team when it is done.' -ForegroundColor Yellow
        Write-Host 'Cancel before then, or turn back on later: scripts\start-team.bat' -ForegroundColor Yellow
    }
    'off-now' {
        Start-Sleep -Seconds $DelaySeconds
        if (-not $DryRun -and -not (Test-Path $PausedFlag)) {
            Write-OffLog 'runtime\team.paused is gone (start-team.bat during the delay?): shutdown cancelled.'
            return
        }
        if ($DryRun) {
            foreach ($p in Get-CimInstance Win32_Process | Where-Object { $_.Name -eq 'llama-server.exe' -or ($_.CommandLine -and $_.CommandLine -match 'hermes(\.exe)?["\s]+.*gateway') }) {
                Write-OffLog ('DRY RUN: llama.ps1 -Action killall would stop {0} PID {1}' -f $p.Name, $p.ProcessId)
            }
        } else {
            Write-OffLog 'stopping: llama.ps1 -Action killall'
            & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'llama.ps1') -Action killall *>&1 |
                ForEach-Object { "$_" } | Out-File -FilePath $OffLog -Append -Encoding utf8
        }
        $vram = 'không đọc được'
        try {
            # the model's card = the one with the most VRAM (a second, smaller card may drive the display)
            $q = @(& nvidia-smi --query-gpu=memory.used,memory.total --format=csv,noheader,nounits |
                Sort-Object { [int](("$_" -split ',')[1]) } -Descending)[0] -split ','
            $vram = '{0} / {1} MiB' -f $q[0].Trim(), $q[1].Trim()
        } catch { }
        $mm = Get-MattermostEnv
        if (-not $mm['MATTERMOST_URL'] -or -not $mm['LEAD_TOKEN'] -or -not $mm['MATTERMOST_TEAM_CHANNEL']) {
            Write-OffLog 'mattermost.local.env lacks MATTERMOST_URL / LEAD_TOKEN / MATTERMOST_TEAM_CHANNEL: no [XONG] posted.'
            return
        }
        $owner = if ($mm['OWNER_USERNAME']) { '@' + $mm['OWNER_USERNAME'] } else { '' }
        $what = if ($DryRun) { '(chạy thử, chưa tắt gì)' } else { 'llama-server, gateway của 6 agent và các tiến trình MCP đã dừng.' }
        $message = "[XONG] $owner Đã tắt AI team: $what VRAM đang dùng: $vram. Watchdog đang tạm dừng nên team **không** tự bật lại. " +
            'Bật lại: bấm đúp `scripts\start-team.bat` trên máy.'
        $post = @{ channel_id = $mm['MATTERMOST_TEAM_CHANNEL']; message = $message }
        if ($ReplyTo) { $post.root_id = $ReplyTo }
        try {
            if ($DryRun) {
                $me = Invoke-Mattermost $mm 'GET' '/api/v4/users/me'
                $shown = if ($owner) { $message.Replace($owner, '@OWNER') } else { $message }
                Write-OffLog ("DRY RUN: token OK for @{0}; would post to channel {1}, root '{2}': {3}" -f $me.username, $post.channel_id, $ReplyTo, $shown)
            } else {
                $r = Invoke-Mattermost $mm 'POST' '/api/v4/posts' $post
                Write-OffLog ("posted [XONG] as ai-lead: post {0}" -f $r.id)
            }
        } catch {
            Write-OffLog ("Mattermost call failed: {0}" -f $_.Exception.Message)
        }
    }
    'run' {
        $Host.UI.RawUI.WindowTitle = 'HERMES-TEAM gateway (6 agent) | đóng cửa sổ = watchdog bật lại sau 5 phút; tắt hẳn: scripts\kill-all-ai.bat'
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
