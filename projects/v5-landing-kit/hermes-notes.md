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