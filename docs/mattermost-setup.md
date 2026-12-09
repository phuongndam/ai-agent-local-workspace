# Kết nối team agent với Mattermost

Team dùng **server Mattermost bạn đang có** (web, desktop, điện thoại đều dùng được). Mỗi agent là **một bot riêng**. Agent nào cũng **chỉ nhận việc khi được @tag** (hoặc nhắn riêng/DM).

| Phòng | Agent (profile Hermes) | Bot | Việc |
|---|---|---|---|
| Điều hành | Trưởng nhóm (`default`) | `ai-lead` | Chia việc tuần tự, nhận bàn giao, **người duy nhất tag chủ máy** |
| Marketing | Content Marketing (`content`) | `ai-content` | Kế hoạch nội dung, caption, đăng / lên lịch trên Social CMS |
| Marketing | Nghiên cứu thị trường (`researcher`) | `ai-researcher` | Xu hướng, đối thủ, ý tưởng (web) |
| Sales | Sales (`sales`) | `ai-sales` | Chào hàng, kịch bản trả lời khách, đọc số liệu bài đăng |
| IT | Lập trình viên (`coder`) | `ai-coder` | Code, animation/media, sửa lỗi phần mềm (worktree riêng, chờ Claude review) |
| IT | Vận hành máy (`operator`) | `ai-operator` | Chuột/bàn phím thật: phần mềm Windows, upload file qua giao diện web |

## 1. Tạo bot (cần quyền System Admin)
1. **System Console → Integrations → Bot Accounts** → bật *Enable Bot Account Creation*.
2. Menu chính → **Integrations → Bot Accounts → Add Bot Account**, tạo lần lượt 6 bot ở bảng trên (Role: Member).
3. Mỗi bot tạo xong sẽ hiện **Access Token** **một lần duy nhất**. Copy ngay; không chia sẻ token giữa các agent.
4. Thêm các bot vào team của bạn.

## 2. Tạo kênh làm việc chung
1. Tạo kênh (ví dụ `ai-team`, nên để Private), mời bạn và các bot vào.
2. Lấy **Channel ID**: bấm tên kênh → *View Info* (hoặc *Copy Link*; ID là chuỗi 26 ký tự).
3. Lấy **User ID của bạn**: ảnh đại diện → *Profile* → menu `...` → *Copy User ID*.

## 3. Điền cấu hình
1. Copy `config\hermes\mattermost.env.example` thành `config\hermes\mattermost.local.env`. File này **không** lên git.
2. Điền `MATTERMOST_URL`, `MATTERMOST_ALLOWED_USERS` (User ID của bạn), `OWNER_USERNAME` (username của bạn, để ai-lead tag khi báo cáo), `MATTERMOST_TEAM_CHANNEL`, các `*_TOKEN` và `BOT_USER_IDS`.
3. Chạy:
   ```powershell
   powershell -ExecutionPolicy Bypass -File install\05-setup-agents.ps1
   powershell -ExecutionPolicy Bypass -File install\06-configure-mattermost.ps1
   ```
   `05` cài SOUL và điền `OWNER_USERNAME` vào chỗ `{{OWNER_MENTION}}`, nên tên của bạn không nằm trong repo.
4. Bật team: bấm đúp `scripts\start-team.bat` (tự bật model nếu chưa chạy).

## 4. Cách làm việc với team
- **Giao việc:** trong `~ai-team` nhắn `@ai-lead <việc>`. Lead tự lập kế hoạch, giao từng bước cho từng phòng, nhận bàn giao rồi giao bước kế (**tuần tự**: A xong, bàn giao, B mới nhận).
- Muốn giao thẳng một người: `@ai-content ...`, `@ai-coder ...`. Agent đó làm xong sẽ bàn giao cho ai-lead để lead báo bạn.
- **Tin không có `@ai-...` thì không agent nào nhận việc.** Bạn cứ nói chuyện với người thật khác trong kênh, kể cả trong thread.
- **Chỉ ai-lead tag bạn**, và chỉ với 3 loại tin: `[PLANNING]` (kế hoạch lúc bắt đầu), `[XONG]` (kết quả), `[VẤN ĐỀ]` (lỗi, cần duyệt hoặc quyết định). Còn lại các agent tự nhắn và bàn giao cho nhau, không tag bạn.
- Chỉ @tag agent nào bạn muốn nó làm việc: tin có `@ai-lead` và `@ai-coder` thì cả hai cùng nhận.
- Vì dùng chung một GPU, các agent **làm lần lượt**. Tin đến lúc đang bận sẽ xếp hàng.

## Đã cấu hình trên máy EP2C602 (2026-12-09)
| | |
|---|---|
| Server | `https://chat.v5si.com`, team **V5SI** (`cav`) |
| Kênh | `~ai-team` (Private, tên hiển thị "AI Team (Hermes local)") |
| Bot | `ai-lead`, `ai-content`, `ai-researcher`, `ai-sales`, `ai-coder`, `ai-operator` (Role: Member) |
| Người ra lệnh | tài khoản chủ máy (System Admin); username nằm trong `mattermost.local.env` |

Token và ID nằm trong `config\hermes\mattermost.local.env` (không lên git). Bot cũ `hermesagentcav` ("Hermes AI Local") chưa dùng tới.

**Máy thứ hai / thứ ba:** mỗi máy tạo **bộ bot riêng** (ví dụ `ai-lead-3090`, ...) và kênh riêng, hoặc chỉ một máy bật gateway. Nếu hai máy cùng dùng một token bot, cả hai sẽ cùng trả lời một tin nhắn.

## An toàn đã cài sẵn
- Chỉ User ID trong `MATTERMOST_ALLOWED_USERS` ra lệnh được; mọi agent (kể cả lead) cần được @tag (`MATTERMOST_REQUIRE_MENTION=true`, `LEAD_FREE_RESPONSE=false`).
- Bot chỉ phản hồi bot khác khi được @mention (`MATTERMOST_ALLOW_BOTS=mentions`). Bộ chống vòng lặp `gateway.bot_loop_guard`: tối đa 12 lượt bot nối nhau sau một tin của người, 20 tin bot / 5 phút.
- Mỗi agent chỉ nghe trong kênh team (`MATTERMOST_ALLOWED_CHANNELS`) và DM.

## Telegram (sau này)
Hermes hỗ trợ sẵn: tạo bot bằng @BotFather, điền `TELEGRAM_BOT_TOKEN` và `TELEGRAM_ALLOWED_USERS` vào `.env` của agent. Muốn các bot đọc được tin của nhau trong nhóm, bật *Bot-to-Bot Communication* trong @BotFather, tắt Group Privacy và cho bot làm admin nhóm.
