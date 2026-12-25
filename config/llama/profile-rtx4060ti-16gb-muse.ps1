# llama-server settings for: RTX 4060 Ti 16GB + 2x Xeon E5-2680 v2 (no AVX2), model Muse Glimmer 1.5 30B (Meta).
# The whole team runs on it since 2026-12-25 (owner's choice). Qwen4 on the same card: profile-rtx4060ti-16gb.ps1.
# To go back: $LlamaProfileName = 'rtx4060ti-16gb' in config\machine.local.ps1, install\05-setup-agents.ps1, restart.
# Dense model: every layer must be on the card (one layer on this CPU makes it crawl), so what limits it is VRAM.
# Measured 2026-12-25, docs\llama-tuning.md.
@{
    Alias          = 'muse-glimmer-1.5-30b'   # model name clients use
    Quant          = 'IQ3_XXS'        # GSQ-RCO by ISTA-DASLab, about 3 bits: install\02-download-model.ps1 -Model muse
    ModelFile      = 'models\Muse-Glimmer-1.5-30B-GSQ-RCO\Muse-Glimmer-1.5-30B-GSQ-RCO-IQ3_XXS.gguf'
    Vision         = $true            # load mmproj -> image + text input
    Mmproj         = 'models\Muse-Glimmer-1.5-30B-GSQ-RCO\mmproj-Muse-Glimmer-1.5-30B-Q8_0.gguf'
    Host           = '127.0.0.1'      # use 0.0.0.0 + ApiKeyFile to serve other machines on the LAN
    Port           = 8090
    CtxSize        = 131072           # one pool for both slots (KvUnified); the agents compress at 48K tokens
    Parallel       = 2                # at most 2 agents at once: 22 tok/s each, about 41 together
    KvUnified      = $true
    Batch          = 2048
    UBatch         = 256              # as fast as 512 here, 270 MiB less VRAM, and it avoids most of llama.cpp issue 35562 (long contexts)
    FlashAttn      = 'on'
    CacheTypeK     = 'q8_0'
    CacheTypeV     = 'q8_0'
    Ngl            = 99
    NCpuMoe        = $null
    FitTargetMiB   = 512
    UseAllGpus     = $false
    FitTargetMiBSecondGpu = 700
    Threads        = 20               # physical cores (2 sockets x 10)
    ThreadsBatch   = 20
    Numa           = $null
    CacheRamMiB    = 8192             # host-RAM prompt cache: fast switching between agents
    ReasoningEffort= 'high'           # low | medium | high | xhigh; cannot be switched off. 2026-12-25: "medium" is about twice as fast
                                      # but booked a meeting on the wrong date; "high" passed 12 of 12 agent tasks
    ReasoningBudget= 8192             # hard cap on thinking tokens per reply
    SpecType       = $null            # its draft model crashes on this card under Windows (llama.cpp issue 35476)
    SpecDraftNMax  = 3
    ApiKeyFile     = $null
    ExtraArgs      = @('--image-max-tokens', 1536)   # one 1456x819 screenshot; the default reserves more VRAM
    CompressAt     = 49152            # Hermes: compress a session at this many tokens (install\05-setup-agents.ps1)
}
