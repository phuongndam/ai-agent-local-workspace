# Tinh chỉnh llama.cpp: số đo thật trên máy 4060 Ti

Đo ngày 2026-12-09, llama.cpp b13091 (CUDA 13.5), Qwen4-35B-A3B GSQ-RCO **IQ3_XXS**, n-gram BF16, mmproj trên GPU, `--parallel 1`. Context hiện tại: **196.608 token (192K)**. Các số đo ban đầu dùng 400K.

Máy: RTX 4060 Ti 16GB (**PCIe Gen3 x8** từ 2026-12-09, trước đó Gen2), 2× Xeon E5-2680 v2 (không AVX2), 80GB DDR3-1066.

Đo lại máy khác hoặc sau khi đổi cấu hình: chạy `scripts\start-llama.bat`, rồi `scripts\bench-llama.bat`.

## Context 192K + PCIe Gen3 (hiện tại)

| Cấu hình | Expert trên CPU | Sinh chữ (prompt ngắn) | Đọc prompt (24K token) | Sinh chữ sau 24K context |
|---|---|---|---|---|
| A: KV q8_0, `-ub 512` | 9/40 layer | 30,3 tok/s | 475 tok/s | 17,1 tok/s |
| C: KV q8_0, `-ub 1024` | 10/40 | 29,1 tok/s | 652 tok/s | 17,9 tok/s |
| **D: KV q8_0, `-b 2048 -ub 2048`** (đang dùng) | 13/40 | 25,1 tok/s | **824 tok/s** | **21,9 tok/s** |

KV cache ở 192K chỉ bằng một nửa so với 400K (~2,2GB thay vì ~4,3GB ở q8_0). VRAM dư ra cho phép đưa thêm 11-12 layer expert lên GPU. So với 400K (cùng cấu hình D): sinh chữ **+60%** (15,7 → 25,1), đọc prompt **+53%** (540 → 824). Thực tế: lượt đầu của OpenCode giảm từ 45 xuống 26 giây.
Muốn quay lại 400K: đặt `CtxSize = 400000` trong profile, `context_length` trong Hermes (`install\05-setup-agents.ps1`) và `limit.context` trong `config\opencode\opencode.json`.

## Context 400K + PCIe Gen3

| Cấu hình | Sinh chữ (prompt ngắn) | Đọc prompt (24K token) | Sinh chữ sau 24K context |
|---|---|---|---|
| A: KV q8_0, `-ub 512` | 18,6 tok/s | 279 tok/s | 18,8 tok/s |
| C: KV q8_0, `-ub 1024` | 17,1 tok/s | 430 tok/s | 17,5 tok/s |
| **D: KV q8_0, `-b 2048 -ub 2048`** (đang dùng) | 15,7 tok/s | **540 tok/s** | 16,3 tok/s |
| E: KV q8_0, `-b 4096 -ub 4096` | 4,0 tok/s | 498 tok/s | 4,1 tok/s |

Gen3 tăng tốc đọc prompt 11-19% và sinh chữ ~2-10% so với Gen2. Mức tăng nhỏ hơn dự kiến, vì giờ nút cổ chai là sức tính của GPU và CPU cũ chứ không còn là PCIe. Batch 4096 làm compute buffer quá lớn, đẩy thêm nhiều expert ra CPU, nên sinh chữ sụp xuống còn 4 tok/s. C là lựa chọn cân bằng nếu agent của bạn sinh nhiều chữ hơn là đọc.

## Kết quả với PCIe Gen2 (lần đo đầu)

| Cấu hình | Expert trên CPU | Sinh chữ (prompt ngắn) | Đọc prompt (24K token) | Sinh chữ sau 24K context |
|---|---|---|---|---|
| A: KV q8_0, `-ub 512` | 20/40 layer | 19,4 tok/s | 234 tok/s | 16,9 tok/s |
| **D: KV q8_0, `-b 2048 -ub 2048`** (đang dùng) | 25/40 | 15,4 tok/s | **488 tok/s** | 15,4 tok/s |
| H: K q8_0 + V q4_0, ub 2048 | ~22/40 | 17,2 tok/s | 535 tok/s | 11,8 tok/s |
| F: KV q4_0, ub 2048 | ~17/40 | 19,5 tok/s | 616 tok/s | 12,5 tok/s |
| D + MTP (`--spec-type draft-mtp`, n=3) | 25/40 | 4,7 tok/s | 323 tok/s | 4,3 tok/s |
| KV f16, ub 512 (chỉ ước lượng) | 33/40 | n/a | n/a | n/a |

- Lần nạp model mất 35-50 giây (`start-llama.bat` tự chờ tới khi sẵn sàng).
- VRAM khi chạy khoảng 15,5-15,9 / 16,4 GB. RAM tiến trình khoảng 6-7 GB, chưa tính cache file của Windows.
- Vision: ảnh 640×360 mất ~255 token, trả lời trong ~8 giây.

## Vì sao chọn D
- Agent liên tục đọc prompt dài (prompt hệ thống, kết quả tool, file, trang web), nên tốc độ đọc prompt quan trọng hơn vài token/giây khi sinh chữ.
- Khi prompt lớn, phần expert nằm trên CPU được copy sang GPU qua PCIe theo từng batch. Batch 2048 copy ít lần hơn batch 512, nên đọc prompt nhanh gần gấp đôi (Gen3: 540 so với 279 tok/s).
- KV **q8_0** có đường decode sparse-FA riêng trên CUDA, nên tốc độ sinh chữ ổn định khi context dài. q4_0 nhanh hơn khi context ngắn nhưng chậm hẳn khi dài, và kém chính xác hơn.
- MTP speculative decoding chậm hơn 3 lần trên máy này (expert nằm trên CPU), nên tắt.

## Ước lượng thời gian
- Lượt đầu của một agent (prompt hệ thống + tool ~15-25K token): khoảng 20-40 giây ở 192K (30-60 giây ở 400K).
- Các lượt sau dùng lại cache, chỉ đọc phần mới, nên nhanh hơn nhiều. `--cache-ram 16384` giữ cache của từng agent khi chuyển qua lại.
- Đọc đầy 192K token: khoảng 4-6 phút (chậm dần khi context lớn lên). Đó là **giới hạn tối đa**, không phải mức nên dùng thường xuyên; Hermes tự nén lịch sử khi gần đầy.

## PCIe Gen3 (đã bật)
Bo ASRock Rack EP2C602 + Xeon E5 v2: BIOS P1.80 → **Advanced → North Bridge Configuration** → `PCIE3 Link Speed` và `PCIE4 & PCIE5 Link Speed` = **Gen3** (card ở khe nối CPU1, Root Port 3A).
Kiểm tra: `nvidia-smi --query-gpu=pcie.link.gen.max,pcie.link.gen.gpucurrent --format=csv`. Giá trị max phải là 3. Lúc rảnh, gen hiện tại tự hạ về 1 để tiết kiệm điện, khi chạy model sẽ lên 3.

## Đổi cấu hình
Sửa `config\llama\profile-rtx4060ti-16gb.ps1`, hoặc ghi đè riêng cho một máy trong `config\machine.local.ps1` (xem file `.example`), rồi chạy `scripts\restart-llama.bat`.
