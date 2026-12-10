# V5 Landing Kit: ghi chú vận hành cho team AI

Bộ khung tạo nhanh website theo brand công ty của chủ máy. Website tĩnh Astro, cộng trang quản trị PHP 8.2 / SQLite (`/_admin/`) chạy trong Docker.

## Đường dẫn
| | |
|---|---|
| Bộ khung | `E:\Website\v5-landing-kit`. Cấu hình site ở `project.json` (slug `landing-demo`, cổng 4500, mail 4501). |
| Các site con | `E:\Website\v5-landing-kit\projects\<slug>\`, mỗi site có `project.json`, cổng, Docker và dữ liệu riêng. Hiện có `projects\cav-site` (cavarchitecture.com, cổng 4490 / mail 4491). |
| Brand | `brands\<id>\brand.config.ts`. Chọn lúc build bằng biến `LP_BRAND`; mặc định `site` → `dist\`. |
| Đọc trước | `CLAUDE.md` (quy tắc + những gì mới làm), `README.md`, `docs\README-DU-AN.md`, `docs\BAN-GIAO-CAV-VAO-BO-KHUNG.md`. Với cav-site: `projects\cav-site\CLAUDE.md`, `docs\PLAN-MULTI-BRAND.md`. |
| Cần có | Node ≥ 22 (máy này: 24.20), Docker Desktop đang chạy. `node_modules` và `dist\` đã có sẵn. |

## Agent điều khiển dự án bằng gì
**MCP `v5-landing-kit`** (từ 2026-12-09, chỉ gắn cho **coder**): server stdio `mcp\server.mjs` trong repo V5, do Hermes viết. Đăng ký bằng `install\07-link-projects.ps1` (`V5_ROOT`, `V5_PROFILES` trong `config\hermes\projects.local.env`; cần `npm ci` trong repo V5 trước).
- `v5_status`: chỉ đọc (project.json, Node, Docker, site local, site con).
- `v5_run`: chạy lệnh trong danh sách cho phép, argv cố định, không có shell tự do. `check_content` là lệnh đọc; `start` / `stop` / `backup` / `pack` là lệnh ghi, bắt buộc `confirm: true`. Cờ này do agent tự đặt, nên quy tắc trong SOUL của coder là lớp bảo vệ thật: chỉ đặt khi chủ máy đã đồng ý.
- `v5_admin_read`: đọc API `_admin` bằng GET. Phần cần đăng nhập dùng cookie phiên và CSRF do chủ máy tự cấp (`V5_ADMIN_COOKIE`, `V5_ADMIN_CSRF`); hiện **chưa cấp**.

Không qua MCP thì agent vẫn dùng được **CLI Node** qua tool terminal, với thư mục làm việc là gốc của site cần thao tác (bộ khung hoặc `projects\cav-site`):

| Lệnh | Việc | Loại |
|---|---|---|
| `node scripts\check-content.mjs` | Kiểm tra nội dung | Đọc |
| `node scripts\site.mjs start --no-open` | Build Astro, bật Docker (site + mailpit trên 127.0.0.1), publish lại các trang | Ghi (local) |
| `node scripts\smoke.mjs` | 26 bài kiểm tra bằng Playwright (cần site đang chạy; tự tạo rồi xoá trang/bài thử) | Ghi tạm (local) |
| `node scripts\site.mjs backup` | Sao lưu SQLite vào `du-lieu\sao-luu\` | Ghi (local) |
| `node scripts\site.mjs stop` | Sao lưu rồi tắt Docker | Ghi (local) |
| `node scripts\site.mjs pack` | Build và đóng gói `release\<tên>\public_html`. Không tự upload. | Ghi (local) |
| `node scripts\new-project.mjs --name ... --domain ... --yes` | Tạo site mới từ bộ khung (chạy `npm ci`, `git init`) | Ghi |
| `node scripts\site.mjs password` | Đổi mật khẩu admin (hỏi tương tác) | **Không cho agent chạy** |

Trang quản trị `/_admin/` có API HTTP (`/_admin/api.php`, `/_admin/manage.php?a=...`), nhưng cần đăng nhập session + header `X-CSRF-Token`. Agent không tự gõ mật khẩu. Vào `_admin` theo một trong hai cách:
- **ai-operator** tự đăng nhập bằng tài khoản test qua `scripts\agent-login.ps1 -Site v5` (hoặc `cav`), khi chủ máy đã điền `V5_*` / `CAV_*` trong `config\hermes\test-logins.local.env`. Site chạy local nên operator được tự test mọi thao tác, nhưng phải sao lưu (`node scripts\site.mjs backup`) trước khi sửa hay xoá dữ liệu có sẵn.
- Chủ máy đăng nhập sẵn trong Chrome của agent (`scripts\start-chrome-agent.bat`), rồi agent dùng lại phiên đó.

## Quy tắc (theo `CLAUDE.md` của dự án)
- Trao đổi bằng tiếng Việt, ngắn gọn.
- **Hỏi chủ máy trước khi:** deploy / upload hosting, commit / push git, cài phần mềm, xoá file ngoài thư mục dự án.
- **Không đọc / in / chép khoá bí mật:** `.local\`, `site-config*.php`, `*-r2.php`, `*-smtp.php`, `TAI-KHOAN-ADMIN.txt`, `release\...\_data\config.php`.
- Không bịa số liệu (khách hàng, dự án, đánh giá) trong nội dung mẫu.
- Sao lưu (`site.mjs backup`) trước khi khôi phục hoặc xoá dữ liệu local.
- Sửa xong thì kiểm tra bằng `site.mjs start --no-open` rồi `smoke.mjs` (phải đạt 26/26).

## Việc nên làm tiếp (đề xuất)
- Commit thư mục `mcp\` và thay đổi `package.json` trong repo V5 (chủ máy quyết định), để máy khác clone về là có MCP.
- Nếu cần agent sửa nội dung web: thêm tool ghi (tạo nháp trang/bài) có bước duyệt, giống Social CMS.

## Nhật ký
- 2026-12-09: Đọc mã nguồn. Không thấy MCP/CLI dành cho agent; chỉ có các script Node ở trên. Đã giao Hermes đọc hiểu dự án và ghi tóm tắt vào `hermes-notes.md`.
- 2026-12-09 (tối): chủ máy giao Hermes viết MCP server. Subagent của lead đã tạo `mcp\server.mjs` (stdio, 3 tool `v5_status`, `v5_run`, `v5_admin_read`), `mcp\test-client.mjs`, `mcp\hermes-mcp.yaml.example`, và thêm `@modelcontextprotocol/sdk` vào `package.json`. Các file này **chưa commit** trong repo V5.
- 2026-12-09 (22:00): chủ máy duyệt, đã đăng ký MCP `v5-landing-kit` cho coder. Hermes kết nối được (3 tool; server không hỗ trợ `server/discover` nên Hermes tự chuyển sang `initialize` kiểu cũ, chạy bình thường).
