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