# Configures the Hermes agent team (6 agents, 4 departments) on top of the local llama-server. Idempotent: safe to re-run.
#   powershell -ExecutionPolicy Bypass -File install\05-setup-agents.ps1
# Agents (Hermes profiles): default = lead (dieu hanh); Marketing: content, researcher; Sales: sales; IT: coder, operator.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$rootFwd = $root -replace '\\', '/'
$env:HERMES_HOME = Join-Path $root 'runtime\hermes'
$hermes = Join-Path $env:HERMES_HOME 'bin\hermes.exe'
if (-not (Test-Path $hermes)) { throw 'Hermes not installed. Run install\04-install-hermes.ps1 first.' }

function Invoke-HermesCmd { & $hermes @args 2>&1 | ForEach-Object { "$_" } | Where-Object { $_ -match '\S' } | Select-Object -Last 1 }
function Set-Cfg([string]$profileName, [string]$key, [string]$value) {
    if ($profileName -eq 'default') { Invoke-HermesCmd config set $key $value } else { Invoke-HermesCmd -p $profileName config set $key $value }
}
# SOUL files are committed without the owner's name: {{OWNER_MENTION}} becomes @<OWNER_USERNAME> from the
# gitignored config\hermes\mattermost.local.env (re-run this script after changing it).
$ownerMention = '(chu may - OWNER_USERNAME chua dat)'
$mmLocal = Join-Path $root 'config\hermes\mattermost.local.env'
if (Test-Path $mmLocal) {
    $line = Get-Content $mmLocal -Encoding UTF8 | Where-Object { $_ -match '^\s*OWNER_USERNAME\s*=\s*(\S+)' } | Select-Object -First 1
    if ($line -and $line -match '=\s*(\S+)') { $ownerMention = '@' + $Matches[1] }
}
function Install-Soul([string]$name, [string]$dest) {
    $text = [IO.File]::ReadAllText((Join-Path $root "config\hermes\souls\$name.md"), [Text.Encoding]::UTF8)
    [IO.File]::WriteAllText($dest, $text.Replace('{{OWNER_MENTION}}', $ownerMention), (New-Object Text.UTF8Encoding $false))
}

# 1. Lead (default profile) -> local llama.cpp, sequential work. Model name, context and thinking level come from the
#    server's profile (config\llama\profile-*.ps1), so the agents always ask for the model that is running.
. (Join-Path $root 'config\llama\load-profile.ps1')
$llm = Get-LlamaProfile -Root $root
$base = [ordered]@{
    'model.default'                          = $llm.Alias
    'model.provider'                         = 'custom'
    'model.base_url'                         = 'http://127.0.0.1:8090/v1'
    'model.api_key'                          = 'local-no-key'
    'model.context_length'                   = "$($llm.CtxSize)"
    'model.supports_vision'                  = "$([bool]$llm.Vision)".ToLower()   # Hermes cannot tell for a local model
    'agent.image_input_mode'                 = 'native'   # pictures go to the model itself, not through a description by a helper call
    'agent.reasoning_effort'                 = $llm.ReasoningEffort   # Qwen4's chat template accepts only low/high/xhigh ("medium" -> HTTP 400 + retry)
    'auxiliary.title_generation.model_upgrade_enabled' = 'false'  # keep the instant title; no extra model call on the one GPU slot
    # The loop guard keys a whole channel, and a human message only resets it for the bot it @mentions. With the
    # default (false) the lead's 2nd hand-off to a worker within 10 min of that worker's report was dropped as
    # "reply_to_reply". Chatter is still capped by max_hops and by the "no confirm-only replies" rule in the SOULs.
    'gateway.bot_loop_guard.bot_replies_expect_reply' = 'true'
    # A department pipeline (lead -> A -> lead -> B -> lead ...) is one chain for the lead: every hand-off back is a hop.
    'gateway.bot_loop_guard.max_hops'                 = '12'
    # Compress long sessions at 64K tokens instead of ~147K (75% floor of a 192K window): an operator session
    # full of UI snapshots reached 84K, and every prompt-cache miss then re-reads it at ~500 tok/s.
    'compression.threshold_tokens'           = "$(if ($llm.CompressAt) { $llm.CompressAt } else { 65536 })"
    'delegation.max_concurrent_children'     = '1'
    'kanban.max_in_progress'                 = '1'        # Windows default is "no cap": one GPU -> one worker
    'kanban.max_in_progress_per_profile'     = '1'
    'kanban.dispatch_interval_seconds'       = '15'
    'cron.proactive'                         = 'false'    # Hermes 1.1 would otherwise suggest scheduled jobs in the channel
    'auxiliary.vision.provider'              = 'main'
    'auxiliary.vision.model'                 = $llm.Alias
    'auxiliary.vision.timeout'               = '600'
    'auxiliary.compression.provider'         = 'main'
    'auxiliary.compression.model'            = $llm.Alias
    'auxiliary.title_generation.provider'    = 'main'
    'auxiliary.title_generation.model'       = $llm.Alias
}
foreach ($k in $base.Keys) { Set-Cfg 'default' $k $base[$k] }
Install-Soul 'lead' (Join-Path $env:HERMES_HOME 'SOUL.md')
foreach ($plat in 'cli', 'mattermost') { Invoke-HermesCmd tools enable --platform $plat kanban | Out-Null }

# 2. Other agents: clone the lead's config, then give each its own SOUL and tools
$descriptions = [ordered]@{
    default    = 'Truong nhom (AI Lead): dieu hanh cac phong Marketing / Sales / IT, giao viec tuan tu, nhan ban giao, tong hop ket qua.'
    coder      = 'Lap trinh vien (AI Coder, phong IT): viet/sua code cho cac phong, chay lenh terminal, git, test, OpenCode.'
    researcher = 'Nghien cuu thi truong (AI Researcher, phong Marketing): tim kiem, doc va thao tac trang web bang Playwright va Chrome cua agent.'
    operator   = 'Dieu khien may (AI Operator, phong IT): thao tac phan mem Windows bang chuot/ban phim that qua Windows-MCP va computer use.'
    content    = 'Content Marketing (AI Content, phong Marketing): ke hoach noi dung, caption, dang/len lich bai tren Social CMS.'
    sales      = 'Sales (AI Sales, phong Sales): chao hang, kich ban tra loi khach, theo doi so lieu bai dang (chi doc).'
}
foreach ($name in 'coder', 'researcher', 'operator', 'content', 'sales') {
    $home2 = Join-Path $env:HERMES_HOME "profiles\$name"
    if (-not (Test-Path $home2)) { Invoke-HermesCmd profile create $name --clone | Out-Null; Write-Host "created profile $name" }
    Install-Soul $name (Join-Path $home2 'SOUL.md')
    # keep the shared local-model settings in sync
    foreach ($k in $base.Keys) { if ($k -notlike 'kanban.*') { Set-Cfg $name $k $base[$k] | Out-Null } }
}
# The lead only plans and hands work over: thinking "low" cut its output from ~7.4K to ~1.3K tokens per
# hand-off with the same quality (docs\operations.md). The workers keep "high".
Set-Cfg 'default' 'agent.reasoning_effort' 'low' | Out-Null
# Screen control is many small steps: with "low" Muse passed 10 of 10 tasks on a mock PC, about 10 s per step (2026-12-25).
if ($llm.Alias -like 'muse*') {
    Set-Cfg 'operator' 'agent.reasoning_effort' 'low' | Out-Null
    # "low" is no hard limit: one step once took 7 minutes of thinking. A named provider can send a cap with every request.
    $prov = [ordered]@{ 'api' = $base['model.base_url']; 'api_key' = $base['model.api_key']; 'default_model' = $llm.Alias; 'extra_body.thinking_budget_tokens' = '800' }
    foreach ($k in $prov.Keys) { Set-Cfg 'operator' "providers.local-capped.$k" $prov[$k] | Out-Null }
    Set-Cfg 'operator' 'model.provider' 'local-capped' | Out-Null
}
# ai-operator may use the background actions of computer_use without asking each time (owner, 2026-12-25). Actions that take
# over the screen ("foreground") and dangerous shell commands still ask. One entry per action: no wildcard, no --yolo.
$cua = 'click', 'double_click', 'right_click', 'middle_click', 'drag', 'scroll', 'type', 'key', 'set_value', 'focus_app' | ForEach-Object { '"cua:{0}:background"' -f $_ }
Set-Cfg 'operator' 'command_allowlist' ('[' + ($cua -join ',') + ']').Replace('"', '\"') | Out-Null
foreach ($name in $descriptions.Keys) { Invoke-HermesCmd profile describe $name --text $descriptions[$name] | Out-Null }

# 3. MCP servers per agent (appended once; edit runtime\hermes\profiles\<name>\config.yaml later if needed)
foreach ($name in 'researcher', 'operator') {
    $cfg = Join-Path $env:HERMES_HOME "profiles\$name\config.yaml"
    $text = Get-Content $cfg -Raw -Encoding UTF8
    if ($text -match '(?m)^mcp_servers:') { Write-Host "$name already has mcp_servers (left unchanged)"; continue }
    $block = (Get-Content (Join-Path $root "config\hermes\mcp-$name.yaml") -Raw -Encoding UTF8).Replace('{{ROOT}}', $rootFwd)
    [IO.File]::AppendAllText($cfg, $block, (New-Object Text.UTF8Encoding $false))
    Write-Host "added MCP servers to $name"
}

# 4. owner-ping plugin: @mentions the owner on Mattermost replies that need a decision / approval / report.
#    Each profile discovers plugins in its own home, so it is copied into every profile.
$ownerName = $ownerMention.TrimStart('@')
foreach ($name in 'default', 'coder', 'researcher', 'operator', 'content', 'sales') {
    $home3 = if ($name -eq 'default') { $env:HERMES_HOME } else { Join-Path $env:HERMES_HOME "profiles\$name" }
    $dst = Join-Path $home3 'plugins\owner-ping'
    New-Item -ItemType Directory -Force $dst | Out-Null
    Copy-Item (Join-Path $root 'config\hermes\plugins\owner-ping\*') $dst -Force
    if ($ownerMention.StartsWith('@')) { [IO.File]::WriteAllText((Join-Path $dst 'owner.txt'), $ownerName, (New-Object Text.UTF8Encoding $false)) }
    if ($name -eq 'default') { Invoke-HermesCmd plugins enable owner-ping | Out-Null } else { Invoke-HermesCmd -p $name plugins enable owner-ping | Out-Null }
}

Invoke-HermesCmd profile list
Write-Host 'OK: agents ready. Test: scripts\hermes-chat.bat coder   |  Mattermost: docs\mattermost-setup.md'
