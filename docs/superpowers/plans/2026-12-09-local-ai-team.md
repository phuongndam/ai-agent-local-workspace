# Local AI Team (Qwen4 + llama.cpp + Hermes + OpenCode) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One Windows machine serves Qwen4-35B-A3B (400K ctx, vision) through llama.cpp and runs a 4-agent Hermes team plus OpenCode on it, all controllable by BAT files and reproducible from this repo.

**Architecture:** One `llama-server` (1 slot, RAM prompt cache) at `http://127.0.0.1:8080/v1`; Hermes Agent (native Windows) with profiles `default`(lead) / `coder` / `researcher` / `operator` pointing at it; one multiplexed Hermes gateway for Mattermost (off until tokens exist); OpenCode + MCP servers (Windows-MCP, Playwright MCP, chrome-devtools-mcp) share the same endpoint.

**Tech Stack:** llama.cpp b13091 (CUDA 13.5), PowerShell 5.1 + BAT, uv/uvx (Python 3.14), Node 24/npx, Hermes Agent, OpenCode v2.

**Spec:** `docs/design.md`

## Global Constraints
- Context: `-c 400000`; vision via `--mmproj models\Qwen4-35B-A3B-GSQ-RCO\mmproj-Qwen4-35B-A3B-BF16.gguf`.
- `--parallel 1`; Hermes `delegation.max_concurrent_children: 1` (sequential on this machine).
- Endpoint `http://127.0.0.1:8080/v1`, model alias `qwen4-35b-a3b`.
- No secret (bot token, API key) in git: secrets live in Hermes `.env` files or `*.local.*` files.
- Scripts ASCII-only (PowerShell 5.1 reads BOM-less files as ANSI).
- Nothing auto-starts with Windows.
- Telemetry off: `ANONYMIZED_TELEMETRY=false` (Windows-MCP), `--no-usage-statistics` (chrome-devtools-mcp).

## Review Focus
- `start-llama.bat` while already running or port 8080 busy -> prints status / clear error, never a second server.
- Agent request while the model is still loading (HTTP 503) -> client waits/retries; Hermes request timeout must exceed load time.
- Two agents asking at once -> second request queues behind the first; no VRAM OOM.
- `kill-all-ai.bat` -> kills only llama-*, Hermes, OpenCode, this project's MCP/agent-browser processes; the user's own Chrome/node/python survive.
- `git status` after configuring tokens -> no `.env` / `*.local.*` file staged.

---

### Task 1: llama.cpp runtime, model, BAT control
**Files:** `install\01-install-llamacpp.ps1`, `install\02-download-model.ps1`, `config\llama\*.ps1`, `config\machine.local.ps1.example`, `scripts\llama.ps1`, `scripts\*-llama.bat`, `scripts\kill-all-ai.bat`, `docs\llama-tuning.md`
**Produces:** endpoint `http://127.0.0.1:8080/v1` model `qwen4-35b-a3b`; `scripts\llama.ps1 -Action start|stop|kill|killall|status|restart`.
- [x] `scripts\start-llama.bat /nopause` -> "Ready after N s", `/props` shows `n_ctx 400000` and vision modality.
- [x] Text: POST `/v1/chat/completions` "1+1=?" -> answer contains `2`.
- [x] Image: POST with a generated PNG containing the text `QWEN4 OK` -> answer contains `QWEN4`.
- [x] Measure VRAM / tokens per second with `--fit` defaults; pin `NCpuMoe` + numbers in `docs\llama-tuning.md`; try `SpecType draft-mtp`, keep only if faster.
- [x] `start-llama.bat` again -> "already running". `stop-llama.bat` -> process gone, VRAM back to idle (~1.1 GB). `kill-llama.bat` on a running server -> gone within 3 s.
- [x] Commit.

### Task 2: OpenCode + MCP servers
**Files:** `install\03-install-tools.ps1`, `config\opencode\opencode.json`, `config\mcp\mcp-servers.md`, `scripts\start-chrome-agent.bat`
**Consumes:** Task 1 endpoint. **Produces:** commands `uvx windows-mcp serve`, `npx -y @playwright/mcp@latest --caps=vision`, `npx -y chrome-devtools-mcp@latest --browserUrl http://127.0.0.1:9222 --no-usage-statistics`; Chrome debug profile `runtime\chrome-agent-profile`.
- [x] Install OpenCode (official Windows build), `uv tool install windows-mcp`, `npm i -g @playwright/mcp chrome-devtools-mcp`, Playwright chromium.
- [x] Write OpenCode global config (schema of the installed version) with provider `llamacpp` + 3 MCP servers; copy kept in `config\opencode\`.
- [x] `opencode run "Reply with exactly: OPENCODE OK"` -> output contains `OPENCODE OK`; `opencode mcp list` shows 3 servers connected.
- [x] Commit.

### Task 3: Hermes Agent + 4 agents
**Files:** `install\04-install-hermes.ps1`, `install\05-setup-agents.ps1`, `config\hermes\base-config.yaml`, `config\hermes\souls\{lead,coder,researcher,operator}.md`, `config\hermes\mattermost.env.example`, `scripts\start-team.bat`, `scripts\stop-team.bat`, `scripts\hermes-chat.bat`
**Consumes:** Task 1 endpoint, Task 2 MCP commands.
- [x] Install Hermes (official `install.ps1`, read before running); `hermes --version`.
- [x] Base config: provider llamacpp -> 8080, model `qwen4-35b-a3b`, `context_length: 400000`, MCP servers per role, `delegation.max_concurrent_children: 1`.
- [x] Create profiles `coder`, `researcher`, `operator`; SOUL.md per role (Vietnamese); `.env` with Mattermost placeholders (gateway refuses to start without tokens).
- [x] Each agent: `hermes -p <name> chat -q "Ban la ai? Tra loi 1 cau."` -> role-appropriate answer via local model.
- [x] Tool check: operator lists open windows via Windows-MCP; researcher opens a page via Playwright MCP.
- [x] Commit.

### Task 4: Docs + end-to-end
**Files:** `README.md`, `docs\setup-guide.md`, `docs\mattermost-setup.md`, `docs\multi-machine.md`
- [x] README quick start; Mattermost bot creation + env keys; notes for the 4060 Ti / 3090 machines and cloud API offload.
- [x] End-to-end: start-llama -> lead agent delegates a small task to coder -> stop-team -> kill-all-ai -> VRAM idle.
- [x] `git status` clean of secrets; commit.

## Status (2026-12-09)
All tasks done and verified on the 4060 Ti machine (numbers in `docs/llama-tuning.md`, `docs/agents.md`).
Open items that need the owner: Mattermost bot tokens (`docs/mattermost-setup.md`), BIOS PCIe Gen3, one-time `hermes computer-use install --upgrade` (UAC). Live Mattermost chat is untested until tokens exist.
