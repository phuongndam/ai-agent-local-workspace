# Installs the team's 24/7 schedule (Hermes cron jobs) for the social-growth project. Idempotent: a job with the
# same name is removed and created again. Prompts live in config\hermes\cron\<name>.md (Vietnamese).
#   powershell -ExecutionPolicy Bypass -File install\09-team-schedule.ps1             # install / update
#   powershell -ExecutionPolicy Bypass -File install\09-team-schedule.ps1 -Kickoff    # also start the PLANNING round now
#   powershell -ExecutionPolicy Bypass -File install\09-team-schedule.ps1 -Remove     # remove every job listed here
#   powershell -ExecutionPolicy Bypass -File install\09-team-schedule.ps1 -Only bai-hom-nay,giu-nhip-ngay
#       # update only these jobs (removing a job cancels its live run, so this leaves running jobs alone)
# Jobs fire only while the Hermes gateway runs (scripts\watchdog.ps1 keeps it up). Times are Vietnam time.
param([switch]$Kickoff, [switch]$Remove, [string[]]$Only)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$env:HERMES_HOME = Join-Path $root 'runtime\hermes'
$hermes = Join-Path $env:HERMES_HOME 'bin\hermes.exe'
$promptDir = Join-Path $root 'config\hermes\cron'
$workdir = Join-Path $root 'projects\social-growth'
$tz = 'Asia/Ho_Chi_Minh'

$mm = Join-Path $root 'config\hermes\mattermost.local.env'
$channel = (Get-Content $mm -Encoding UTF8 | Where-Object { $_ -match '^\s*MATTERMOST_TEAM_CHANNEL\s*=' } | Select-Object -First 1) -replace '^\s*MATTERMOST_TEAM_CHANNEL\s*=\s*', ''
if (-not $channel) { throw "MATTERMOST_TEAM_CHANNEL is missing in $mm" }

# profile, name, schedule, deliver (team = post the answer in ~ai-team, local = keep it silent),
# e = reasoning effort for this job only (empty = the profile's own: lead low, others high).
# 2026-12-19: 85% of llama's busy time is generation, mostly reasoning, so routine jobs think less
# and the trend scan runs only at night, leaving daytime for Mattermost requests (docs\llama-tuning.md).
$jobs = @(
    @{ p = 'default';    n = 'bai-hom-nay';    s = '30 5 * * *';         d = 'team'  }   # daily posts (05:30)
    @{ p = 'default';    n = 'giu-nhip-ngay';  s = '0 15 * * *';         d = 'team';  e = 'low' }   # 15:00: no post today yet -> make one ([SILENT] otherwise)
    @{ p = 'researcher'; n = 'quet-xu-huong';  s = '15 0,4 * * *';       d = 'local'; e = 'low' }   # trend scan at night only (00:15, 04:15)
    @{ p = 'researcher'; n = 'ban-tin-vi-mo';  s = '0 7 * * *';          d = 'team'  }   # world macro briefing for the owner (07:00)
    @{ p = 'coder';      n = 'xuong-video';    s = '30 1 * * *';         d = 'local' }   # night video studio (01:30)
    @{ p = 'default';    n = 'so-lieu-ngay';   s = '0 23 * * *';         d = 'team';  e = 'low' }   # daily numbers (23:00)
    @{ p = 'default';    n = 'tong-ket-tuan';  s = '0 20 * * 0';         d = 'team'  }   # weekly review (Sun 20:00)
    @{ p = 'default';    n = 'tong-ket-thang'; s = '0 9 1 * *';          d = 'team'  }   # monthly review (1st, 09:00)
    @{ p = 'default';    n = 'tong-ket-quy';   s = '0 10 1 1,4,7,10 *';  d = 'team'  }   # quarterly review
)
if ($Kickoff) { $jobs += @{ p = 'default'; n = 'khoi-dong-planning'; s = '1m'; d = 'team'; once = $true } }   # once, in 1 minute
if ($Only) {
    $wanted = @($Only | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $known = @($jobs | ForEach-Object { $_.n })
    $unknown = @($wanted | Where-Object { $_ -notin $known })
    if ($unknown) { throw "Unknown job name(s): $($unknown -join ', ')" }
    $jobs = @($jobs | Where-Object { $_.n -in $wanted })
}

function Invoke-ProfileHermes([string]$profileName) {
    # Windows PowerShell 5.1 does not escape " inside native arguments: do it here, or the prompt splits.
    $argv = @($args | ForEach-Object { "$_".Replace('"', '\"') })
    $ErrorActionPreference = 'Continue'
    if ($profileName -eq 'default') { & $hermes @argv 2>&1 } else { & $hermes -p $profileName @argv 2>&1 }
}
function Get-JobIds([string]$profileName, [string]$jobName) {
    $ids = @(); $current = $null
    foreach ($line in (Invoke-ProfileHermes $profileName cron list --all)) {
        if ("$line" -match '^\s{2}([0-9a-f]{8,})\s+\[') { $current = $Matches[1] }
        elseif ($current -and "$line" -match '^\s+Name:\s+(.+?)\s*$') { if ($Matches[1] -eq $jobName) { $ids += $current }; $current = $null }
    }
    $ids
}

$names = if ($Remove) { $jobs + @{ p = 'default'; n = 'khoi-dong-planning' } } else { $jobs }
foreach ($j in $names) {
    foreach ($id in (Get-JobIds $j.p $j.n)) { Invoke-ProfileHermes $j.p cron remove $id | Out-Null; Write-Host "removed $($j.p)/$($j.n) ($id)" }
}
if ($Remove) { exit 0 }

New-Item -ItemType Directory -Force $workdir | Out-Null
foreach ($j in $jobs) {
    $prompt = [IO.File]::ReadAllText((Join-Path $promptDir "$($j.n).md"), [Text.Encoding]::UTF8)
    $deliver = if ($j.d -eq 'team') { "mattermost:$channel" } else { 'local' }
    $extra = if ($j.once) { @('--repeat', '1') } else { @() }   # '1m' alone repeats every minute
    if ($j.e) { $extra += @('--reasoning-effort', $j.e) }
    $out = Invoke-ProfileHermes $j.p cron create $j.s $prompt --name $j.n --deliver $deliver --timezone $tz --no-wrap-response --workdir $workdir @extra
    $next = ($out | Where-Object { "$_" -match 'Next run' } | Select-Object -First 1)
    Write-Host ("{0,-11} {1,-19} {2,-18} {3}" -f $j.p, $j.n, $j.s, "$next".Trim())
}
Write-Host "OK. List: runtime\hermes\bin\hermes.exe cron list   |   -p researcher cron list"
