# Hermes notes — Social CMS Scheduler

Tóm tắt cho team AI (Hermes), kiểm tra thực tế 09/12/2026. Đọc thêm: `README.md` cùng thư mục (ghi chú vận hành), `docs/ai-agent-integration/README.md` trong dự án.

## Mục đích
App tạo nội dung bằng AI và đăng/lên lịch bài lên các kênh social của người dùng (Facebook, Instagram, Google Business Profile, TikTok). Node/Express 5 + Prisma/PostgreSQL + Redis; frontend Next.js 15. Bản thật: `https://socialcms.v5si.com` (EC2 → Nginx → backend `127.0.0.1:7377`).

## Cấu trúc chính (nguồn)
- `backend/src/` — `agent/` (MCP + JSON API cho agent: `mcp.js`, `json-api.js`, `registry.js`, `operations/`), `channels/` (4 publisher + luật đăng + health), `services/`, `jobs/`, `oauth/` (OAuth 2.1 cho Claude/ChatGPT), Prisma migrations.
- `frontend/` — Next.js 15, có trang `/oauth/consent/[uid]`.
- Tài liệu chính: `docs/ai-agent-integration/README.md`, `deployment/README.md` (mục Agent access), `backend/src/agent/instructions.js`.
- `CLAUDE.md` trong repo là guideline chung (think before coding, simplicity, surgical changes) — không có quy tắc riêng của dự án ngoài ghi chú Hermes.

## MCP / API (đã kiểm tra 09/12)
- Endpoint MCP: `https://socialcms.v5si.com/api/mcp` (Streamable HTTP, **chỉ POST**; `?profile=lite` cho model nhỏ — profile này chỉ có 2 tool `cms`, `cms_help`).
- **Kết quả probe:** `GET /api/mcp` → `405` (đúng thiết kế: chỉ nhận POST). `POST initialize` không token → `401 {"error":"agent token missing"}`. → **Server sống và phản hồi đúng.**
- JSON API thay thế (không cần MCP): `GET /api/agent/v1/tools`, `POST /api/agent/v1/call` body `{"op":"posts.list","args":{}}`, `GET /api/agent/v1/openapi.json`.

## Cần gì để kết nối (còn thiếu token)
1. Chủ máy tạo token agent: app → **Settings → Agent access → New token**, name `Hermes local (<máy>)`, quyền mặc định, profile **Lite**, 90 ngày, **không** bật *Publish directly*. Token chỉ hiện một lần.
2. Dán token vào `config\hermes\projects.local.env` dòng `CMS_AGENT_TOKEN=`.
3. Chạy `powershell -ExecutionPolicy Bypass -File install\07-link-projects.ps1` (ghi token vào `.env` các profile, thêm MCP `social-cms` vào `config.yaml`, gọi thử initialize).
4. Restart team (`stop-team.bat` / `start-team.bat`), kiểm `hermes.exe -p default mcp list` thấy `social-cms ✓`.
- Lưu ý: các PR #103–#107 của phase 0–2 đang mở trên GitHub (tính năng agent) — cần hỏi chủ máy đã merge/deploy chưa; production đang trả 401 với thông báo chuẩn của phase 1 nên endpoint đã deploy.
- **Kiểm tra thêm 09/12 (phiên @coder):** `config\hermes\projects.local.env` có mặt nhưng dòng `CMS_AGENT_TOKEN=` **chưa điền**; `config.yaml` profile coder **chưa có** server MCP `social-cms` (chưa chạy script 07) → kết nối được khi nào chủ máy tạo token và chạy xong bước 2–3. `GET /api/agent/v1/tools` không token cũng trả 401 `agent token missing`; header 401 kèm `WWW-Authenticate: Bearer resource_metadata=…` (OAuth 2.1) + danh sách scope.

## Team agent làm được gì (khi có token)
- **Tự do (đọc + nháp):** `overview`, `posts.list/get`, `posts.create/update/archive` (bản nháp), `publish.check`, `channels.list/rules/health`, `media.search/get`, `insights.*`. Lite profile: gọi tool `cms` với `op` + `args`, tra tham số bằng `cms_help`.
- **Phải hỏi chủ máy và chờ đồng ý:** `publish.schedule`, `publish.now`, `publish.retry`, `publish.cancel`, `posts.archive`, `media.import`. Token ở chế độ approval — lệnh đăng của agent vẫn chờ người duyệt trong app.
- Không in token ra chat/log/ghi chú. Giới hạn: 60 lệnh/phút, 30 lệnh đăng/giờ.
- Lỗi hay gặp: 401 = thiếu/sai/hết token; 403 = thiếu quyền hoặc gọi qua http; 405 = GET vào `/api/mcp`.

## Nhật ký Hermes
- 09/12/2026: Probe MCP production — server sống (405 với GET, 401 "agent token missing" với POST không token). Chưa có token nên chưa gọi thử tool thật. Ghi tóm tắt vào file này.
- 09/12/2026 (phiên @coder): xác nhận `CMS_AGENT_TOKEN` chưa điền trong `projects.local.env`, profile coder chưa nối MCP `social-cms`; probe thêm `/api/agent/v1/tools` không token → 401. Đọc `deployment/README.md` mục *Agent access* (dòng 282+) khớp ghi chú.
- 09/12/2026 (phiên @coder, sau khi chủ máy cấp token + nối MCP): gọi thử **chỉ đọc** qua tool `cms` — `cms_help` OK (liệt kê topics), `overview.get` OK (posts: scheduled 0, approval 0, failed 0, drafts 0, published 7d 0; channels 0 ok), `channels.list` OK (0 channels · 0 problems), `posts.list` limit 5 → "no posts match". → **Token hợp lệ, MCP hoạt động đúng**, nhưng workspace đang trống (chưa có kênh/bài nào) — cần chủ máy kết nối kênh social trong app trước khi đăng/lên lịch. Chưa thực hiện lệnh ghi nào.
- 09/12/2026 (kiểm tra MCP thật — Trưởng nhóm): Token đã hoạt động. Gọi 4 op đọc qua MCP `social-cms`:
  - `cms_help` → trả danh sách topic OK (21 topics).
  - `overview.get` → now Wed Dec 9 12:33 UTC · scheduled 0 · awaiting approval 0 · failed 0 · drafts 0 · published 7d 0 · channels 0 ok.
  - `channels.list` → 0 channels · 0 problems · 0 not checked.
  - `posts.list` (limit 5) → "no posts match".
  - **Kết luận:** MCP nối thành công, token hợp lệ, mọi op đọc trả response chuẩn. Tài khoản chưa có kênh social nào và chưa có bài nào.
- 09/12/2026: Test quy trình lên lịch — tạo nháp P2 (kênh A1, Facebook "Suonghach"), `publish.schedule` 10/12/2026 09:00 (+07:00) chờ duyệt. Lưu ý: CMS hiển thị giờ theo UTC ("Dec 10 02:00" = 09:00 VN), gửi kèm offset `+07:00` là đúng. Quy trình chạy được từ nháp → publish.check → schedule (chờ duyệt trong app).
- 10/12/2026 (chủ máy duyệt trên Mattermost): lên lịch P2–P5 cách nhau 1 tiếng (P2 10:00, P3 11:00, P4 12:00, P5 13:00 +07:00; CMS hiển thị UTC 03:00–06:00). `publish.check` cả 4 đạt; `publish.schedule` OK. Chủ máy cho phép `media.import` thử file mẫu điện thoại → import 5 file từ `socialcms-media.v5si.com/_samples/`: M10 (HEIC→jpg), M11 (jpg xoay→jpg), M12 (AVIF→jpg), M13 (MOV 4K HDR→mp4), M14 (AVI→mp4). Ảnh chuyển xong ngay; video chuyển sau ~90s. File mẫu gốc trên bucket đã được xoá ngày 10/12 (link trả 404). M10–M14 là bản sao riêng trong Library, vẫn dùng được. P2 lên Facebook lúc 10:00, P3 lên Facebook + Instagram lúc 11:00.
- 09/12/2026 (test đăng 3 dạng bài — Trưởng nhóm điều phối, ai-coder/ai-operator/ai-researcher thực hiện):
  - **Media**: token không import được file local (CMS chỉ nhận link công khai) → upload qua giao diện web hoạt động tốt: Library → *Upload Media* → chọn file từ máy (operator điều khiển Chrome qua Windows-MCP, 4/4 file, có screenshot bằng chứng).
  - **3 bài thử** (media từ `F:\AI-local-workspace\projects\building-anim\`, do ai-coder render từ HTML three.js): P3 = 1 ảnh (M6 `img1.png`), P4 = 2 ảnh (M7 `img2.png` + M8 `img3.png`), P5 = video reel dọc (M9 `reel.mp4`, 1080×1920 H.264 yuv420p 22.8s). Caption tiếng Việt, đánh dấu [BÀI THỬ].
  - `publish.check` cả 3 bài đạt ("ready for A1 fb, A2 ig"); `publish.now` trả "sent for approval" cho cả 3 — bài nhân 2 kênh A1 (Facebook) + A2 (Instagram), trạng thái `approval`, không bài nào `failed`. Chủ máy duyệt tại /w/main/dashboard.
  - **Kết luận**: quy trình end-to-end hoạt động: HTML→render media→upload Library (web UI)→`media.search`→`posts.create`→`publish.check`→`publish.now`→chờ duyệt→đăng 2 kênh. Profile researcher có MCP `social-cms` kết nối bình thường.
  - 13/12/2026 00:3x (cron bài hàng ngày, Trưởng nhóm): DUYET.md có (duyệt 12-11 + bổ sung 13/12 "mỗi ngày tối thiểu 1 bài"). lich-dang.csv trống ngày 13 & 14/12 → thêm 2 bài carousel 2 ảnh 4:5:
    - P9 "Sugar cookie latte at home" (trụ A, ảnh M22+M23 `media.generate` 4:5) — `publish.check` đạt ("ready for A1 fb, A2 ig"), `publish.schedule` 13/12 18:30 VN (11:30 UTC), targets A1,A2, key `social-growth-20261213-1830` → `scheduled`.
    - P10 "Matcha — why it keeps growing" (trụ B, ảnh M24+M25) — check đạt, schedule 14/12 18:30 VN (11:30 UTC), key `social-growth-20261214-1830` → `scheduled`.
    - `posts.get` xác nhận cả 2 `scheduled` đúng giờ, đủ 2 kênh. Hôm nay/ngày mai không có bài Reel nên không xử lý video. `lich-dang.csv` đã cập nhật ma_bai + trang_thai=`da-len-lich`. Token đang ở chế độ ĐĂNG TRỰC TIẾP nên schedule là lên lịch thật, không chờ duyệt trong app.