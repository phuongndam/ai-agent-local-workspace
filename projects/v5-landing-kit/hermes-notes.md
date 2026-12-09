# Hermes notes — V5 Landing Kit

Tóm tắt cho team AI (Hermes), kiểm tra thực tế 09/12/2026. Đọc thêm: `README.md` cùng thư mục (ghi chú vận hành), `CLAUDE.md`, `docs/README-DU-AN.md` trong dự án.

## Mục đích
Bộ khung tạo nhanh website landing page theo brand công ty. Astro 7 build trang tĩnh + trang quản trị PHP 8.2 / SQLite (`/_admin/`) chạy trong Docker (PHP + Apache + Mailpit). Quy trình: chạy local → soạn nội dung trong `_admin` → đóng gói `public_html` → upload lên hosting PHP bất kỳ.

## Cấu trúc chính
- `project.json` — thông tin riêng 1 website (slug, cổng, tên miền, liên hệ); `brands/<id>/brand.config.ts` đọc file này.
- `scripts/` — `site.mjs` (start/stop/pack/backup/password), `new-project.mjs` (tạo site mới), `smoke.mjs` (26 bài kiểm tra Playwright), `check-content.mjs` (kiểm tra nội dung).
- `src/` — content, components/sections (36 khối), i18n; `server/` — `_admin`, `_api`, `_lib` (CMS, blog, menu, chatbot R2…).
- `projects/<slug>/` — các site con (hiện có `cav-site`, cổng 4490/4491), mỗi site một `project.json` + Docker riêng.
- Khoá bí mật (KHÔNG đọc): `.local/`, `site-config*.php`, `*-r2.php`, `*-smtp.php`, `TAI-KHOAN-ADMIN.txt`, `release/.../_data/config.php`.

## Cách chạy / CLI (đã kiểm tra)
- Node ≥ 22 (máy: 24.20), Docker Desktop phải đang chạy; `node_modules`, `dist/` có sẵn.
- **Đã chạy thử 09/12:** `node scripts/check-content.mjs` trong `E:\Website\v5-landing-kit` → exit 0, "Nội dung OK — không có chữ bị cắt; 15 ảnh đều đọc được; luật phụ đề bản dịch (H4) đúng." Lệnh đọc, không ghi.
- `node scripts/site.mjs start --no-open` — build + Docker (ghi local, cần Docker chạy).
- `node scripts/smoke.mjs` — cần site đang chạy, tự tạo rồi xoá dữ liệu thử (ghi tạm).
- `node scripts/site.mjs backup|stop|pack` — ghi local. `password` — không cho agent chạy.

## MCP
**Đã có MCP server (stdio, Node) từ 09/12/2026:** `E:\Website\v5-landing-kit\mcp\server.mjs` — profile gọn 3 tool (`v5_status`, `v5_run`, `v5_admin_read`), không có tool publish/deploy/commit/push. Chi tiết + cách chạy + cách đăng ký: xem mục Nhật ký 09/12/2026 bên dưới và `mcp/hermes-mcp.yaml.example`. Trước đây (trước 09/12) chưa có MCP — agent điều khiển bằng CLI Node qua tool terminal, thư mục làm việc là gốc site cần thao tác.

## Team agent làm được gì (chỉ đọc / local an toàn)
- Đọc tài liệu, mã nguồn, kiểm tra nội dung (`check-content.mjs`), kiểm tra cấu hình `project.json`.
- Được phép khi chủ máy đồng ý: build + chạy local (`site.mjs start`), backup, đóng gói `pack`, sửa code rồi smoke lại (phải 26/26).
- Không: deploy/upload, commit/push, đọc file khoá, chạy `password`, thao tác `_admin` (cần đăng nhập — việc chủ máy).

## Nhật ký Hermes
- 09/12/2026: Đọc `README.md` (ghi chú), `CLAUDE.md`, `README.md` dự án; chạy thử `check-content.mjs` OK. Ghi tóm tắt vào file này.
- 09/12/2026 (phiên @coder): đọc thêm `AGENTS.md` (chỉ trỏ sang `CLAUDE.md`) + `docs/README-DU-AN.md`; xác nhận Node v24.20.0 trên máy; chạy lại `check-content.mjs` → exit 0, 15 ảnh OK.
- 09/12/2026 (phiên @coder — viết MCP server): chủ máy đã duyệt việc code. Đã viết + test xong MCP server stdio cho dự án:
  - **File mới** (thư mục `E:\Website\v5-landing-kit\mcp\`): `server.mjs` (server chính), `test-client.mjs` (test stdio tối giản), `hermes-mcp.yaml.example` (mẫu đăng ký Hermes — CHƯA đăng ký, chờ chủ máy duyệt). Dependency `@modelcontextprotocol/sdk@^1.32.2` đã cài vào `node_modules` (package.json được npm cập nhật — đây là dependency duy nhất được phép cài).
  - **3 tool (profile lite):**
    - `v5_status` — chỉ đọc: project.json, Node, Docker daemon, container `<slug>-web-1`, site có chạy chưa, danh sách site con.
    - `v5_run` — whitelist argv cố định (không shell tùy ý): `check_content` (đọc); `backup` / `stop` / `pack` / `start` (ghi local — **bắt buộc `confirm: true`** khi chủ máy đã đồng ý); tham số `site` cho site con trong `projects/` (mặc định bộ khung gốc). Không có `password`.
    - `v5_admin_read` — chỉ GET, không ghi / publish: `chat_script` (endpoint công khai `_api/ask.php?script=1`, không cần đăng nhập); `pages` / `me` / `products` / `users` / `audit` / `files` / `stats` cần chủ máy tự cấp `V5_ADMIN_COOKIE` (cookie `lp_admin`) + `V5_ADMIN_CSRF` (token ở `data-csrf` của `<body>` trang `/_admin/`) qua biến môi trường — server **không tự đăng nhập**; thiếu cookie thì trả thông báo giới hạn rõ ràng.
  - **Không có** tool publish / deploy / commit / push / xoá (quy tắc CLAUDE.md: hỏi chủ máy từng lần). Server không đọc bất kỳ file khoá nào (chỉ `project.json` + chạy script của dự án).
  - **Test thực tế 09/12** (`node mcp/test-client.mjs`, exit 0): initialize OK → list tools 3/3 → `v5_status` báo đúng (Node 24.20.0 OK, Docker 29.10.1 OK, container `landing-demo-web-1` Exited 2 ngày, site chưa chạy, site con `cav-site`) → `v5_run check_content` exit 0 "Nội dung OK … 15 ảnh đều đọc được" → `v5_run backup` không confirm **bị chặn đúng** → `v5_admin_read pages` không cookie **báo giới hạn đúng** → `chat_script` báo "site chưa chạy" gọn. Không còn process nào chạy treo sau test.
  - **Cách chạy thử tay:** `node mcp/server.mjs` (stdio; Ctrl+C để thoát) hoặc test nhanh `node mcp/test-client.mjs`. MCP inspector: `npx @modelcontextprotocol/inspector node mcp/server.mjs` (cần Internet, chưa chạy trong lần này).
  - **Cách đăng ký vào Hermes (khi chủ máy duyệt):** copy `mcp/hermes-mcp.yaml.example` → `config\hermes\v5-landing-kit.yaml`, khai biến môi trường vào `config\hermes\projects.local.env` (mẫu trong file example). Lưu ý: `command: node` — nếu Hermes không thấy node trong PATH thì thay bằng đường dẫn đầy đủ `C:/Program Files/nodejs/node.exe`.
  - **Giới hạn đã gặp:** site local không chạy trong lúc test nên chưa gọi được API `_admin` thật (chỉ kiểm nhánh báo lỗi); `users` / `audit` cần vai trò admin; cav-site không có `project.json` ở gốc (cấu hình cứng trong `scripts/site.mjs` của chính nó — cổng 4490) nên `v5_status` chỉ liệt kê tên, không đọc config site con.
- 09/12/2026 21:58 (phiên @coder, `v5_status` qua MCP `v5-landing-kit`, chỉ đọc): Demo Studio / `landing-demo` / cổng 4500; Node 26.12.1 (node của môi trường Hermes, khác node 24.20 hệ thống); Docker 29.10.1 OK; container `landing-demo-web-1` Exited (0) 2 ngày → site `http://localhost:4500/` chưa chạy; site con: `cav-site`. Muốn site chạy cần chủ máy đồng ý `start`.
