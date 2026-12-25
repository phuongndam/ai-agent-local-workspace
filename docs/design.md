# Thiết kế: Team AI agent chạy local (Qwen4 + llama.cpp + Hermes + OpenCode)

Ngày: 2026-12-09 · Máy đầu tiên: Windows 11, RTX 4060 Ti 16GB, 80GB RAM DDR3, 2× Xeon E5-2680 v2

## 1. Mục đích

Dựng một team AI agent chạy hoàn toàn trên máy này. Các agent làm việc với nhau và trò chuyện với chủ máy qua Mattermost (server Mattermost chủ máy đang dùng, có cả bản web, desktop và điện thoại). Cả dự án là một git repo, để sau này dựng lại trên 2 máy khác (một máy RTX 4060 Ti, một máy RTX 3090) và chuyển bớt việc sang AI cloud qua API token khi cần.

## 2. Mục tiêu / Không làm / Thất bại nếu

**Mục tiêu**
- llama.cpp chạy `Qwen4-35B-A3B` (GSQ-RCO IQ3_XXS) với context **192K** (ban đầu 400K, chủ máy giảm xuống <200K) và **vision** (gửi ảnh + chữ), qua API OpenAI tại `http://127.0.0.1:8090/v1`.
- Các file BAT `start / stop / kill / status / restart` để bật/tắt model và trả lại VRAM/RAM.
- Hermes Agent (bản Windows native) với **4 agent**: Trưởng nhóm, Lập trình viên, Nghiên cứu web, Điều khiển máy.
- OpenCode dùng cùng model local.
- MCP: Windows-MCP (chuột/bàn phím thật), Playwright MCP (trình duyệt riêng của agent), chrome-devtools-mcp (điều khiển Chrome có đăng nhập sẵn).
- Script cài đặt chạy lại được (`install\*.ps1`) và tài liệu cho máy khác.

**Không làm (lúc này)**
- Telegram (cấu trúc sẵn sàng, chưa bật).
- Dựng 2 máy còn lại (chỉ ghi chú trong `docs/multi-machine.md`).
- Tự host Mattermost (dùng server có sẵn của chủ máy).

**Thất bại nếu**
- Agent chạy song song làm tràn VRAM hoặc làm máy treo. Trên máy này agent phải **chạy tuần tự**.
- Token, API key hoặc mật khẩu bị commit vào git.
- Agent trả lời nhau vô hạn trong Mattermost (vòng lặp bot).

## 3. Ràng buộc đã đo / đã kiểm

| Mục | Giá trị | Hệ quả |
|---|---|---|
| GPU | RTX 4060 Ti 16GB (≈1.1GB đã bị Windows dùng), CUDA 13.5 | Dùng bản build `win-cuda-13.5-x64` |
| CPU | Xeon E5-2680 v2 (Ivy Bridge, **không AVX2**) | Phần expert chạy CPU sẽ chậm; giữ càng nhiều trên GPU càng tốt |
| RAM | 80GB DDR3-1066 | Đủ chứa expert bị đẩy ra CPU + prompt cache |
| Ổ | F: NVMe 465GB trống | Model 15.5GB + n-gram BF16 41GB + mmproj 0.9GB |
| Model | 40 layer, 10 layer sparse attention (2 KV head × 256), KV nén ×4, context gốc 1M | KV cache cho 400K khoảng 2–8GB tuỳ kiểu cache → không vừa hết 16GB cùng 14GB trọng số |
| llama.cpp | b13091 (nightly, 2026-12-09) | Có hỗ trợ Qwen4 (#33626) và các bản sửa MTP/CUDA sau v1.1.1 |

## 4. Cách làm đã cân nhắc

**Model / bản lượng tử**
- **IQ3_XXS + đẩy một phần expert ra CPU** (đã chọn): chất lượng 100,2% so với model gốc; mất một ít tốc độ do vài layer expert chạy trên CPU.
- IQ2_S nằm gọn trong GPU: nhanh hơn nhưng chỉ còn 95,3% chất lượng.
- IQ3_S: không vừa, chất lượng không hơn IQ3_XXS.
- Bảng n-gram **BF16** (chủ máy chọn): bản tác giả khuyên dùng.

**Phục vụ nhiều agent trên một GPU**
- **Một llama-server, 1 slot (`--parallel 1`), prompt cache lớn trong RAM** (đã chọn): agent nào gửi trước được xử lý trước, agent sau xếp hàng. Mỗi lượt được trọn context 192K. Prompt cache (`--cache-ram`) giữ lại phần đã xử lý của từng agent, để chuyển qua lại giữa các agent không phải đọc lại từ đầu.
  - **Từ 2026-12-19: 2 slot (`--parallel 2 --kv-unified`)**. Tin trên Mattermost không còn phải chờ trọn lượt của việc cron. Hai slot dùng chung một vùng KV 192K, nên mỗi lượt vẫn có thể dùng trọn 192K. Số đo: `docs\llama-tuning.md`.
- Nhiều slot song song: chia nhỏ context và tốc độ; chủ máy đã nói không chạy song song.
- Mỗi agent một server: không đủ VRAM.

**Kênh chat**: Mattermost có sẵn của chủ máy (chủ máy chọn). Hermes nhận ra tin nhắn của bot; bật `MATTERMOST_ALLOW_BOTS=mentions` để agent chỉ phản hồi bot khác khi được @mention, cộng với bộ chống vòng lặp mặc định (`gateway.bot_loop_guard`, tối đa 4 bước).

**Điều khiển trình duyệt / máy**
- **Windows-MCP** (CursorTouch, MIT): chuột và bàn phím thật, đọc cây UI của mọi app, chụp màn hình. Dùng được cho cả trình duyệt lẫn app desktop. Tắt telemetry (`ANONYMIZED_TELEMETRY=false`).
- **Playwright MCP** (Microsoft): trình duyệt riêng cho agent; `--caps=vision` bật click theo toạ độ.
- **chrome-devtools-mcp** (Google, mã nguồn mở): gắn vào một Chrome chạy với `--remote-debugging-port=9222` và profile riêng `runtime\chrome-agent-profile`. Chủ máy đăng nhập sẵn các trang cần thiết trong profile đó. Tắt thống kê (`--no-usage-statistics`).
- Hermes còn có sẵn `browser` và `computer_use` (cua-driver); bật cho agent Điều khiển máy.
- Bỏ qua: UI-TARS-desktop (repo đã khoá 11/2026). Browser MCP (cần extension từ Chrome Web Store, chủ máy tự cài nếu muốn) chỉ được ghi chú.

## 5. Thiết kế

### 5.1 Cấu trúc repo
```
install\   01-install-llamacpp.ps1, 02-download-model.ps1, 03-install-tools.ps1 (OpenCode, uv, MCP),
           04-install-hermes.ps1, 05-setup-agents.ps1
scripts\   start-llama.bat, stop-llama.bat, kill-llama.bat, status-llama.bat, restart-llama.bat,
           kill-all-ai.bat, start-chrome-agent.bat, start-team.bat, stop-team.bat, llama.ps1 (logic chung)
config\llama\     profile-rtx4060ti-16gb.ps1, profile-rtx3090-24gb.ps1 (tham số llama-server từng máy)
config\hermes\    SOUL của từng agent, mẫu config.yaml, mattermost.env.example
config\opencode\  opencode.json mẫu
docs\      design.md, setup-guide.md, mattermost-setup.md, multi-machine.md
runtime\ models\ logs\   (không đưa lên git)
```
`config\machine.local.ps1` (không đưa lên git) chọn profile của máy; nếu không có file này thì script tự chọn theo VRAM.

### 5.2 llama-server (máy 4060 Ti)
`-c 196608 --parallel 1 -fa on -ctk q8_0 -ctv q8_0 --jinja --mmproj ... --alias qwen4-35b-a3b --host 127.0.0.1 --port 8090 --cache-ram <~16GB> --threads 20 --metrics`. Phần offload được tự động điều chỉnh để vừa VRAM (`--fit`/`--n-cpu-moe`); giá trị cuối cùng sẽ được đo và ghi vào profile. MTP speculative decoding sẽ thử, chỉ bật nếu nhanh hơn trên máy này.

### 5.3 File BAT
- `start-llama.bat`: mở một cửa sổ riêng tên `LLAMA-SERVER`, chạy server, ghi log vào `logs\`, chờ `/health` báo sẵn sàng.
- `stop-llama.bat`: dừng nhẹ nhàng (đóng cửa sổ); quá 20 giây chưa dừng thì buộc dừng.
- `kill-llama.bat`: buộc dừng ngay mọi `llama-*.exe`, rồi in VRAM/RAM trước và sau.
- `kill-all-ai.bat`: dừng llama + Hermes gateway + OpenCode + các tiến trình MCP do dự án này mở (lọc theo dòng lệnh, không đụng node/python khác).
- `status-llama.bat`: tiến trình, cổng, `/health`, VRAM, RAM.

### 5.4 Hermes Agent: 4 agent
| Agent (profile) | Vai trò | Công cụ chính |
|---|---|---|
| `default` → **Trưởng nhóm** | Nhận việc từ chủ máy, chia việc (kanban/delegate), tổng hợp | delegation, kanban, file, web |
| `coder` → **Lập trình viên** | Viết/sửa code, chạy test; gọi OpenCode khi cần | terminal (Git Bash), file, OpenCode |
| `researcher` → **Nghiên cứu web** | Tìm kiếm, đọc, thao tác web | browser, Playwright MCP, chrome-devtools-mcp |
| `operator` → **Điều khiển máy** | Thao tác app Windows bằng chuột/bàn phím thật | Windows-MCP, computer_use |

- Cả 4 agent dùng provider `llamacpp` → `http://127.0.0.1:8090/v1`, model `qwen4-35b-a3b`, `context_length: 196608`. Vision qua cùng endpoint. Đổi một agent sang AI cloud chỉ cần sửa `model`/`provider` trong config của agent đó và điền API key vào `.env` của agent đó.
- Tuần tự: llama-server chỉ có 1 slot (2 slot từ 2026-12-19); `delegation.max_concurrent_children: 1`.
- Một gateway Hermes chung (multiplex) chạy cả 4 agent. Mỗi agent dùng **một bot token Mattermost riêng**. Chủ máy tạo 4 bot trong Mattermost và điền token sau; cho tới lúc đó gateway để tắt.
- Chỉ chủ máy được ra lệnh (`MATTERMOST_ALLOWED_USERS`); một kênh chung "ai-team" cho cả team.

### 5.5 OpenCode
Cài bản Windows chính thức; `%USERPROFILE%\.config\opencode\opencode.json` trỏ tới llama.cpp local và 3 MCP ở trên. Định dạng config sẽ được kiểm lại theo đúng bản vừa cài (OpenCode v2 đổi schema).

## 5.6 Thay đổi so với thiết kế ban đầu (lúc dựng)
- Hermes đặt ở `runtime\hermes` (`HERMES_HOME`), công cụ uv ở `runtime\uv`, thay vì trong AppData. Lý do: ứng dụng Claude desktop chạy trong container MSIX, nên thư mục mới tạo trong AppData bị ẩn khỏi các chương trình khác (chi tiết trong `docs/agents.md`).
- llama-server chạy `-b 2048 -ub 2048` để đọc prompt nhanh gấp đôi. MTP speculative decoding để tắt vì chậm hơn trên máy này (số đo trong `docs/llama-tuning.md`).
- Trưởng nhóm giao việc bằng **kanban** của Hermes (`kanban.max_in_progress = 1`), thay vì `delegate_task`.
- Phát hiện card chạy PCIe Gen2 x8; chủ máy đã bật Gen3 trong BIOS (đọc prompt +11-19%, số đo trong `docs/llama-tuning.md`).
- Chủ máy giảm context xuống **192K** (196.608 token, <200K): KV cache nhỏ đi một nửa, nhiều expert lên GPU hơn, sinh chữ +60% và đọc prompt +53% so với 400K.
- 2026-12-09: Nối Mattermost thật (`chat.v5si.com`, kênh `~ai-team`, 4 bot). Thêm thư mục ghi chú `projects\<dự án>\` (được commit) cho 2 dự án của chủ máy, cùng `install\07-link-projects.ps1` gắn MCP `social-cms` (Social CMS, HTTP + token agent, profile lite) vào Trưởng nhóm và coder. V5 Landing Kit chưa có MCP; agent dùng CLI Node.

## 6. Phần để người dựng tự quyết
- Con số offload, kiểu KV cache và dung lượng `--cache-ram` cuối cùng, sau khi đo VRAM và tốc độ thật.
- Nội dung chi tiết SOUL.md (tính cách) của từng agent, viết bằng tiếng Việt.
- Có bật MTP speculative decoding hay không (chỉ bật nếu đo thấy nhanh hơn).

## 7. Việc chủ máy cần làm sau
- ~~Tạo 4 bot account trong Mattermost~~ (đã làm 2026-12-09, xem `docs/mattermost-setup.md`).
- Tạo token agent Social CMS cho máy này (Settings → Agent access, profile Lite), điền vào `config\hermes\projects.local.env`, chạy `install\07-link-projects.ps1` (xem `projects\social-cms-scheduler\README.md`).
- Mở `scripts\start-chrome-agent.bat` một lần, đăng nhập các trang muốn agent dùng.
- Khi lần đầu Windows-MCP xin quyền điều khiển máy: xác nhận trong hộp thoại.
