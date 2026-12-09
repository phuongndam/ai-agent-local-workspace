# Kết nối team agent với Mattermost

Team dùng **server Mattermost bạn đang có** (web, desktop, điện thoại đều dùng được). Mỗi agent là **một bot riêng**.

| Agent (profile Hermes) | Tên bot gợi ý | Phản hồi khi nào |
|---|---|---|
| Trưởng nhóm (`default`) | `ai-lead` | Mọi tin nhắn của bạn trong kênh team (không cần @), và DM |
| Lập trình viên (`coder`) | `ai-coder` | Khi được @mention, và DM |
| Nghiên cứu web (`researcher`) | `ai-researcher` | Khi được @mention, và DM |
| Điều khiển máy (`operator`) | `ai-operator` | Khi được @mention, và DM |

## 1. Tạo 4 bot (cần quyền System Admin)
1. **System Console → Integrations → Bot Accounts** → bật *Enable Bot Account Creation*.
2. Menu chính → **Integrations → Bot Accounts → Add Bot Account**, tạo lần lượt `ai-lead`, `ai-coder`, `ai-researcher`, `ai-operator` (Role: Member).
3. Mỗi bot tạo xong sẽ hiện **Access Token** **một lần duy nhất**. Copy ngay; không chia sẻ token giữa các agent.
4. Thêm cả 4 bot vào team của bạn.

## 2. Tạo kênh làm việc chung
1. Tạo kênh (ví dụ `ai-team`, nên để Private), mời bạn và 4 bot vào.
2. Lấy **Channel ID**: bấm tên kênh → *View Info* (hoặc *Copy Link*; ID là chuỗi 26 ký tự).
3. Lấy **User ID của bạn**: ảnh đại diện → *Profile* → menu `...` → *Copy User ID*.

## 3. Điền cấu hình
1. Copy `config\hermes\mattermost.env.example` thành `config\hermes\mattermost.local.env`. File này **không** lên git.
2. Điền `MATTERMOST_URL` (ví dụ `https://chat.cuaban.com`), `MATTERMOST_ALLOWED_USERS` (User ID của bạn), `MATTERMOST_TEAM_CHANNEL` và 4 token.
3. Chạy:
   ```powershell
   powershell -ExecutionPolicy Bypass -File install\06-configure-mattermost.ps1
   ```
4. Bật model rồi bật team: `scripts\start-llama.bat`, sau đó `scripts\start-team.bat`.

## 4. Cách nói chuyện với team
- Trong `~ai-team`: nhắn bình thường là Trưởng nhóm nhận việc, tự chia việc và @mention các agent khác.
- Muốn giao trực tiếp: `@ai-coder sửa lỗi ...`, `@ai-researcher tìm ...`, `@ai-operator mở Excel và ...`.
- Agent trả lời trong thread của tin nhắn.
- Vì dùng chung một GPU, các agent **làm lần lượt**. Tin nhắn đến lúc đang bận sẽ xếp hàng.

## An toàn đã cài sẵn
- Chỉ User ID trong `MATTERMOST_ALLOWED_USERS` ra lệnh được.
- Bot chỉ phản hồi bot khác khi được @mention (`MATTERMOST_ALLOW_BOTS=mentions`). Hermes còn có bộ chống vòng lặp (`gateway.bot_loop_guard`, tối đa 4 bước).
- Mỗi agent chỉ nghe trong kênh team (`MATTERMOST_ALLOWED_CHANNELS`) và DM.

## Telegram (sau này)
Hermes hỗ trợ sẵn: tạo bot bằng @BotFather, điền `TELEGRAM_BOT_TOKEN` và `TELEGRAM_ALLOWED_USERS` vào `.env` của agent. Muốn các bot đọc được tin của nhau trong nhóm, bật *Bot-to-Bot Communication* trong @BotFather, tắt Group Privacy và cho bot làm admin nhóm.
