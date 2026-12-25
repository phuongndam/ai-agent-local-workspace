# 6 agent, 4 phòng ban, và công cụ của từng agent

Mọi agent là một **profile Hermes** trong `runtime\hermes` (`HERMES_HOME`). Tất cả dùng chung model local `muse-glimmer-1.5-30b` tại `http://127.0.0.1:8090/v1` (từ 25/12/2026, trước đó là `qwen4-35b-a3b`; 128K token dùng chung cho 2 yêu cầu, đọc được ảnh), nên **làm tuần tự**. Từ 19/12, llama phục vụ 2 yêu cầu cùng lúc (2 slot), để tin nhắn trên Mattermost không phải chờ việc cron.

| Phòng | Agent | Profile | SOUL | Suy nghĩ | Công cụ thêm |
|---|---|---|---|---|---|
| Điều hành | Trưởng nhóm `@ai-lead` | `default` | `config\hermes\souls\lead.md` | low | **kanban**, delegation, MCP `social-cms` |
| Marketing | Content Marketing `@ai-content` | `content` | `souls\content.md` | high | MCP `social-cms` (đăng / lên lịch, chờ chủ máy duyệt) |
| Marketing | Nghiên cứu thị trường `@ai-researcher` | `researcher` | `souls\researcher.md` | high | Playwright MCP, chrome-devtools MCP (Chrome của agent, cổng 9222), MCP `social-cms` |
| Sales | Sales `@ai-sales` | `sales` | `souls\sales.md` | high | MCP `social-cms` (đọc số liệu), web |
| IT | Lập trình viên `@ai-coder` | `coder` | `souls\coder.md` | high | terminal, file, MCP `v5-landing-kit` + `social-cms`, `opencode run` |
| IT | Vận hành máy `@ai-operator` | `operator` | `souls\operator.md` | low | **computer_use** (CUA Driver, chạy nền, không cần duyệt), `scripts\open_app.py`; Windows-MCP dự phòng |

## Team làm việc với nhau thế nào
- **Tuần tự, có bàn giao:** chủ máy tag `@ai-lead`. Lead gửi `[PLANNING]`, giao bước 1 cho một agent. Agent làm xong thì **bàn giao** cho `@ai-lead`, lead mới giao bước kế. Không giao hai bước cùng lúc.
- **Kanban** (bảng việc chung): lead có thể tạo chuỗi task nối nhau (bước sau chờ bước trước). Dispatcher trong gateway cứ 15 giây gọi đúng agent; `kanban.max_in_progress = 1`. Xem: `scripts\status-team.bat`.
- **Báo cáo:** chỉ ai-lead tag chủ máy, với `[PLANNING]`, `[XONG]`, `[VẤN ĐỀ]`. Các agent khác không tag và không ghi tên chủ máy.
- **Nhận việc:** chỉ khi được @tag (hoặc DM). Tin không tag thì không agent nào làm. Xem `docs\mattermost-setup.md`.
- **Phòng IT phục vụ các phòng khác:** lỗi phần mềm → ai-coder sửa trong worktree riêng, chờ Claude review; cần thao tác máy hoặc upload qua web → ai-operator.
- **Chat trực tiếp trong terminal:** `scripts\hermes-chat.bat <lead|content|researcher|sales|coder|operator>`.
- Theo dõi và các bất cập đã sửa: `docs\operations.md`, `scripts\team-health.bat`.
## Dự án của chủ máy
Ghi chú vận hành ở `projects\<dự án>\README.md`; Hermes ghi phần tự tìm hiểu vào `hermes-notes.md` cùng chỗ. SOUL của Trưởng nhóm và coder đã có bảng dự án và quy tắc an toàn.
- **Social CMS Scheduler:** MCP `social-cms` (HTTP, `?profile=lite` → tool `cms` + `cms_help`) gắn vào các profile trong `CMS_PROFILES` (mặc định lead, coder, researcher, content, sales) bằng `install\07-link-projects.ps1`, khi đã có token agent.
- **V5 Landing Kit:** MCP `v5-landing-kit` (stdio, `mcp\server.mjs` trong repo V5) gắn vào **coder** bằng `install\07-link-projects.ps1`: `v5_status`, `v5_run` (lệnh trong danh sách cho phép, lệnh ghi cần chủ máy đồng ý), `v5_admin_read`.

## Đã kiểm tra (2026-12-09)
| Bài test | Kết quả | Thời gian |
|---|---|---|
| Trưởng nhóm trả lời bằng tiếng Việt | OK | 104 giây (lượt đầu, đọc ~14K token prompt hệ thống) |
| Coder tạo `hello.py`, chạy, báo output | OK: `Xin chao tu AI Coder` | 78 giây |
| Researcher mở GitHub Releases qua Playwright | OK: đọc đúng bản mới nhất | 116 giây |
| Operator đọc 5 cửa sổ đang mở (Windows-MCP, chỉ đọc) | OK | 77 giây |
| Trưởng nhóm giao task kanban cho coder, coder tự làm và tự kiểm tra | OK: task `done`, file đúng | 103 + 131 giây |
| OpenCode + 3 MCP (windows-mcp, playwright, chrome-devtools) | OK | 45 giây |

## Ghi chú kỹ thuật
- **Vì sao Hermes nằm trong `runtime\hermes` mà không phải `%LOCALAPPDATA%\hermes`:** ứng dụng Claude desktop chạy trong container MSIX. Thư mục **mới** mà nó tạo trong AppData bị chuyển hướng vào kho riêng của nó, nên các chương trình khác không thấy. Đặt ở F: thì ai chạy cũng thấy cùng một chỗ. Biến môi trường người dùng `HERMES_HOME`, `UV_TOOL_DIR`, `UV_PYTHON_INSTALL_DIR` trỏ vào `F:\AI-local-workspace\runtime\...`.
- Windows-MCP 0.9.x chỉ nói giao thức MCP `2026-07-28`, nên config phải có `protocol: "2026-07-28"` (Hermes và OpenCode đều đã đặt).
- **Computer use** (cua-driver) của Hermes đã cài: `runtime\hermes\tools\cua-driver-0.82.1-win32-x64` (từ 25/12/2026, trước đó 0.52.0). Quyền thao tác nền của ai-operator: `docs\operations.md` mục 36. Lệnh `hermes -p operator computer-use doctor` (2026-12-10) báo đủ: UIAutomation đọc được cây giao diện, Windows Graphics Capture chụp được màn hình. Trên Mattermost, ai-operator có cả `computer_use` lẫn Windows-MCP 0.9.1 (`hermes -p operator tools list --platform mattermost`). Bản mới hơn: `hermes computer-use install --upgrade` trong terminal của bạn (cần bấm UAC).
- **Đăng nhập cho agent** (từ 2026-12-10):
  - Tài khoản thật (Facebook, Google, email, admin chính): chủ máy chạy `scripts\start-chrome-agent.bat` và đăng nhập một lần trong cửa sổ Chrome đó. Agent dùng lại phiên, không cần biết mật khẩu.
  - Tài khoản test: chủ máy điền `config\hermes\test-logins.local.env` (mẫu ở `test-logins.env.example`, file không lên git). ai-operator chạy `scripts\agent-login.ps1 -Site <tên>`: script tự điền vào Chrome của agent qua cổng 9222, mật khẩu không hiện cho model và không vào log. Kiểm tra danh sách: `scripts\agent-login.ps1 -List`.
  - ai-operator tự test mọi thao tác trên `localhost` / `127.0.0.1`. Trên trang thật thì hỏi trước khi xoá, gửi, đăng, lên lịch, mua hay đổi cài đặt.
- Windows-MCP có hộp thoại xin quyền điều khiển máy (tự đồng ý sau 10 giây nếu không trả lời). Muốn tắt điều khiển: đặt `WINDOWS_MCP_CONTROL=false`.
- Tool có sẵn của từng agent: `runtime\hermes\bin\hermes.exe -p <profile> tools list`. MCP: `... -p <profile> mcp list`.

## Chạy 24/7 và tự vận hành (từ 2026-12-11)
- **Tác vụ watchdog:** chủ máy tắt nó lúc 09:42 ngày 15/12 (sau nhiều lần máy sập), rồi bật lại lúc 21:45 cùng ngày, sau khi đã thay bộ nguồn. Tắt: `Disable-ScheduledTask -TaskName 'AI-local-team watchdog'`; bật: `Enable-ScheduledTask ...`. Khi tác vụ tắt, chạy team bằng `scripts\start-team.bat`. Tin @agent gửi lúc gateway đang tắt sẽ bị lỡ; muốn agent làm thì phải gửi lại.
- **Giữ team luôn chạy:** `scripts\watchdog.ps1` bật lại llama-server và gateway khi chúng tắt; kẹt (`/health` lỗi 20 phút) thì khởi động lại llama. Tác vụ Windows "AI-local-team watchdog" chạy nó lúc đăng nhập và mỗi 5 phút: cài bằng `install\08-autostart.ps1` (chủ máy tự chạy một lần). `stop-team.bat`, `stop-llama.bat`, `kill-all-ai.bat` và `team.ps1 -Action off` (lệnh ai-lead dùng khi chủ máy bảo tắt team) tạo `runtime\team.paused` để watchdog tạm nghỉ; `start-team.bat` xoá file đó. Đóng cửa sổ LLAMA-SERVER / HERMES-TEAM hay `taskkill` thì **không** có file này, nên watchdog bật lại cả team trong vòng 5 phút. Nhật ký: `logs\watchdog.log`. Máy đang để không bao giờ ngủ (High performance). Sau khi máy khởi động lại cần có người đăng nhập Windows, trừ khi đã làm theo `docs\van-hanh-24-7.md` (BIOS tự bật máy, Windows tự đăng nhập, Windows Update không tự khởi động lại).
- **Lịch làm việc:** cron của Hermes, cài bằng `install\09-team-schedule.ps1` (prompt ở `config\hermes\cron\*.md`). Giờ Việt Nam:

| Việc | Agent | Lịch | Báo lên kênh |
|---|---|---|---|
| `bai-hom-nay`: lên lịch bài hôm nay và ngày mai; ngày trống thì thêm bài ảnh, Reel chưa có video thì đổi sang ảnh | lead | 05:30 mỗi ngày | `[XONG]` |
| `giu-nhip-ngay`: hôm nay chưa có bài nào thì làm bài ảnh bù | lead | 15:00 mỗi ngày | chỉ khi phải làm bài bù |
| `quet-xu-huong`: thêm ý tưởng vào `y-tuong.md` | researcher | 00:15 và 04:15 (chỉ chạy đêm, từ 19/12) | không |
| `ban-tin-vi-mo`: bản tin kinh tế, chính trị, công nghệ thế giới cho chủ máy, lưu ở `research\ban-tin-vi-mo\<ngày>.md` | researcher | 07:00 mỗi ngày | tóm tắt 8–12 dòng |
| `xuong-video`: làm video (tối đa 2) cho bài Reel trong 3 ngày tới | coder | 01:30 mỗi đêm | không |
| `so-lieu-ngay`: số liệu vào `so-lieu.csv` | lead | 23:00 | một dòng |
| `tong-ket-tuan`: báo cáo tuần, lập lịch tuần tới | lead → sales → content | Chủ nhật 20:00 | `[XONG]` |
| `tong-ket-thang`, `tong-ket-quy` | lead → researcher → sales → content | ngày 1 hằng tháng / quý | `[XONG]` hoặc `[PLANNING]` |

- **Tự vận hành:** dự án `projects\social-growth\README.md`. Chủ máy chỉ duyệt PLANNING tổng thể (ai-lead ghi `DUYET.md`) và việc quan trọng (`[CẦN DUYỆT]`). Chưa có `DUYET.md` thì team chỉ làm nháp. Từ 2026-12-13: mỗi ngày ít nhất 1 bài, cả 7 ngày (chủ máy yêu cầu).
- **Cài lại một vài việc:** `install\09-team-schedule.ps1 -Only bai-hom-nay,giu-nhip-ngay`. Xoá một việc sẽ huỷ lượt đang chạy của việc đó, nên chỉ cài lại đúng việc đã sửa. Chạy ngay một việc: `hermes cron run <id>`. Lệnh này chạy việc ngay trong cửa sổ gõ lệnh và chờ đến khi xong.
- **Xưởng video:** `tools\studio\README.md` (HTML / three.js ra MP4, giọng đọc Kokoro, nhạc tạo bằng thuật toán).

## Thêm hoặc đổi agent
- Agent mới: `hermes profile create <ten> --clone`, viết `SOUL.md`, rồi thêm một dòng mô tả vào bảng của Trưởng nhóm trong `souls\lead.md`.
- Chuyển một agent sang AI cloud: `hermes -p <ten> model` (chọn provider, nhập API key). Các agent khác vẫn chạy local.
