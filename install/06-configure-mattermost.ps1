# Writes Mattermost settings from config\hermes\mattermost.local.env into each agent's Hermes .env.
#   powershell -ExecutionPolicy Bypass -File install\06-configure-mattermost.ps1
# Agents: default profile = lead, coder, researcher, operator, content, sales (a missing token = that agent skipped).
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$src = Join-Path $root 'config\hermes\mattermost.local.env'
if (-not (Test-Path $src)) { throw "Missing $src. Copy config\hermes\mattermost.env.example to it and fill it in." }

$v = @{}
foreach ($line in Get-Content $src -Encoding UTF8) {
    if ($line -match '^\s*([A-Z_]+)\s*=\s*(.*)\s*$') { $v[$Matches[1]] = $Matches[2].Trim() }
}
foreach ($k in 'MATTERMOST_URL', 'MATTERMOST_ALLOWED_USERS', 'MATTERMOST_TEAM_CHANNEL') {
    if (-not $v[$k]) { throw "$k is empty in $src" }
}

$hermesHome = Join-Path $root 'runtime\hermes'      # HERMES_HOME (see install\04-install-hermes.ps1)
$agents = [ordered]@{
    lead       = @{ Home = $hermesHome; Token = $v['LEAD_TOKEN']; Free = $true }
    coder      = @{ Home = (Join-Path $hermesHome 'profiles\coder'); Token = $v['CODER_TOKEN']; Free = $false }
    researcher = @{ Home = (Join-Path $hermesHome 'profiles\researcher'); Token = $v['RESEARCHER_TOKEN']; Free = $false }
    operator   = @{ Home = (Join-Path $hermesHome 'profiles\operator'); Token = $v['OPERATOR_TOKEN']; Free = $false }
    content    = @{ Home = (Join-Path $hermesHome 'profiles\content'); Token = $v['CONTENT_TOKEN']; Free = $false }
    sales      = @{ Home = (Join-Path $hermesHome 'profiles\sales'); Token = $v['SALES_TOKEN']; Free = $false }
}

function Set-EnvLines([string]$file, [hashtable]$pairs) {
    $lines = @()
    if (Test-Path $file) { $lines = @(Get-Content $file -Encoding UTF8) }
    foreach ($k in $pairs.Keys) {
        $new = "$k=$($pairs[$k])"
        $idx = -1
        for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match "^\s*#?\s*$k\s*=") { $idx = $i; break } }
        if ($idx -ge 0) { $lines[$idx] = $new } else { $lines += $new }
    }
    [IO.File]::WriteAllLines($file, [string[]]$lines, (New-Object Text.UTF8Encoding $false))
}

foreach ($name in $agents.Keys) {
    $a = $agents[$name]
    if (-not $a.Token) { Write-Host "skip $name (no token)" -ForegroundColor Yellow; continue }
    if (-not (Test-Path $a.Home)) { throw "Hermes home for $name not found: $($a.Home). Run install\05-setup-agents.ps1 first." }
    $pairs = [ordered]@{
        MATTERMOST_URL              = $v['MATTERMOST_URL']
        MATTERMOST_TOKEN            = $a.Token
        MATTERMOST_ALLOWED_USERS    = $v['MATTERMOST_ALLOWED_USERS']
        MATTERMOST_HOME_CHANNEL     = $v['MATTERMOST_TEAM_CHANNEL']
        MATTERMOST_ALLOWED_CHANNELS = $v['MATTERMOST_TEAM_CHANNEL']
        MATTERMOST_REPLY_MODE       = 'thread'
        MATTERMOST_REQUIRE_MENTION  = 'true'
        MATTERMOST_ALLOW_BOTS       = 'mentions'     # other agents only when they @mention this one
    }
    # Default: every agent (the lead too) answers only when @mentioned (or in a DM). A free-response lead
    # also picks up messages meant for another bot or a human, and the GPU then runs the same job twice.
    # LEAD_FREE_RESPONSE=true in mattermost.local.env brings back "the lead answers without @".
    if ($a.Free) {
        $pairs['MATTERMOST_FREE_RESPONSE_CHANNELS'] = if ($v['LEAD_FREE_RESPONSE'] -eq 'true') { $v['MATTERMOST_TEAM_CHANNEL'] } else { '' }
    }
    if ($v['BOT_USER_IDS']) { $pairs['MATTERMOST_BOT_USERS'] = $v['BOT_USER_IDS'] }
    Set-EnvLines (Join-Path $a.Home '.env') $pairs
    Write-Host "configured Mattermost for $name" -ForegroundColor Green
}
Write-Host 'Done. Start the team with scripts\start-team.bat'
