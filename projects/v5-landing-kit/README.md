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
**Chưa có MCP server.** Đã kiểm tra mã nguồn, mọi nhánh git và `node_modules` (2026-12-09). Agent dùng **CLI Node** qua tool terminal, với thư mục làm việc là gốc của site cần thao tác (bộ khung hoặc `projects\cav-site`):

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

Trang quản trị `/_admin/` có API HTTP (`/_admin/api.php`, `/_admin/manage.php?a=...`), nhưng cần đăng nhập session + header `X-CSRF-Token`. Agent **không** đăng nhập thay chủ máy. Thao tác trong `_admin` là việc của chủ máy, hoặc của agent Nghiên cứu web khi chủ máy đã đăng nhập sẵn trong Chrome của agent (`scripts\start-chrome-agent.bat`).

## Quy tắc (theo `CLAUDE.md` của dự án)
- Trao đổi bằng tiếng Việt, ngắn gọn.
- **Hỏi chủ máy trước khi:** deploy / upload hosting, commit / push git, cài phần mềm, xoá file ngoài thư mục dự án.
- **Không đọc / in / chép khoá bí mật:** `.local\`, `site-config*.php`, `*-r2.php`, `*-smtp.php`, `TAI-KHOAN-ADMIN.txt`, `release\...\_data\config.php`.
- Không bịa số liệu (khách hàng, dự án, đánh giá) trong nội dung mẫu.
- Sao lưu (`site.mjs backup`) trước khi khôi phục hoặc xoá dữ liệu local.
- Sửa xong thì kiểm tra bằng `site.mjs start --no-open` rồi `smoke.mjs` (phải đạt 26/26).

## Việc nên làm tiếp (đề xuất)
Viết một MCP server nhỏ (stdio, Node) bọc `site.mjs` và API `_admin` (đọc trang/bài, tạo nháp, publish có duyệt). Khi đó Hermes, Claude và OpenCode dùng chung được như Social CMS. Đăng ký vào Hermes giống `config\hermes\mcp-social-cms.yaml`.

## Nhật ký
- 2026-12-09: Đọc mã nguồn. Không thấy MCP/CLI dành cho agent; chỉ có các script Node ở trên. Đã giao Hermes đọc hiểu dự án và ghi tóm tắt vào `hermes-notes.md`.
- 2026-12-09 (tối): chủ máy giao Hermes viết MCP server. Subagent của lead đã tạo `mcp\server.mjs` (stdio, 3 tool `v5_status`, `v5_run`, `v5_admin_read`), `mcp\test-client.mjs`, `mcp\hermes-mcp.yaml.example`, và thêm `@modelcontextprotocol/sdk` vào `package.json`. Các file này **chưa commit** trong repo V5 và **chưa đăng ký** vào Hermes, chờ chủ máy duyệt.
