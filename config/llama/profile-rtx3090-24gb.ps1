# llama-server settings for a 24GB card (RTX 3090). Measured 2026-12-14 (docs\llama-tuning.md): everything on
# the GPU, llama-server 17.9 GB VRAM with IQ3_XXS / 18.9 GB with IQ3_S, 88-95 tok/s generation, ~2000 tok/s prompt.
@{
    Quant          = 'IQ3_XXS'        # owner's choice (2026-12-14 21:00); IQ3_S: +1 GB VRAM, slightly lower perplexity
    Vision         = $true
    Alias          = 'qwen4-35b-a3b'
    Host           = '127.0.0.1'
    Port           = 8090
    CtxSize        = 196608
    Parallel       = 1
    Batch          = 2048
    UBatch         = 512              # raise to 2048 if experts end up on CPU
    FlashAttn      = 'on'
    CacheTypeK     = 'q8_0'
    CacheTypeV     = 'q8_0'
    Ngl            = $null
    NCpuMoe        = $null            # expected 0 on 24 GB (everything on GPU)
    FitTargetMiB   = 1024
    Threads        = [Math]::Max(4, [int]([Environment]::ProcessorCount / 2))
    ThreadsBatch   = [Math]::Max(4, [int]([Environment]::ProcessorCount / 2))
    Numa           = $null
    CacheRamMiB    = 6144              # 6 GB prompt cache. 16384 let llama-server grow to 38.7 GB and, with Docker's WSL VM (~20 GB), hit the 84 GB commit limit: bad_alloc, exit 0xC0000409 (2026-12-15 16:24)
    ReasoningEffort= 'high'
    SpecType       = $null
    SpecDraftNMax  = 3
    ApiKeyFile     = $null
    ExtraArgs      = @()
}
