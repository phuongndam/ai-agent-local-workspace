# Dự án của chủ máy: ghi chú vận hành cho team AI

Mỗi thư mục con là **ghi chú** về một dự án mà team Hermes làm việc cùng. Mã nguồn dự án nằm ở chỗ khác, mỗi dự án là một repo git riêng. Các ghi chú này được commit vào repo `ai-agent-local-workspace`, nên máy khác clone về là có ngay.

| Thư mục ghi chú | Mã nguồn (máy EP2C602) | Cách agent kết nối |
|---|---|---|
| [v5-landing-kit/](v5-landing-kit/README.md) | `E:\Website\v5-landing-kit` | CLI Node (`node scripts\site.mjs ...`) qua tool terminal. **Chưa có MCP.** |
| [social-cms-scheduler/](social-cms-scheduler/README.md) | `E:\Dev\CMS\social-cms-scheduler` | **MCP** `https://socialcms.v5si.com/api/mcp` (HTTP, token agent) |

Mỗi thư mục có:
- `README.md`: ghi chú vận hành do người viết (cách kết nối, quy tắc an toàn, xử lý lỗi).
- `hermes-notes.md`: phần Hermes tự đọc dự án và tóm tắt lại (agent tự cập nhật).

Các thư mục khác ở đây (`smoke-test/`, `content-plan/`, ...) là chỗ agent làm việc. Chúng **không** lên git (xem `.gitignore`).

## Dựng lại trên máy khác
1. Clone mã nguồn dự án về máy mới. Nếu đường dẫn khác `E:\...`, sửa bảng trên và phần "Đường dẫn" trong README của từng dự án.
2. Điền `config\hermes\projects.local.env` từ `config\hermes\projects.env.example`. Mỗi máy dùng token agent riêng, không dùng chung.
3. Chạy `powershell -ExecutionPolicy Bypass -File install\07-link-projects.ps1`, rồi khởi động lại team.
