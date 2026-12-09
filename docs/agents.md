# 4 agent và công cụ của từng agent

Mọi agent là một **profile Hermes** trong `runtime\hermes` (`HERMES_HOME`). Cả 4 dùng chung model local `qwen4-35b-a3b` tại `http://127.0.0.1:8080/v1` (context 192K = 196.608 token, đọc được ảnh).

| Agent | Profile | SOUL (tính cách) | Công cụ thêm |
|---|---|---|---|
| Trưởng nhóm | `default` | `config\hermes\souls\lead.md` | **kanban** (giao việc cho agent khác), delegation |
| Lập trình viên | `coder` | `souls\coder.md` | terminal (Git Bash), file, code_execution; gọi `opencode run` khi cần |
| Nghiên cứu web | `researcher` | `souls\researcher.md` | Playwright MCP (31 tool, `--caps=vision`), chrome-devtools MCP (33 tool, Chrome của agent cổng 9222), browser của Hermes |
| Điều khiển máy | `operator` | `souls\operator.md` | **Windows-MCP** (21 tool: Snapshot, Click, Type, Shortcut, App, Screenshot, PowerShell…), computer_use |

## Team làm việc với nhau thế nào
- **Kanban** (bảng việc chung của Hermes): Trưởng nhóm tạo task và giao cho `coder` / `researcher` / `operator`. Dispatcher chạy trong gateway (`start-team.bat`) cứ 15 giây kiểm tra bảng và gọi đúng agent làm.
  - `kanban.max_in_progress = 1`: chỉ **một** task chạy tại một thời điểm, vì một GPU chỉ phục vụ được một agent.
  - Xem bảng: `scripts\status-team.bat` hoặc `runtime\hermes\bin\hermes.exe kanban list`.
- **Mattermost**: bạn nhắn `@ai-lead <việc>` trong kênh team; mỗi agent chỉ làm khi được @mention (xem `docs\mattermost-setup.md`). Theo dõi và các bất cập đã sửa: `docs\operations.md`, `scripts\team-health.bat`.
- **Chat trực tiếp trong terminal**: `scripts\hermes-chat.bat coder` (hoặc `lead`, `researcher`, `operator`).

## Dự án của chủ máy
Ghi chú vận hành ở `projects\<dự án>\README.md`; Hermes ghi phần tự tìm hiểu vào `hermes-notes.md` cùng chỗ. SOUL của Trưởng nhóm và coder đã có bảng dự án và quy tắc an toàn.
- **Social CMS Scheduler:** MCP `social-cms` (HTTP, `?profile=lite` → tool `cms` + `cms_help`) gắn vào `default` (Trưởng nhóm) và `coder` bằng `install\07-link-projects.ps1`, khi đã có token agent.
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
- **Computer use** (cua-driver) của Hermes cần chạy `hermes computer-use install --upgrade` **một lần** trong terminal của bạn, vì bước này cần bấm UAC. Agent Điều khiển máy vẫn làm việc được bằng Windows-MCP.
- Windows-MCP có hộp thoại xin quyền điều khiển máy (tự đồng ý sau 10 giây nếu không trả lời). Muốn tắt điều khiển: đặt `WINDOWS_MCP_CONTROL=false`.
- Tool có sẵn của từng agent: `runtime\hermes\bin\hermes.exe -p <profile> tools list`. MCP: `... -p <profile> mcp list`.

## Thêm hoặc đổi agent
- Agent mới: `hermes profile create <ten> --clone`, viết `SOUL.md`, rồi thêm một dòng mô tả vào bảng của Trưởng nhóm trong `souls\lead.md`.
- Chuyển một agent sang AI cloud: `hermes -p <ten> model` (chọn provider, nhập API key). Các agent khác vẫn chạy local.
