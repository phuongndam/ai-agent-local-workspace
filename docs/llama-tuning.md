# Tinh chỉnh llama.cpp: số đo thật (RTX 3090 và 4060 Ti)

## Cả đội chuyển sang Muse Glimmer 1.5 (2026-12-25)
Chủ máy chọn Muse Glimmer 1.5 30B (Meta, ra ngày 18/12) cho cả 6 agent, để dùng computer use. Profile: `config\llama\profile-rtx4060ti-16gb-muse.ps1`, bản nén IQ3_XXS của ISTA-DASLab, llama.cpp **b13708**. Các mục bên dưới là số đo của Qwen4.

Muse là model đặc: mỗi chữ dùng toàn bộ trọng số, nên mọi layer phải nằm trên card. Bù lại, CPU cũ và PCIe không còn là nút cổ chai, và hai yêu cầu cùng lúc gần như không làm nhau chậm đi.

| Đo trên máy này | Muse IQ3_XXS (25/12) | Qwen4 Q3_K_XXS |
|---|---|---|
| Sinh chữ, prompt ngắn | 24,1 tok/s | 35–36 ở 64K; 23,5 khi dùng hằng ngày ở 192K |
| Sinh chữ khi đã nạp 21K / 56K token | 21,2 / 18,8 tok/s | 31,1 ở 21K |
| Đọc prompt 21K / 56K token | 899 / 841 tok/s | 1.220 ở 21K |
| Hai yêu cầu cùng lúc | 22,3 tok/s mỗi bên, tổng 41,0 | 18,0 mỗi bên, tổng khoảng 36 |
| VRAM trống sau khi nạp (màn hình cùng card) | 1.685 MiB | theo `FitTargetMiB`, 2.048 MiB |

**Vì sao chọn các số này**
- **Context 128K dùng chung, 2 slot:** hai phiên ở mức nén 48K vẫn còn chỗ. Bộ nhớ context của Muse nhỏ: thêm 64K chỉ tốn khoảng 440 MiB.
- **`-ub 256`:** so với 512, đọc prompt chỉ chậm đi 2%, đỡ 270 MiB VRAM, và giảm lỗi tính lệch ở context dài ([llama.cpp #35562](https://github.com/ggml-org/llama.cpp/issues/35562)).
- **Phần đọc ảnh nằm trên card:** một ảnh 1920×1080 đọc mất 4 giây. Để trên CPU (`--no-mmproj-offload`) thì mất **268 giây**, không dùng được.
- **`--image-max-tokens 1536`:** đủ cho ảnh màn hình khoảng 1456×819. Mức 4096 giữ chỗ thêm khoảng 0,9 GB VRAM.
- **Mức suy nghĩ:** các agent làm việc để `high` (12/12 bài agent). `medium` nhanh gấp đôi nhưng đặt lịch sai ngày trong 1 trên 6 bài; `low` sai một cụm từ khi thêm dấu cho 8 câu. ai-lead và ai-operator để `low`: ai-operator đạt 10/10 việc trên máy tính giả ở mức này, mỗi bước khoảng 10 giây.
- **Không dùng model nháp (DFlash-2):** nó làm sập đúng loại card này trên Windows ([llama.cpp #35476](https://github.com/ggml-org/llama.cpp/issues/35476)).
- **Phải dùng b13691 trở lên:** các bản cũ hơn đọc sai lời gọi tool của Muse.

**Khi card hết VRAM** (mở game, phần mềm 3D, nhiều cửa sổ Chrome nặng), Windows đẩy một phần sang RAM và tốc độ có thể rơi xuống dưới 10 tok/s. Đóng ứng dụng đó, hoặc hạ `CtxSize` xuống 98304.

**Quay lại Qwen4:** đặt `$LlamaProfileName = 'rtx4060ti-16gb'` trong `config\machine.local.ps1`, chạy `install\05-setup-agents.ps1`, rồi khởi động lại team. Cài đặt cũ của 6 agent được sao lưu ở `runtime\hermes\backups\2026-12-25-truoc-khi-chuyen-sang-muse`.

## RTX 4060 Ti với Qwen4 (17/12)
**Máy chính đang dùng RTX 4060 Ti 16GB** (chủ máy lắp lại ngày 2026-12-17; RTX 3090 chỉ chạy từ 13 đến 16/12). Script tự chọn profile `rtx4060ti-16gb` theo VRAM, không cần ghi đè. Đo lại ngày 17/12 với đúng tham số đang chạy (IQ3_XXS, 192K, KV q8_0, vision, `-b 2048 -ub 2048`):
- nạp model 25 giây; VRAM 15,5–15,7 / 16,4 GB;
- sinh chữ 19,5 tok/s (prompt ngắn), đọc prompt 17K token ở 1.019 tok/s, sinh chữ sau đó 22,5 tok/s;
- RAM riêng của llama-server ngay sau khi nạp là **15,8 GB**, cao hơn nhiều so với 6–7 GB đo ngày 9/12. Vì vậy `--cache-ram` hạ từ 16384 xuống **8192**: tổng tối đa khoảng 24 GB, ngang mức của 3090 sau lần sửa ở mục 27 `docs\operations.md`.

## Thử cho model dùng cả GTX 1050 Ti (2026-12-19): không dùng
Từ 19/12, máy có thêm GTX 1050 Ti 4 GB để xuất màn hình (`docs\van-hanh-24-7.md`, mục 5). CPU vẫn bận khoảng 50% (20 luồng tính phần expert còn nằm trên CPU), nên đã thử cho model dùng thêm VRAM của 1050 Ti:
- Bản llama.cpp đang dùng (b13091, CUDA 13.5) không có mã cho đời Pascal: `no kernel image is available for execution on the device`. Đã tải bản **CUDA 12.4** cùng phiên bản (`install\01-install-llamacpp.ps1 -Cuda 12.4` → `runtime\llama.cpp\b13091-cuda124`, SHA-256 khớp GitHub). Bản này chạy được trên 1050 Ti.
- **`--fit` tự chia** (`UseAllGpus = $true`, chừa 700 MiB trên 1050 Ti): nó đặt 2 layer cuối (cả attention và KV) lên 1050 Ti. Đọc prompt chỉ còn **46 tok/s** (trước 979), vì GTX 10xx tính attention với context dài rất chậm.
- **Xếp tay, chỉ expert** (`--fit off -ts 1,0 -ot ...`): expert của layer 33–39 sang 1050 Ti thì 4060 Ti hết VRAM khi nạp mmproj. Expert của layer 31–39 sang 1050 Ti (28–30 về CPU) thì nạp được (1050 Ti 3,8/4,1 GB), nhưng sập ở yêu cầu đầu tiên, nhiều khả năng do hết VRAM khi tính.
- Kết luận: 4 GB, trong đó khoảng 1 GB đã dành cho màn hình, không đủ chứa nhiều expert cùng bộ nhớ tạm khi tính, còn attention trên Pascal thì quá chậm. Đã quay về **bản CUDA 13.5, chỉ chạy trên 4060 Ti** (`UseAllGpus = $false`): 27,0 tok/s một yêu cầu, 19,7 + 20,3 tok/s hai yêu cầu, đọc prompt 831 tok/s với 32,5K token.
- Mỗi lần thử phải khởi động lại llama, làm hỏng lượt Quinray lúc 17:25 ("Connection error"). Lần sau nên thử lúc không có việc chạy.
- Nếu thay bằng card đời Turing trở lên có 8 GB (RTX 3050 8 GB, RTX A2000...) thì đáng thử lại: card đó chạy được bản CUDA 13.5, tính attention nhanh, và đủ chỗ cho expert.

## 2 slot, giới hạn suy nghĩ, lịch cron (đổi ngày 2026-12-19)
Từ khi có thêm người dùng trên Mattermost (2 đồng nghiệp), yêu cầu phải chờ lâu. Ví dụ: caption CAV Studio gửi lúc 16:34 ngày 18/12 chờ 44 phút, vì trùng lúc `quet-xu-huong` đang chạy. Nguyên nhân là xếp hàng, không phải tốc độ sinh token.

**Số đo của một ngày đầy đủ** (log 17/12 16:20 → 18/12 15:17, script phân tích `print_timing`):
- llama bận khoảng 10 giờ: **85% thời gian là sinh chữ**, 15% là đọc prompt;
- phần lớn chữ sinh ra là suy nghĩ (reasoning). Theo `state.db`, việc cron của researcher có 1,45 triệu ký tự suy nghĩ so với 25 nghìn ký tự trả lời; coder 557 nghìn so với 9 nghìn; lead (đã để `low`) 196 nghìn so với 9 nghìn;
- số token sinh ra mỗi lượt: trung vị 763, p90 7.416, p99 17.580. Có lượt lead (mức `low`) suy nghĩ 18.751 token, mất 12 phút. Vậy `low` không phải giới hạn cứng;
- tốc độ sinh chữ không đổi theo độ dài context (25,5–25,8 tok/s từ 0 đến 80K), nên giới hạn nằm ở expert chạy trên CPU và PCIe, không phải context.

**Đã đổi:**

| Thay đổi | Ở đâu | Kết quả đo |
|---|---|---|
| `Parallel = 2`, `KvUnified = $true` (`--kv-unified`) | profile 4060 Ti | `n_slots = 2, n_ctx_slot = 196608`: mỗi slot dùng được trọn 192K, miễn tổng hai slot ≤ 192K. VRAM 15,1 GB, như cũ. Khi cả hai slot cùng sinh chữ: **18,0 tok/s mỗi slot** (trung vị 12 lượt), tổng khoảng 36 tok/s, so với 25,6 khi chỉ có một |
| `ReasoningBudget = 8192` (`--reasoning-budget`) | profile 4060 Ti | Giới hạn cứng phần suy nghĩ của mỗi câu trả lời; hết ngân sách thì model trả lời luôn. Ước tính từ log: chạm 9,5% số lượt, bớt khoảng 15% thời gian sinh chữ (4096 thì bớt 37% nhưng chạm 18% số lượt). Thử với `thinking_budget_tokens: 48`: phần suy nghĩ dừng ở 138 ký tự, câu trả lời vẫn đủ |
| `quet-xu-huong` chỉ chạy 00:15 và 04:15 (trước: mỗi 4 giờ, cả ban ngày) | `install\09-team-schedule.ps1` | Ban ngày để dành cho yêu cầu trên Mattermost |
| Mức suy nghĩ `low` cho `quet-xu-huong`, `giu-nhip-ngay`, `so-lieu-ngay` (trường `e` của từng việc) | `install\09-team-schedule.ps1` | Câu hỏi thử: `low` sinh 508 token (865 ký tự suy nghĩ) |

- Llama chỉ nhận `low`, `high`, `xhigh` (và tắt); `medium` bị từ chối với lỗi 400 (`reasoning_effort "medium" is not supported by the chat template`). Đừng đặt `medium` cho profile hay việc cron nào.
- Mặt trái của 2 slot: khi một slot đang đọc một prompt dài (ví dụ 40K token sau khi khởi động lại), slot kia chỉ nhích được một token mỗi bước (khoảng 3–4 giây). Dù vậy vẫn hơn phải chờ trọn lượt của việc khác.
- Quay lại như cũ: `Parallel = 1`, `KvUnified = $false`, `ReasoningBudget = -1`, rồi `scripts\restart-llama.bat`.

## RTX 4060 Ti: IQ3_XXS → Q3_K_XXS (đổi ngày 2026-12-18)
Chủ máy chọn **Q3_K_XXS** (bản K của GSQ-RCO): phần nằm trên GPU 12,96 GB, so với 14,03 GB của IQ3_XXS. `--fit` dùng chỗ VRAM dư này để đưa thêm expert lên GPU, nên VRAM vẫn gần đầy (giữ lại 1 GB theo `FitTargetMiB`) nhưng ít expert phải chạy trên CPU hơn. Số đo lấy từ log của việc thật (`print_timing` của llama-server): prompt từ 2.000 token mới trở lên, câu trả lời từ 200 token trở lên.

| | IQ3_XXS (17/12 16:20 → 18/12 17:56) | Q3_K_XXS (18/12 17:56 → 18:21) |
|---|---|---|
| File model | 15,54 GB | 14,46 GB |
| VRAM cả card | 15,4–15,9 / 16,4 GB | 15,2–15,3 / 16,4 GB |
| Sinh chữ (trung vị) | 23,2 tok/s (261 lượt) | **25,1 tok/s** (8 lượt), +8% |
| Đọc prompt (trung vị) | 515 tok/s (192 lượt) | **618 tok/s** (6 lượt), +20% |
| Bài thử của team (`scripts\eval_llama.py`) | 9/9 | 9/9 (vision: chạy riêng với `--image`) |
| Điểm benchmark của ISTA-DASLab (so với model gốc) | 100,2% (5 bài) | 96,9% (4 bài) |
| Nạp model | 25 giây | 65 giây (lần đầu, file chưa có trong cache của Windows) |

- Mẫu của Q3_K_XXS còn ít và đo trong lúc job Quinray đang chạy, nên cần xem lại sau vài ngày: `python -I <script>` đọc `logs\llama-server-*.log` (cách tính như bảng trên).
- Quay lại IQ3_XXS: đặt `Quant = 'IQ3_XXS'` trong `config\llama\profile-rtx4060ti-16gb.ps1`, rồi `scripts\restart-llama.bat`. Cả hai file đều đã có trong `models\`.
- Muốn VRAM trống hẳn thêm (cho Parsec, game, phần mềm đồ hoạ) thì tăng `FitTargetMiB` (ví dụ 2048). Đổi lại, nhiều expert hơn phải chạy trên CPU và model chậm hơn.

Đo ngày 2026-12-09, llama.cpp b13091 (CUDA 13.5), Qwen4-35B-A3B GSQ-RCO **IQ3_XXS**, n-gram BF16, mmproj trên GPU, `--parallel 1`. Context hiện tại: **196.608 token (192K)**. Các số đo ban đầu dùng 400K.

Máy: RTX 4060 Ti 16GB (**PCIe Gen3 x8** từ 2026-12-09, trước đó Gen2), 2× Xeon E5-2680 v2 (không AVX2), 80GB DDR3-1066.

Đo lại máy khác hoặc sau khi đổi cấu hình: chạy `scripts\start-llama.bat`, rồi `scripts\bench-llama.bat`. Kiểm tra chất lượng nhanh trên 9 bài giống việc của team: `python -I scripts\eval_llama.py --url http://127.0.0.1:8090 --out eval.json`.

## RTX 3090 24GB: IQ3_XXS so với IQ3_S (đo 2026-12-14)

Máy chính đã đổi sang RTX 3090 24GB (PCIe Gen3 x8). Đo với đúng tham số đang chạy thật: context 192K, KV q8_0, có vision, `-b 2048 -ub 512`, `--fit-target 1024`. Team được tạm dừng trong lúc đo, mỗi bản đo một lần. Cả model nằm trọn trên GPU, không expert nào phải chạy trên CPU.

| | IQ3_XXS | IQ3_S |
|---|---|---|
| File model (GB, 10⁹ byte) | 15,54 | 16,61 |
| VRAM của llama-server | 17,8–17,9 GB | 18,8–18,9 GB |
| VRAM cả card (gồm Windows và màn hình) | 19,2–19,4 GB | 20,2–20,3 GB |
| Sinh chữ (prompt ngắn) | 88,4 tok/s | 95,3 tok/s |
| Đọc prompt 24K token | 1.954 tok/s | 2.144 tok/s |
| Sinh chữ sau 24K context | 68,8 tok/s | 72,7 tok/s |
| Perplexity tiếng Anh (16K token) | 5,888 ± 0,168 | 5,855 ± 0,168 |
| Perplexity tiếng Việt (16K token) | 7,170 ± 0,211 | 7,051 ± 0,206 |
| Bài thử của team (`scripts\eval_llama.py`) | 9/9 | 9/9 |
| Thời gian nạp model | 41 giây | 36 giây |

- **So với 4060 Ti:** sinh chữ nhanh khoảng 3,5 lần (25 → 88 tok/s), đọc prompt nhanh khoảng 2,4 lần (824 → 1.954 tok/s), vì không còn expert nào nằm trên CPU.
- **IQ3_S nhỉnh hơn ở mọi số đo:** perplexity thấp hơn 0,6% với tiếng Anh và 1,7% với tiếng Việt, tốc độ nhanh hơn 6–10%. Đổi lại, nó tốn thêm 1 GB VRAM. Mỗi bản chỉ đo một lần, nên chênh lệch tốc độ vài phần trăm có thể là nhiễu. Bảng đo của ISTA-DASLab cũng xếp hai bản ngang nhau. Một lý do có thể khiến IQ3_S nhanh hơn: bản IQ3_XXS có nhiều tensor IQ2 và IQ1 hơn, và kernel CUDA của các kiểu này chậm hơn IQ3_S.
- **Perplexity:** đo trên 8 đoạn × 2048 token. Văn bản tiếng Anh lấy từ tài liệu của Hermes, tiếng Việt lấy từ `docs\*.md`. Số càng thấp thì model lượng tử hoá càng gần model gốc.
- **VRAM còn trống:** với IQ3_S còn khoảng 4,3 GB, vẫn hơn nhiều so với khoảng 1–1,5 GB nên chừa lại. Phần chừa này cần cho Windows, màn hình, Chrome và Parsec, vì khi VRAM đầy, driver trên Windows lặng lẽ đẩy dữ liệu sang RAM hệ thống và model chậm hẳn.
- **Đổi bản đang dùng:** sửa `Quant` trong `config\llama\profile-rtx3090-24gb.ps1`, rồi chạy `scripts\restart-llama.bat`. Tải bản khác: `install\02-download-model.ps1 -Quant <IQ2_S|Q2_K_XL|IQ3_XXS|IQ3_S>`. Script tải ở chế độ thường của hf-xet (khoảng 60 MB/s, 16,6 GB trong 4,6 phút). Chế độ tốc độ cao từng lỗi `memory allocation failed` khi llama-server và máy ảo WSL của Docker chiếm gần hết bộ nhớ được cấp phát (79/88 GB).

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
- VRAM khi chạy khoảng 15,5-15,9 / 16,4 GB. RAM tiến trình khoảng 6-7 GB, chưa tính cache file của Windows (đo 9/12; ngày 17/12 đo được 15,8 GB, xem đầu trang).
- Vision: ảnh 640×360 mất ~255 token, trả lời trong ~8 giây.

## Vì sao chọn D
- Agent liên tục đọc prompt dài (prompt hệ thống, kết quả tool, file, trang web), nên tốc độ đọc prompt quan trọng hơn vài token/giây khi sinh chữ.
- Khi prompt lớn, phần expert nằm trên CPU được copy sang GPU qua PCIe theo từng batch. Batch 2048 copy ít lần hơn batch 512, nên đọc prompt nhanh gần gấp đôi (Gen3: 540 so với 279 tok/s).
- KV **q8_0** có đường decode sparse-FA riêng trên CUDA, nên tốc độ sinh chữ ổn định khi context dài. q4_0 nhanh hơn khi context ngắn nhưng chậm hẳn khi dài, và kém chính xác hơn.
- MTP speculative decoding chậm hơn 3 lần trên máy này (expert nằm trên CPU), nên tắt.

## Ước lượng thời gian
- Lượt đầu của một agent (prompt hệ thống + tool ~15-25K token): khoảng 20-40 giây ở 192K (30-60 giây ở 400K).
- Các lượt sau dùng lại cache, chỉ đọc phần mới, nên nhanh hơn nhiều. `--cache-ram 8192` (16384 trước 17/12) giữ cache của từng agent khi chuyển qua lại.
- Đọc đầy 192K token: khoảng 4-6 phút (chậm dần khi context lớn lên). Đó là **giới hạn tối đa**, không phải mức nên dùng thường xuyên; Hermes tự nén lịch sử khi gần đầy.

## PCIe Gen3 (đã bật)
Bo ASRock Rack EP2C602 + Xeon E5 v2: BIOS P1.80 → **Advanced → North Bridge Configuration** → `PCIE3 Link Speed` và `PCIE4 & PCIE5 Link Speed` = **Gen3** (card ở khe nối CPU1, Root Port 3A).
Kiểm tra: `nvidia-smi --query-gpu=pcie.link.gen.max,pcie.link.gen.gpucurrent --format=csv`. Giá trị max phải là 3. Lúc rảnh, gen hiện tại tự hạ về 1 để tiết kiệm điện, khi chạy model sẽ lên 3.

## Đổi cấu hình
Sửa `config\llama\profile-rtx4060ti-16gb.ps1`, hoặc ghi đè riêng cho một máy trong `config\machine.local.ps1` (xem file `.example`), rồi chạy `scripts\restart-llama.bat`.
