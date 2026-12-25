# Downloads Qwen4-35B-A3B GSQ-RCO GGUF (one build) + n-gram table + vision projector
# from Hugging Face into models\Qwen4-35B-A3B-GSQ-RCO, then hard-links the n-gram table
# as the build's 2nd split file (no extra disk space; same NTFS volume).
#
#   powershell -ExecutionPolicy Bypass -File install\02-download-model.ps1
#   powershell -ExecutionPolicy Bypass -File install\02-download-model.ps1 -Quant IQ2_S -Ngram Q8_0
#   powershell -ExecutionPolicy Bypass -File install\02-download-model.ps1 -Model muse   # the team's model on a 16 GB card since 2026-12-25 (14.7 GB)
param(
    [ValidateSet("qwen4","muse")][string]$Model = "qwen4",
    [ValidateSet("IQ2_S","Q2_K_XL","IQ3_XXS","IQ3_S","Q3_K_XXS","Q3_K","Q3_K_XL","Q4_K_S")][string]$Quant = "IQ3_XXS",
    [ValidateSet("BF16","Q8_0")][string]$Ngram = "BF16",
    [string]$Repo = "ISTA-DASLab/Qwen4-35B-A3B-GSQ-RCO-GGUF"
)
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$modelDir = Join-Path $root "models\Qwen4-35B-A3B-GSQ-RCO"
if ($Model -eq "qwen4") { New-Item -ItemType Directory -Force $modelDir | Out-Null }

$uvx = (Get-Command uvx -ErrorAction SilentlyContinue).Source
if (-not $uvx) { $uvx = Join-Path $env:APPDATA "Python\Python314\Scripts\uvx.exe" }
if (-not (Test-Path $uvx)) { throw "uvx not found. Run: py -m pip install uv" }

$env:HF_HUB_ENABLE_HF_TRANSFER = "0"
# Normal hf-xet mode (~60 MB/s here). High-performance mode failed with "memory allocation ... failed" on
# 2026-12-14 while llama-server and Docker's WSL VM held most of the commit limit.
$env:HF_XET_HIGH_PERFORMANCE = "0"
# Keep the Hugging Face and uv caches on F: (C: is for Windows only).
if (-not $env:HF_HOME) { $env:HF_HOME = Join-Path $root "runtime\hf-home" }
if (-not $env:UV_CACHE_DIR) { $env:UV_CACHE_DIR = Join-Path $root "runtime\uv-cache" }
if ($Model -eq "muse") {
    # Muse Glimmer 1.5 30B, about 3 bits, with the 8-bit image reader: config\llama\profile-rtx4060ti-16gb-muse.ps1
    $museDir = Join-Path $root "models\Muse-Glimmer-1.5-30B-GSQ-RCO"
    & $uvx --from "huggingface_hub" hf download "ISTA-DASLab/Muse-Glimmer-1.5-30B-GSQ-RCO-GGUF" `
        "Muse-Glimmer-1.5-30B-GSQ-RCO-IQ3_XXS.gguf" "mmproj-Muse-Glimmer-1.5-30B-Q8_0.gguf" --local-dir $museDir
    if ($LASTEXITCODE -ne 0) { throw "hf download failed (re-run this script to resume)" }
    Write-Host "OK: model ready in $museDir"
    exit 0
}
Write-Host "Downloading $Repo ($Quant + ngram $Ngram + mmproj) to $modelDir ..."
# exact file names (hf >= 1.0 treats extra --include values as file names)
& $uvx --from "huggingface_hub" hf download $Repo `
    "Qwen4-35B-A3B-GSQ-RCO-$Quant-00001-of-00002.gguf" `
    "ngram/Qwen4-35B-A3B-ngram-$Ngram.gguf" `
    "mmproj-Qwen4-35B-A3B-BF16.gguf" `
    --local-dir $modelDir
if ($LASTEXITCODE -ne 0) { throw "hf download failed (re-run this script to resume)" }

$part1 = Join-Path $modelDir "Qwen4-35B-A3B-GSQ-RCO-$Quant-00001-of-00002.gguf"
$part2 = Join-Path $modelDir "Qwen4-35B-A3B-GSQ-RCO-$Quant-00002-of-00002.gguf"
$ngramFile = Join-Path $modelDir "ngram\Qwen4-35B-A3B-ngram-$Ngram.gguf"
if (-not (Test-Path $part1)) { throw "Missing $part1" }
if (-not (Test-Path $ngramFile)) { throw "Missing $ngramFile" }
if (Test-Path $part2) { Remove-Item $part2 -Force }
New-Item -ItemType HardLink -Path $part2 -Target $ngramFile | Out-Null
Write-Host "Linked n-gram table as $part2"
Get-ChildItem $modelDir -Recurse -Filter *.gguf | Select-Object FullName, @{n='GB';e={[math]::Round($_.Length/1GB,2)}} | Format-Table -AutoSize
Write-Host "OK: model ready"
