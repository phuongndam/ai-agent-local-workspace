# Control script behind the *.bat files. Actions:
#   start    open a new console window running llama-server, wait until /health is OK
#   serve    (used by start) run llama-server in the current window
#   stop     graceful stop (Ctrl+C), force-kill after a timeout
#   kill     force-kill every llama-*.exe immediately and show freed VRAM/RAM
#   killall  kill + Hermes gateway, OpenCode, MCP servers and agent browsers started by this project
#   status   process, port, health, context size, VRAM, RAM
#   restart  stop + start
param(
    [ValidateSet('start', 'serve', 'stop', 'kill', 'killall', 'status', 'restart')]
    [string]$Action = 'status',
    [int]$WaitSeconds = 900
)
$ErrorActionPreference = 'Stop'
$Root = Split-Path $PSScriptRoot -Parent
. (Join-Path $Root 'config\llama\load-profile.ps1')
$P = Get-LlamaProfile -Root $Root
$LogDir = Join-Path $Root 'logs'
New-Item -ItemType Directory -Force $LogDir | Out-Null

function Write-Info($msg, $color = 'Gray') { Write-Host $msg -ForegroundColor $color }

function Get-LlamaServerProcs { @(Get-Process -Name 'llama-server' -ErrorAction SilentlyContinue) }
function Get-AnyLlamaProcs {
    @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -like 'llama-*' -or $_.ProcessName -eq 'llama' })
}

function Get-Health {
    try {
        $r = Invoke-WebRequest -UseBasicParsing -TimeoutSec 3 "$($P.BaseUrl)/health"
        if ("$($r.Content)" -notmatch '"status"\s*:\s*"ok"') { return 0 }   # another program on this port, not llama-server
        return [int]$r.StatusCode
    } catch {
        if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode }
        return 0
    }
}

function Show-Gpu {
    try {
        $rows = & nvidia-smi --query-gpu=name,memory.used,memory.total,utilization.gpu --format=csv,noheader,nounits 2>$null
        foreach ($r in $rows) {
            $f = $r -split ',\s*'
            Write-Info ("GPU  {0}: VRAM {1} / {2} MiB used, load {3}%" -f $f[0], $f[1], $f[2], $f[3]) 'Cyan'
        }
    } catch { Write-Info 'GPU  nvidia-smi not available' 'Yellow' }
    $os = Get-CimInstance Win32_OperatingSystem
    Write-Info ("RAM  {0:N1} GB free of {1:N1} GB" -f ($os.FreePhysicalMemory / 1MB), ($os.TotalVisibleMemorySize / 1MB)) 'Cyan'
}

# UseAllGpus (profile): the model may also use the second card's VRAM. Needs a llama.cpp build whose CUDA version
# still has kernels for that card (GTX 10xx = Pascal: CUDA 12.x build, not 13.x).
function Test-AllGpus { [bool]($P.UseAllGpus -and @($P.GpuUuids).Count -gt 1) }

function Get-ServerArgs([string]$LogFile) {
    $a = @(
        '-m', $P.ModelFile,
        '--alias', $P.Alias,
        '--host', $P.Host, '--port', $P.Port,
        '-c', $P.CtxSize, '-np', $P.Parallel,
        '-fa', $P.FlashAttn, '-ctk', $P.CacheTypeK, '-ctv', $P.CacheTypeV,
        '--jinja', '-t', $P.Threads, '-tb', $P.ThreadsBatch,
        '--cache-ram', $P.CacheRamMiB, '--fit-target', $(if (Test-AllGpus) { "$($P.FitTargetMiB),$($P.FitTargetMiBSecondGpu)" } else { $P.FitTargetMiB }),
        '--metrics', '--log-file', $LogFile
    )
    if ($P.Vision) { $a += @('--mmproj', $P.Mmproj) } else { $a += '--no-mmproj' }
    if ($P.Batch) { $a += @('-b', $P.Batch) }
    if ($P.UBatch) { $a += @('-ub', $P.UBatch) }
    if ($null -ne $P.Ngl) { $a += @('-ngl', $P.Ngl) }
    if ($null -ne $P.NCpuMoe) { $a += @('--n-cpu-moe', $P.NCpuMoe) }
    if ($P.Numa) { $a += @('--numa', $P.Numa) }
    if ($P.ReasoningEffort) { $a += @('--reasoning-effort', $P.ReasoningEffort) }
    if ($P.ReasoningBudget -and $P.ReasoningBudget -gt 0) { $a += @('--reasoning-budget', $P.ReasoningBudget) }
    if ($P.KvUnified) { $a += '--kv-unified' }
    if ($P.SpecType) { $a += @('--spec-type', $P.SpecType, '--spec-draft-n-max', $P.SpecDraftNMax) }
    if ($P.ApiKeyFile) { $a += @('--api-key-file', $P.ApiKeyFile) }
    if ($P.ExtraArgs) { $a += $P.ExtraArgs }
    return , $a
}

function Assert-Installed {
    if (-not $P.Exe -or -not (Test-Path $P.Exe)) { throw "llama-server not installed. Run install\01-install-llamacpp.ps1" }
    if (-not (Test-Path $P.ModelFile)) { throw "Model missing: $($P.ModelFile). Run install\02-download-model.ps1" }
    $part2 = $P.ModelFile -replace '00001-of-00002', '00002-of-00002'
    if (-not (Test-Path $part2)) { throw "N-gram table (split 2) missing: $part2. Run install\02-download-model.ps1" }
    if ($P.Vision -and -not (Test-Path $P.Mmproj)) { throw "Vision projector missing: $($P.Mmproj)" }
}

# Sends Ctrl+C to the console that owns $TargetPid (graceful shutdown of a console app).
function Send-CtrlC([int]$TargetPid) {
    $cs = @'
using System; using System.Runtime.InteropServices;
public static class CtrlCSender {
  [DllImport("kernel32.dll")] static extern bool FreeConsole();
  [DllImport("kernel32.dll")] static extern bool AttachConsole(uint pid);
  [DllImport("kernel32.dll")] static extern bool SetConsoleCtrlHandler(IntPtr h, bool add);
  [DllImport("kernel32.dll")] static extern bool GenerateConsoleCtrlEvent(uint ev, uint grp);
  public static int Send(uint pid) {
    FreeConsole();
    if (!AttachConsole(pid)) return 1;
    SetConsoleCtrlHandler(IntPtr.Zero, true);
    bool ok = GenerateConsoleCtrlEvent(0, 0);
    System.Threading.Thread.Sleep(1500);
    FreeConsole();
    return ok ? 0 : 2;
  }
}
'@
    $script = "Add-Type -TypeDefinition @'`n$cs`n'@`nexit [CtrlCSender]::Send($TargetPid)"
    $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($script))
    $helper = Start-Process powershell.exe -ArgumentList "-NoProfile -NonInteractive -EncodedCommand $enc" -WindowStyle Hidden -PassThru -Wait
    return $helper.ExitCode
}

# Force-kills a process tree; never throws (the process may already be gone).
function Stop-Tree([int]$TargetPid) {
    & cmd.exe /c "taskkill /PID $TargetPid /T /F >nul 2>&1"
}

function Invoke-Kill {
    $procs = Get-AnyLlamaProcs
    if ($procs.Count -eq 0) { Write-Info 'No llama.cpp process running.' 'Green'; return }
    foreach ($proc in $procs) {
        Write-Info ("Killing {0} (PID {1}, {2:N1} GB RAM)" -f $proc.ProcessName, $proc.Id, ($proc.WorkingSet64 / 1GB)) 'Yellow'
        Stop-Tree $proc.Id
    }
    # a killed llama-server can need several seconds to unmap the model files and release VRAM
    $deadline = (Get-Date).AddSeconds(30)
    while ((Get-AnyLlamaProcs).Count -gt 0 -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 500 }
    $left = Get-AnyLlamaProcs
    if ($left.Count -gt 0) { Write-Info "Still running after 30 s: $($left.Id -join ', ')" 'Red' } else { Write-Info 'All llama.cpp processes killed.' 'Green' }
}

function Invoke-Stop([int]$TimeoutSec = 20) {
    $procs = Get-LlamaServerProcs
    if ($procs.Count -eq 0) { Write-Info 'llama-server is not running.' 'Green'; return }
    foreach ($proc in $procs) {
        Write-Info "Sending Ctrl+C to llama-server PID $($proc.Id) ..." 'Yellow'
        [void](Send-CtrlC $proc.Id)
    }
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-LlamaServerProcs).Count -gt 0 -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 500 }
    if ((Get-LlamaServerProcs).Count -gt 0) {
        Write-Info "Still running after $TimeoutSec s -> force kill" 'Yellow'
        foreach ($proc in Get-LlamaServerProcs) { Stop-Tree $proc.Id }
        $deadline = (Get-Date).AddSeconds(30)
        while ((Get-LlamaServerProcs).Count -gt 0 -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 500 }
    }
    Write-Info 'llama-server stopped.' 'Green'
}

function Invoke-KillAll {
    Invoke-Kill
    # Processes started by this project's agents/tools, matched by command line only
    $patterns = @(
        '\\hermes\\', 'hermes(\.exe)?["\s]+.*gateway', 'hermes-agent',
        'opencode',
        'windows-mcp', '@playwright[\\/]mcp', 'playwright-mcp', 'chrome-devtools-mcp', '@browsermcp',
        'chrome-agent-profile', 'ms-playwright[\\/]mcp-'
    )
    $rx = ($patterns -join '|')
    $me = $PID
    $victims = @(Get-CimInstance Win32_Process | Where-Object {
            $_.ProcessId -ne $me -and $_.CommandLine -and $_.CommandLine -match $rx -and $_.CommandLine -notmatch 'llama\.ps1'
        })
    if ($victims.Count -eq 0) { Write-Info 'No agent/MCP processes running.' 'Green' }
    foreach ($v in $victims) {
        if (-not (Get-Process -Id $v.ProcessId -ErrorAction SilentlyContinue)) { continue }   # already gone with its parent
        Write-Info ("Killing {0} (PID {1})" -f $v.Name, $v.ProcessId) 'Yellow'
        Stop-Tree $v.ProcessId
    }
    Start-Sleep -Seconds 2
    $left = @(Get-CimInstance Win32_Process | Where-Object {
            $_.ProcessId -ne $me -and $_.CommandLine -and $_.CommandLine -match $rx -and $_.CommandLine -notmatch 'llama\.ps1'
        })
    if ($left.Count -gt 0) { Write-Info "Still running: $(($left | ForEach-Object { '{0}({1})' -f $_.Name, $_.ProcessId }) -join ', ')" 'Red' }
    else { Write-Info 'All agent / MCP / agent-browser processes stopped.' 'Green' }
}

function Show-Status {
    Write-Info ("Profile: {0} | build {1} | {2} | ctx {3} | parallel {4}" -f $P.Name, $P.Build, $P.Quant, $P.CtxSize, $P.Parallel) 'White'
    $procs = Get-AnyLlamaProcs
    if ($procs.Count -eq 0) { Write-Info 'llama.cpp: NOT running' 'Yellow' }
    foreach ($proc in $procs) {
        Write-Info ("{0} PID {1}: RAM {2:N1} GB, started {3}" -f $proc.ProcessName, $proc.Id, ($proc.WorkingSet64 / 1GB), $proc.StartTime) 'Green'
    }
    $h = Get-Health
    switch ($h) {
        200 { Write-Info "Health: OK  -> $($P.BaseUrl)  (web chat: $($P.BaseUrl)/  API: $($P.BaseUrl)/v1)" 'Green' }
        503 { Write-Info 'Health: LOADING model ...' 'Yellow' }
        0 { Write-Info "Health: no answer on $($P.BaseUrl)" 'Yellow' }
        default { Write-Info "Health: HTTP $h" 'Yellow' }
    }
    if ($h -eq 200) {
        try {
            $props = Invoke-RestMethod -TimeoutSec 5 "$($P.BaseUrl)/props"
            $ctx = $props.default_generation_settings.n_ctx
            $mods = ($props.modalities | ConvertTo-Json -Compress)
            Write-Info "Model: $($props.model_alias) | n_ctx $ctx | modalities $mods" 'Green'
        } catch { }
    }
    Show-Gpu
}

function Invoke-Start {
    if ((Get-LlamaServerProcs).Count -gt 0) {
        Write-Info 'llama-server is already running.' 'Green'
        Show-Status
        return
    }
    Assert-Installed
    $busy = Get-NetTCPConnection -LocalPort $P.Port -State Listen -ErrorAction SilentlyContinue
    if ($busy) { throw "Port $($P.Port) is used by PID $($busy[0].OwningProcess). Stop it or change Port in the profile." }

    Write-Info "Opening the LLAMA-SERVER window ($($P.Quant), ctx $($P.CtxSize), vision $($P.Vision)) ..." 'White'
    $argLine = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Action serve"
    Start-Process powershell.exe -ArgumentList $argLine -WindowStyle Normal | Out-Null

    $t0 = Get-Date
    $seen = $false
    while (((Get-Date) - $t0).TotalSeconds -lt $WaitSeconds) {
        Start-Sleep -Seconds 3
        $running = (Get-LlamaServerProcs).Count -gt 0
        if ($running) { $seen = $true }
        if ($seen -and -not $running) {
            Write-Info 'llama-server exited during startup. Last log lines:' 'Red'
            $last = Get-ChildItem $LogDir -Filter 'llama-server-*.log' | Sort-Object LastWriteTime | Select-Object -Last 1
            if ($last) { Get-Content $last.FullName -Tail 30 }
            exit 1
        }
        $h = Get-Health
        if ($h -eq 200) {
            Write-Info ("Ready after {0:N0} s." -f ((Get-Date) - $t0).TotalSeconds) 'Green'
            # llama uses every physical core (-t 20); at Normal priority a busy Chrome / ffmpeg / UI scan
            # stalls its threads and generation drops from ~22 to <1 tok/s. AboveNormal keeps it ahead.
            foreach ($proc in Get-LlamaServerProcs) { try { $proc.PriorityClass = 'AboveNormal' } catch { } }
            Show-Status
            return
        }
        Write-Host '.' -NoNewline
    }
    Write-Info "`nNot ready after $WaitSeconds s (still loading?). Check the LLAMA-SERVER window / logs." 'Yellow'
}

function Invoke-Serve {
    Assert-Installed
    # 2026-12-17/18: closed or killed by hand, the watchdog brought the whole team back within 5 minutes.
    $Host.UI.RawUI.WindowTitle = "LLAMA-SERVER $($P.Alias) :$($P.Port) | đóng cửa sổ = watchdog bật lại sau 5 phút; tắt hẳn: scripts\kill-all-ai.bat"
    $log = Join-Path $LogDir ("llama-server-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
    $a = Get-ServerArgs $log
    Write-Info "LLAMA-SERVER  (close with scripts\stop-llama.bat, Ctrl+C, or scripts\kill-llama.bat)" 'White'
    if (Test-AllGpus) {
        # Every card, biggest first: CUDA0 = the big card, matching the order of the --fit-target margins.
        $env:CUDA_VISIBLE_DEVICES = ($P.GpuUuids -join ',')
        Write-Info "GPU  $($P.GpuNames -join ' + ') (UseAllGpus)" 'DarkGray'
    } elseif ($P.GpuUuid) {
        # Only the model's card: with a second GPU (display, side jobs) --fit would otherwise spread layers over both.
        $env:CUDA_VISIBLE_DEVICES = $P.GpuUuid
        Write-Info "GPU  $($P.GpuName) ($($P.GpuUuid)) only" 'DarkGray'
    }
    Write-Info "$($P.Exe) $($a -join ' ')" 'DarkGray'
    & $P.Exe @a
    $code = $LASTEXITCODE
    # Keep the exit code: a CUDA error or ggml abort prints only to this window (not to --log-file) and exits
    # with 3; 0xC0000005 = crash; 0xC000013A = Ctrl+C / window closed. (2026-12-15: two silent exits at logon.)
    try {
        Add-Content -Path $log -Encoding utf8 -Value ("[llama.ps1] {0} llama-server exited with code {1} (0x{2:X8})" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $code, $code)
    } catch { }
    # 0 = normal, -1073741510 / 0xC000013A = closed by Ctrl+C
    if ($code -ne 0 -and $code -ne -1073741510 -and $code -ne 130) {
        Write-Info "llama-server exited with code $code. Log: $log" 'Red'
        & cmd.exe /c timeout /t 120
    }
}

switch ($Action) {
    'start' { Invoke-Start }
    'serve' { Invoke-Serve }
    'stop' { Invoke-Stop; Show-Gpu }
    'kill' { Write-Info 'Before:' 'White'; Show-Gpu; Invoke-Kill; Start-Sleep -Seconds 1; Write-Info 'After:' 'White'; Show-Gpu }
    'killall' { Write-Info 'Before:' 'White'; Show-Gpu; Invoke-KillAll; Start-Sleep -Seconds 1; Write-Info 'After:' 'White'; Show-Gpu }
    'status' { Show-Status }
    'restart' { Invoke-Stop; Start-Sleep -Seconds 2; Invoke-Start }
}
