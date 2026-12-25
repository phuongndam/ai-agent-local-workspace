# AI local workspace: Muse Glimmer 1.5 + llama.cpp + Hermes Agent team + OpenCode

Một team AI agent chạy hoàn toàn trên máy Windows: model **Muse Glimmer 1.5 30B** (context 128K, đọc được ảnh; trước 25/12/2026 là Qwen4-35B-A3B) qua **llama.cpp**, **4 agent Hermes** (Trưởng nhóm, Lập trình viên, Nghiên cứu web, Điều khiển máy) chat qua **Mattermost**, cộng thêm **OpenCode** và các MCP để điều khiển Windows và trình duyệt.

## Dùng hằng ngày (thư mục `scripts\`)
| File | Việc |
|---|---|
| `start-llama.bat` | Mở cửa sổ **LLAMA-SERVER** và chờ model sẵn sàng (~40 giây). Web chat có gửi ảnh: http://127.0.0.1:8090 |
| `status-llama.bat` | Xem trạng thái, context, VRAM, RAM |
| `bench-llama.bat` | Đo tốc độ sinh chữ và đọc prompt của model đang chạy |
| `stop-llama.bat` | Tắt model nhẹ nhàng (Ctrl+C, quá 20 giây thì buộc tắt) và trả lại VRAM |
| `kill-llama.bat` | Buộc tắt ngay mọi tiến trình llama.cpp |
| `kill-all-ai.bat` | Buộc tắt llama.cpp, Hermes, OpenCode, MCP và trình duyệt của agent (không đụng Chrome của bạn) |
| `restart-llama.bat` | Khởi động lại model (sau khi đổi cấu hình) |
| `start-team.bat` / `stop-team.bat` | Bật/tắt gateway Hermes cho 4 agent (Mattermost + bảng kanban). `start-team` tự bật model nếu chưa chạy |
| `status-team.bat` | Trạng thái gateway, 4 agent và bảng kanban |
| `hermes-chat.bat [lead\|coder\|researcher\|operator]` | Chat với một agent trong terminal |
| `start-chrome-agent.bat` | Mở Chrome riêng cho agent (cổng 9222). Đăng nhập sẵn các trang cần dùng trong cửa sổ này |

Thứ tự thường dùng: `start-llama.bat`, rồi `start-team.bat`. Xong việc thì `kill-all-ai.bat` để trả lại toàn bộ GPU/RAM.

## Cài đặt (máy mới)
Xem `docs\multi-machine.md`. Tóm tắt: chạy lần lượt `install\01` … `07`.

## Tài liệu
- `docs\design.md`: thiết kế và các lựa chọn
- `docs\llama-tuning.md`: số đo tốc độ, lý do chọn cấu hình, cách bật PCIe Gen3
- `docs\mattermost-setup.md`: tạo bot và kết nối Mattermost
- `docs\operations.md`: theo dõi team (`scripts\team-health.bat`), các bất cập đã tìm ra và cách sửa
- `docs\agents.md`: 4 agent, công cụ và MCP của từng agent
- `projects\`: ghi chú vận hành các dự án của chủ máy mà team làm việc cùng (V5 Landing Kit, Social CMS)
- `docs\multi-machine.md`: dựng trên máy 4060 Ti / 3090 khác, chuyển agent sang AI cloud

## Bảo mật
Token, API key và mật khẩu **không** đưa vào git (`.gitignore` chặn `*.env`, `*.local.*`). Token Mattermost nằm trong `%LOCALAPPDATA%\hermes\...\.env`. llama-server chỉ nghe ở `127.0.0.1`.
