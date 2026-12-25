# llama-server settings for: RTX 4060 Ti 16GB (PCIe Gen3 x8) + 80GB RAM + 2x Xeon E5-2680 v2 (no AVX2)
# Returned as a hashtable; scripts\llama.ps1 turns it into command-line flags.
# Per-machine overrides: config\machine.local.ps1 (see config\machine.local.ps1.example)
@{
    Quant          = 'Q3_K_XXS'       # IQ2_S | Q2_K_XL | IQ3_XXS | IQ3_S | Q3_K_XXS | Q3_K ... (see install\02-download-model.ps1)
                                      # 2026-12-18: Q3_K_XXS (12.96 GB on GPU vs 14.03 for IQ3_XXS) leaves fewer experts on the CPU
    Vision         = $true            # load mmproj -> image + text input
    Alias          = 'qwen4-35b-a3b'  # model name clients use
    Host           = '127.0.0.1'      # use 0.0.0.0 + ApiKeyFile to serve other machines on the LAN
    Port           = 8090
    CtxSize        = 196608           # 192K tokens (<200K; model native max: 1,048,576). 400000 also works, slower
    Parallel       = 2                # 2026-12-19: 2 slots, so a Mattermost request is not stuck behind a cron job's call
    KvUnified      = $true            # one shared 192K KV pool: each slot may use the whole context (sum of both <= 192K)
    Batch          = 2048             # -b  } 2048/2048 doubles prompt speed here (PCIe-bound expert copies),
    UBatch         = 2048             # -ub }  costs ~3 tok/s generation (PCIe Gen3); 1024 = balanced. See docs\llama-tuning.md
    FlashAttn      = 'on'
    CacheTypeK     = 'q8_0'           # q8_0 KV halves VRAM vs f16; has a CUDA sparse-FA decode path
    CacheTypeV     = 'q8_0'
    Ngl            = $null            # $null = let --fit decide (default: fit on)
    NCpuMoe        = $null            # $null = let --fit decide how many expert layers go to CPU RAM
    FitTargetMiB   = 2048             # VRAM margin --fit leaves free. 256 only suits a second card driving the display (GTX 1050 Ti, 19-21/12).
                                      # 2026-12-23: the display is back on this card and Chrome 3D work spikes to ~5.6 GB; without the margin
                                      # generation fell to 0.1-4 tok/s. 1024 = faster when nothing else uses the GPU
    UseAllGpus     = $false           # $true: the model may also use the second card's VRAM (CUDA 12.x build for a GTX 10xx).
                                      # Tried 2026-12-19 with the GTX 1050 Ti: --fit split = prompt 46 tok/s (was 979); experts-only
                                      # on the 1050 Ti = out of VRAM, crash. Kept off; see docs\llama-tuning.md
    FitTargetMiBSecondGpu = 700       # with UseAllGpus: VRAM margin left on the second card (it also drives the display)
    Threads        = 20               # physical cores (2 sockets x 10)
    ThreadsBatch   = 20
    Numa           = $null            # e.g. 'distribute' (dual-socket); measured: see docs\llama-tuning.md
    CacheRamMiB    = 8192             # host-RAM prompt cache: fast switching between agents. 2026-12-17: llama-server holds 15.8 GB private RAM right after load,
                                      # so 16384 could reach ~35 GB and, with Docker's WSL VM, the 84 GB commit limit (bad_alloc seen on the 3090, docs\operations.md #27)
    ReasoningEffort= 'high'           # off | low | high | xhigh (model card numbers use xhigh; 'medium' is rejected with HTTP 400)
    ReasoningBudget= 8192             # hard cap on thinking tokens per reply (-1 = none). 2026-12-19: p90 of replies was 7.4K tokens,
                                      # p99 17.6K (12 min); capping at 8K saves ~15% of generation time. See docs\llama-tuning.md
    SpecType       = $null            # 'draft-mtp' = MTP speculative decoding (only if faster here)
    SpecDraftNMax  = 3
    ApiKeyFile     = $null            # e.g. config\llama\api-keys.local.txt (gitignored)
    ExtraArgs      = @()
}
