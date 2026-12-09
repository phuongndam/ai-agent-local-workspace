# Vận hành và theo dõi team AI

## Kiểm tra nhanh mỗi ngày
```powershell
scripts\team-health.bat        # mặc định 24 giờ qua; team-health.bat 6 = 6 giờ qua
```
Báo cáo gồm:
- **State**: llama-server có chạy không, gateway, bot nào đã kết nối Mattermost.
- **Agent sessions**: mỗi phiên làm việc gồm giờ bắt đầu, agent, nguồn (`mattermost`, `kanban`, `sub` = subagent, `oneshot`), số phút, số lần gọi model (`calls`), số lần dùng tool, token sinh ra, tỉ lệ "suy nghĩ ẩn" (`reasoning`).
  - Dòng `!! ... two agents started ... within the same 2 minutes` báo hai agent nhận cùng một tin, khả năng cao là làm trùng việc.
- **Hermes errors / warnings**: lỗi và cảnh báo, gom theo loại, kèm số lần xuất hiện.
- **llama-server**: số token đọc/sinh, tốc độ, số lần phải đọc lại hơn 15K token (cache miss).

Các chỗ khác cần xem khi có vấn đề:
| Xem gì | Ở đâu |
|---|---|
| Agent đang làm gì | Thread trên Mattermost: bot sửa liên tục tin "⏳ Working — N min — iteration …" |
| Log chi tiết | `runtime\hermes\logs\agent.log`, `gateway.log`, `errors.log` |
| Log model | `logs\llama-server-<giờ>.log` (`prompt eval time` = đọc prompt, `eval time` = sinh chữ) |
| Bảng việc kanban | `scripts\status-team.bat` |

## Những điểm bất cập đã tìm ra và cách sửa (2026-12-09)
Số đo lấy từ buổi chạy thật đầu tiên trên Mattermost: lead + coder đọc 2 dự án, viết MCP cho V5 Landing Kit, gọi thử MCP Social CMS.

| # | Bất cập | Bằng chứng | Đã sửa |
|---|---|---|---|
| 1 | **Lead trả lời mọi tin trong kênh**, kể cả tin gửi `@ai-coder` hay gửi đồng nghiệp | Tin `@ai-coder …` làm cả lead lẫn coder cùng chạy (2 phiên bắt đầu cùng giây, cùng sửa một file). Tin `@canhphan .` cũng làm lead trả lời. | Lead cũng phải được `@ai-lead` (hoặc DM) mới làm. Tuỳ chọn `LEAD_FREE_RESPONSE` trong `mattermost.local.env`, mặc định `false`. |
| 2 | **Bot nhắc tên nhau qua lại** chỉ để xác nhận ("khớp", "Rõ", "Em standby") | Mỗi tin có `@bot` mở một lượt làm việc 1–3 phút trên GPU duy nhất. Lead ghi công "@ai-coder đã viết xong" làm coder mở lượt mới chỉ để đối chiếu. | SOUL cả 4 agent: chỉ dùng `@` khi giao việc; nhắc tên thì không có `@`; không trả lời chỉ để xác nhận; báo xong **một lần**. |
| 3 | **Ghi công sai**: chủ máy bảo "giao ai-coder", lead lại tự làm bằng `delegate_task` rồi báo "ai-coder đã viết xong" | Phiên `sub` (subagent của lead) 26 phút viết `mcp/server.mjs` | SOUL lead: chủ máy chỉ định agent nào thì giao đúng agent đó (`@ai-coder` trong thread hoặc kanban); subagent không phải ai-coder; báo đúng ai làm. |
| 4 | Hermes gửi mức suy nghĩ `medium`, model không nhận | Lỗi `HTTP 400 reasoning_effort "medium" is not supported` ở đầu mỗi phiên, rồi Hermes gửi lại | `agent.reasoning_effort = high` (trong `install\05-setup-agents.ps1`) |
| 5 | Sinh tiêu đề phiên tốn thêm một lượt gọi model | `title_generation timed out after 30s` khi GPU đang bận | `auxiliary.title_generation.model_upgrade_enabled = false` (giữ tiêu đề tạo ngay, không gọi model) |
| 6 | `connect_timeout` trong cấu hình MCP HTTP đã lỗi thời | Cảnh báo `connect_timeout is deprecated` | Bỏ khỏi `config\hermes\mcp-social-cms.yaml` |

### Đã đo nhưng giữ nguyên
- **Mức suy nghĩ `low` hay `high`:** đo cùng một bước làm việc trên model, hai mức chênh nhau chỉ 60–90 token (khoảng 3 giây). Thời gian thực sự mất là do việc bị làm trùng và bot nhắc tên nhau qua lại (mục 1–2), không phải do mức suy nghĩ. Giữ `high` cho chất lượng.
- **Cache prompt của llama-server:** khi chỉ một agent chạy, phần lớn yêu cầu dùng lại cache (LCP similarity 0,9–0,99). Khi hai agent chạy xen kẽ, model phải đọc lại 15–72K token, mất 30–100 giây mỗi lần. Đây thêm một lý do phải tránh việc hai agent làm cùng lúc.

## Quy tắc khi vận hành
- **Nhắn đúng người:** `@ai-lead` cho việc cần chia; `@ai-coder` / `@ai-researcher` / `@ai-operator` khi biết rõ ai làm. Mỗi tin chỉ nhắc một bot.
- **Bật/tắt team từ Explorer hoặc từ terminal của bạn** (bấm đúp `scripts\start-team.bat`). Tiến trình mà Claude desktop bật từ bên trong ứng dụng sẽ bị tắt theo khi phiên Claude kết thúc (gateway ghi `exited UNCLEANLY`).
- Sửa `config.yaml` / `.env` khi gateway đang chạy: Hermes tự nạp lại (log `Re-scanned profile ... after config/.env change`). MCP mới cũng tự nạp cho phiên mới. Đổi `SOUL.md` thì áp dụng từ phiên (thread) mới.
- Agent đang làm (thread còn "⏳ Working") thì đừng khởi động lại gateway: việc đang làm sẽ bị ngắt.
