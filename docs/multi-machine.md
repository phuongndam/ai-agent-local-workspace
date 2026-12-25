# Ghi chú: dựng lại trên các máy khác

Dự án này là một git repo, nên clone sang máy khác rồi chạy các script `install\` theo thứ tự. Model, runtime, log và token **không** nằm trong git; script sẽ tải lại model và runtime.

## Các máy dự kiến
| Máy | GPU | Profile llama | Ghi chú |
|---|---|---|---|
| Máy 1 (đã dựng) | RTX 4060 Ti 16GB, PCIe Gen3 x8, 80GB DDR3 | `rtx4060ti-16gb-muse` | Muse Glimmer 1.5 nằm trọn trên card; xem `docs\llama-tuning.md`. Profile `rtx4060ti-16gb` là Qwen4 |
| Máy 2 | RTX 4060 Ti 16GB | `rtx4060ti-16gb-muse` | Muse: tốc độ như máy 1. Với Qwen4 (`rtx4060ti-16gb`), nếu CPU có AVX2 và PCIe Gen3/4 thì sẽ nhanh hơn máy 1; đo lại |
| Máy 3 | RTX 3090 24GB | `rtx3090-24gb` | IQ3_XXS 14GB + KV 192K q8_0 (~2,2GB) + vision gần như chắc chắn vừa hết trong GPU, nhanh hơn nhiều. Chưa thử |

Script tự chọn profile theo VRAM (≥ 23GB thì dùng `rtx3090-24gb`). Muốn ép chọn thì tạo `config\machine.local.ps1` từ file `.example`.

## Các bước trên máy mới
```powershell
git clone <repo-url> F:\AI-local-workspace
cd F:\AI-local-workspace
powershell -ExecutionPolicy Bypass -File install\01-install-llamacpp.ps1   # -Cuda 12.4 nếu driver cũ
powershell -ExecutionPolicy Bypass -File install\02-download-model.ps1 -Model muse   # 14,7GB, cho card 16GB
powershell -ExecutionPolicy Bypass -File install\02-download-model.ps1     # Qwen4, ~57GB: cho RTX 3090, hoặc để quay lại Qwen4
powershell -ExecutionPolicy Bypass -File install\03-install-tools.ps1      # OpenCode + MCP
powershell -ExecutionPolicy Bypass -File install\04-install-hermes.ps1
powershell -ExecutionPolicy Bypass -File install\05-setup-agents.ps1
# điền config\hermes\mattermost.local.env, rồi:
powershell -ExecutionPolicy Bypass -File install\06-configure-mattermost.ps1
# điền config\hermes\projects.local.env (token agent Social CMS của máy này), rồi:
powershell -ExecutionPolicy Bypass -File install\07-link-projects.ps1
```
Yêu cầu sẵn có: Windows 10/11, driver NVIDIA mới, Git, Node.js 20+ (npm), Python 3.14 (`py`), Chrome.

Token **không** dùng chung giữa các máy:
- **Bot Mattermost:** mỗi máy một bộ 4 bot riêng (xem `docs\mattermost-setup.md`). Hai gateway dùng chung một token thì cả hai cùng trả lời.
- **Token agent Social CMS:** mỗi máy tạo một token riêng, đặt tên theo máy, để có thể thu hồi riêng.
- **Mã nguồn dự án:** clone về máy mới. Nếu đường dẫn khác `E:\...`, sửa trong `projects\*\README.md` và `config\hermes\souls\lead.md`, `coder.md`.

## Chia việc giữa nhiều máy (sau này)
Mỗi máy chỉ chạy tuần tự **một** model, nên có hai cách mở rộng:
1. **Mỗi máy một nhóm agent:** ví dụ máy 3090 chạy `coder` + `operator`, máy 4060 Ti chạy `lead` + `researcher`. Mỗi máy có llama-server và Hermes gateway riêng, mỗi agent vẫn giữ bot Mattermost riêng. Các agent gặp nhau trong cùng kênh `~ai-team`.
2. **Một gateway, nhiều model server:** llama-server trên máy khác mở cho mạng LAN (`Host = '0.0.0.0'` + `ApiKeyFile` trong `config\machine.local.ps1`). Trong Hermes, trỏ `model.base_url` của agent đó tới `http://<ip-máy-kia>:8090/v1`.

> Không mở cổng 8090 ra Internet. Chỉ dùng trong LAN hoặc qua VPN (ví dụ Tailscale), và luôn đặt API key.

## Giảm tải bằng AI cloud
Muốn một agent dùng model cloud (ví dụ Claude, GPT, Gemini, OpenRouter): sửa `model.provider` / `model.default` trong `config.yaml` của agent đó (`hermes -p <tên> model` để chọn bằng menu), rồi đặt API key trong `.env` của agent đó. Các agent khác vẫn chạy local. Trưởng nhóm dùng model cloud là lựa chọn hiệu quả nhất: nó lập kế hoạch tốt hơn, còn các agent làm việc nặng vẫn chạy local miễn phí.
