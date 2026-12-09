# Social CMS Scheduler: ghi chú vận hành cho team AI

App tạo nội dung bằng AI và đăng/lên lịch bài lên kênh social của người dùng. Do chủ máy phát triển.

## Đường dẫn
| | |
|---|---|
| Mã nguồn | `E:\Dev\CMS\social-cms-scheduler` (Node/Express 5 + Prisma/PostgreSQL + Redis; frontend Next.js 15) |
| App chạy thật | `https://socialcms.v5si.com` (EC2 → Nginx → backend `127.0.0.1:7377`) |
| MCP cho agent | `https://socialcms.v5si.com/api/mcp?profile=lite` (Streamable HTTP, chỉ POST) |
| API JSON (curl) | `GET /api/agent/v1/tools`, `POST /api/agent/v1/call` với body `{"op":"posts.list","args":{}}`, `GET /api/agent/v1/openapi.json` |
| Tài liệu nên đọc trước | `docs/ai-agent-integration/README.md` (bàn giao chính), `deployment/README.md` (mục *Agent access*), `backend/src/agent/instructions.js` (hướng dẫn server gửi cho agent) |

## Kết nối Hermes (đã cấu hình sẵn trong repo này)
1. **Tạo token agent** (người làm, token chỉ hiện một lần). Vào app → **Settings → Agent access → New token**:
   - Name: `Hermes local (<tên máy>)`.
   - Quyền: giữ mặc định (đọc kênh, đọc thư viện media, tạo nháp, sửa/lưu trữ/lên lịch nháp, đọc bài, đọc số liệu).
   - Profile: **Lite (small local models)**. Model local dùng 2 tool (`cms`, `cms_help`) thay vì 7, nên prompt nhẹ hơn nhiều.
   - Expires: 90 ngày. **Hết hạn thì tạo token mới** và chạy lại bước 3.
   - **Không** bật *Publish directly* cho token này.
2. Dán token vào `config\hermes\projects.local.env`, dòng `CMS_AGENT_TOKEN=` (file này không lên git).
3. Chạy `powershell -ExecutionPolicy Bypass -File install\07-link-projects.ps1`. Script này:
   - ghi `CMS_AGENT_TOKEN` vào `.env` của các profile ở `CMS_PROFILES` (mặc định: Trưởng nhóm `default` và `coder`);
   - thêm server MCP `social-cms` vào `config.yaml` của các profile đó. Mẫu: `config\hermes\mcp-social-cms.yaml`, header `Authorization: Bearer ${CMS_AGENT_TOKEN}` do Hermes tự thay;
   - gọi thử `initialize`. Thấy `HTTP 200` là token dùng được.
4. Khởi động lại team: `scripts\stop-team.bat` rồi `scripts\start-team.bat`.
5. Kiểm tra: `runtime\hermes\bin\hermes.exe -p default mcp list` phải thấy `social-cms ✓ enabled`.

## Tool agent dùng được
Ở profile lite, agent gọi `cms` với `op` + `args`, và gọi `cms_help` khi cần xem tham số. Các `op`:

| op | Việc | Loại |
|---|---|---|
| `overview` | Bài đã lên lịch / lỗi / nháp, kênh có vấn đề, giờ hiện tại | Đọc |
| `posts.list`, `posts.get` | Liệt kê / đọc bài | Đọc |
| `posts.create`, `posts.update`, `posts.archive` (+ `undo`) | Tạo / sửa / lưu trữ **bản nháp** | Ghi |
| `publish.check` | Kiểm bài theo luật kênh trước khi đăng | Đọc |
| `publish.schedule`, `publish.now`, `publish.retry` | Lên lịch / đăng ngay / gửi lại | **Đăng bài** |
| `publish.cancel` | Huỷ lịch chưa chạy | Ghi |
| `channels.list`, `channels.rules`, `channels.health` | Kênh đã kết nối, luật đăng, tình trạng | Đọc |
| `media.search`, `media.get`, `media.import` | Thư viện media (import: 20 lần/giờ) | Đọc / Ghi |
| `insights.summary`, `insights.top_posts`, `insights.website` | Số liệu kết quả | Đọc |

Tên `op` chính xác luôn tra bằng `cms_help`, vì server có thể đổi.

## Quy tắc an toàn cho agent
- **Được tự làm:** mọi thao tác đọc, `publish.check`, tạo / sửa bản nháp.
- **Phải hỏi chủ máy trên Mattermost và chờ đồng ý:** `publish.schedule`, `publish.now`, `publish.retry`, `publish.cancel`, `posts.archive`, `media.import`.
- Token đang ở chế độ **cần duyệt** (mặc định). Lịch đăng và lệnh đăng ngay của agent sẽ chờ người duyệt trong app. Không xin bật *Publish directly*.
- Không in token ra chat, log hay file ghi chú.
- Giới hạn: 60 lệnh/phút, 30 lệnh đăng/giờ mỗi token.

## Chạy app local (chỉ khi cần thử, không đụng mạng xã hội thật)
`docker compose -f docker-compose.app.yml -f docker-compose.dev.yml up -d --build` → backend `http://localhost:7377`, frontend `:8000`, Mailpit `:8025`. Bản dev đặt `SOCIAL_PUBLISHING_DISABLED=true`.
- MCP local qua HTTP cần `AGENT_ALLOW_HTTP=true` trong `.env` gốc, nếu không sẽ bị 403.
- Backend không chạy nếu thiếu `API_KEY_SECRET`. Lúc ghi chú này, `.env` gốc trên máy này chưa có 2 biến trên.

## Lỗi hay gặp
| Hiện tượng | Nguyên nhân / cách xử lý |
|---|---|
| `HTTP 401` | Thiếu, sai hoặc hết hạn token. Tạo token mới, sửa `projects.local.env`, chạy lại `07-link-projects.ps1`. |
| `HTTP 403` | Token thiếu quyền cho thao tác đó, hoặc gọi qua `http://` (server chỉ nhận HTTPS, trừ khi bật `AGENT_ALLOW_HTTP`). |
| `HTTP 405` | Gọi GET vào `/api/mcp`. Endpoint này chỉ nhận POST. |
| `mcp list` không thấy `social-cms` | Chưa chạy `07-link-projects.ps1`, hoặc chưa khởi động lại team. |
| Agent chậm hoặc bối rối vì nhiều tool | Dùng `?profile=lite` (đã đặt sẵn). |

## Nhật ký
- 2026-12-09: MCP production trả `401` khi không có token (endpoint sống). Đã có cấu hình Hermes. **Chưa tạo token agent** (chờ chủ máy), nên chưa gọi thử tool thật.
