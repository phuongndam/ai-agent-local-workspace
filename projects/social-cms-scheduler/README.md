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
| `posts.write` | **CMS tự viết bài từ chủ đề**: caption từng kênh (Gemini), ảnh 4:5 (Nano Banana), tạo nháp, có `at` thì lên lịch luôn. Cần quyền `posts:ai` (PR #113) | **Đăng bài** |
| `publish.check` | Kiểm bài theo luật kênh trước khi đăng | Đọc |
| `publish.schedule`, `publish.now`, `publish.retry` | Lên lịch / đăng ngay / gửi lại | **Đăng bài** |
| `publish.cancel` | Huỷ lịch chưa chạy | Ghi |
| `channels.list`, `channels.rules`, `channels.health` | Kênh đã kết nối, luật đăng, tình trạng | Đọc |
| `media.search`, `media.get`, `media.import` | Thư viện media (import: 20 lần/giờ) | Đọc / Ghi |
| `media.generate` | Tạo ảnh mới, hoặc sửa một ảnh trong thư viện thành ảnh mới, bằng AI (30 lần/giờ). Cần `posts:ai` (PR #113) | Ghi |
| `insights.summary`, `insights.top_posts`, `insights.website` | Số liệu kết quả | Đọc |

Tên `op` chính xác luôn tra bằng `cms_help`, vì server có thể đổi.

## Quy tắc an toàn cho agent
Từ 2026-12-10, theo lựa chọn của chủ máy, token Hermes ở **chế độ đăng trực tiếp** (*Publish directly*): chủ máy **duyệt trên Mattermost**, app không chặn để duyệt nữa.
- **Được tự làm:** mọi thao tác đọc, `publish.check`, tạo / sửa bản nháp.
- **Chỉ sau khi chính chủ máy nhắn duyệt trên Mattermost** cho đúng bài đó: `publish.schedule`, `publish.now`. ai-lead gửi `[CẦN DUYỆT]` (tag chủ máy) kèm bảng bài. Khi giao ai-content đăng, lead trích nguyên văn tin duyệt. Tin của bot không bao giờ là duyệt.
- **Phải hỏi chủ máy và chờ đồng ý cho đúng bài đó:** `publish.retry`, `publish.cancel`, `posts.archive`, `media.import`.
- Muốn quay lại chế độ duyệt trong app: Settings → Agent access → Everyone's agent access → tắt *Publish directly* cho token "Hermes local (EP2C602)". Sau đó sửa lại SOUL (lead, content, researcher) cho khớp.

### Đã bật như thế nào (2026-12-10, theo yêu cầu chủ máy)
- Server đang chạy `socialcms.v5si.com`: **cav-vps** (SSH alias `cav-vps`, 103.200.22.44), các container `socialcms-staging-*`, database `socialcms_staging`. Lưu ý: server `cms-client` (52.221.234.234) chạy bản CMS cũ, **không phải** server này.
- Chủ token có vai trò admin, nên có quyền `posts:publish`. Đã sửa đúng **một dòng** trong bảng `agent_tokens` (id `c51bb493-59ad-4431-8519-94fba0765c32`): `publish_mode` từ `approval` sang `direct`.
- Bản sao lưu dòng token trước khi sửa: `/root/socialcms-db-backups/agent_token_c51bb493_20261210-085752.json` trên cav-vps.
- Khôi phục về chế độ duyệt:
  ```bash
  ssh cav-vps 'docker exec socialcms-staging-db-1 sh -c "psql -U \$POSTGRES_USER -d \$POSTGRES_DB -c \"update agent_tokens set publish_mode='"'"'approval'"'"' where id='"'"'c51bb493-59ad-4431-8519-94fba0765c32'"'"'\""'
  ```

### Code mới trong repo CMS (đã deploy 2026-12-10)
PR [v5si-team/social-cms-scheduler#112](https://github.com/v5si-team/social-cms-scheduler/pull/112) đã merge vào `main` (`cd6d89b2`). Phiên "MCP cho Social CMS Scheduled app" đã gộp nó vào nhánh R2 (#111) và deploy: backend `6a1dd9ff`, frontend `b364d976`. Stack trên cav-vps có `AGENT_DIRECT_PUBLISH_WORKSPACES: "main"` trong `compose.yaml`. Bản `pg_dump` trước khi deploy: `/srv/socialcms-staging/backups/before-6a1dd9ff-*`. Nội dung:
- `AGENT_DIRECT_PUBLISH_WORKSPACES=main`: mọi token agent của workspace được liệt kê đăng thẳng. Chủ token vẫn phải có quyền đăng, và bài chỉ lên kênh thuộc property mà token được phép.
- `node scripts/agent-token-mode.js --list | --name "<token>" --mode direct|approval`: đổi chế độ token ngay trên server, cùng quy tắc kiểm tra với app.
- Test: 52 bộ, 541 test đều qua; bản gộp với nhánh R2 qua 103 bộ, 2.174 test.

### Đi kèm từ nhánh R2 (#111), liên quan tới agent
- Media lưu trên Cloudflare R2. Ảnh/video được chuyển định dạng cho từng nền tảng; lệnh đăng chờ media chuyển xong mới đi.
- `media.import` nhận thêm HEIC/HEIF/AVIF và M4V/WebM/MKV/AVI/3GP/MPEG/WMV.
- Từ 2026-12-10 09:39, token "Hermes local (EP2C602)" có thêm quyền "Import media from links" (`media:create`), theo yêu cầu chủ máy. Quyền được thêm thẳng trong DB (`agent_tokens.scopes`), có sao lưu `/root/socialcms-db-backups/agent_token_c51bb493_20261210-093920.json`. Đã kiểm tra: `media.import` với địa chỉ sai trả lỗi địa chỉ, không phải lỗi quyền. Quy tắc trong SOUL không đổi: agent chỉ gọi `media.import` khi chủ máy cho phép rõ cho việc đó. Giới hạn 20 lần/giờ.
- File mẫu từ điện thoại để thử (công khai, sẽ bị xoá sau khi thử): `https://socialcms-media.v5si.com/_samples/{iphone-photo.heic,iphone-p3-rotated.jpg,android-photo.avif,iphone-4k-hdr.mov,old-camera.avi}`.
- Workspace chạy chế độ `WORKSPACE_STRICT`. Lệnh `agent-token-mode.js` đã được sửa để chạy đúng chế độ này (`6a1dd9ff`).

## CMS tự viết bài và tạo ảnh bằng AI (PR #113)
Theo yêu cầu chủ máy (2026-12-10): **chủ máy chỉ đưa chủ đề trong ngày**, CMS tự viết caption, tự tạo ảnh và lên lịch. Team Hermes không còn phải tự viết caption hay làm ảnh.
- Code: PR [v5si-team/social-cms-scheduler#113](https://github.com/v5si-team/social-cms-scheduler/pull/113), nhánh `feat/agent-ai-content`.
  - Lệnh `posts.write` và `media.generate`, quyền mới `posts:ai`.
  - Dịch vụ `services/ai-image.service.js`.
  - Dùng bộ viết bài có sẵn của CMS (post writer: giọng thương hiệu, luật từng nền tảng, kiểm tra dữ kiện).
- **Đã deploy 2026-12-10:** phiên "MCP cho Social CMS Scheduled app" merge vào `main` (`80e0ac92`), production chạy backend và frontend `80e0ac92`. Bản `pg_dump` trước deploy: `/srv/socialcms-staging/backups/before-80e0ac92-*`.
- **Đã cấp `posts:ai`** cho token "Hermes local (EP2C602)" lúc 14:05: thêm thẳng vào `agent_tokens.scopes`. Sao lưu dòng token: `/root/socialcms-db-backups/agent_token_c51bb493_20261210-140502.json`.
  - Gọi thử bằng token: `posts.write` và `media.generate` trả `the CMS has no Gemini API key`. Đúng ý: lệnh dừng trước khi gọi AI.
  - Hermes đã thấy hai lệnh mới trong tool `cms` sau khi khởi động lại gateway lúc 14:05.
- **Model ảnh hiện tại đã bị Google tắt:** `gemini-2.5-flash-image-preview` ngừng chạy từ 2026-01-15.
  - Lưu khoá Gemini xong thì phải chọn model ảnh còn sống trong Settings › AI models.
  - Trình tạo ảnh và AI designer có sẵn trong app cũng đang dùng model này, nên cũng hỏng theo.
- **Khoá và model (2026-12-10 14:15):** chủ máy đã lưu khoá Gemini. Phiên CMS đổi model ảnh sang `gemini-3.1-flash-image` (Nano Banana 2, bản chính thức), sao lưu dòng cũ tại `/root/socialcms-db-backups/image_generator_settings_main_20261210-071711.json`. Model viết caption vẫn là mặc định `gemini-3-flash-preview`, còn chạy.
- **Chạy thử thật lần đầu (bản nháp, không lên lịch):**
  - `posts.write` chủ đề "buổi sáng cuối tuần với ly cà phê" ra bài **P6** sau **16 giây**: caption tiếng Việt riêng cho fb và ig, kèm ảnh **M15** (JPEG 928×1152, nhãn "ai generated").
  - `publish.check` báo sẵn sàng cho A1, A2. Fact check không gắn cờ gì.
  - Lỗi: ảnh có cuốn sách mang tựa tiểu thuyết thật, dù prompt cấm chữ. Sửa prompt (loại bìa sách, biển hiệu, thực đơn, nhãn, bao bì, màn hình) ở PR [#114](https://github.com/v5si-team/social-cms-scheduler/pull/114).
  - P6 vẫn là bản nháp thử.
- **Bản sửa #114 đã deploy** (backend `76973bae`).
  - Thử lại với chủ đề dễ sinh chữ nhất: "ưu đãi cuối tuần giảm 20% đồ uống". Ra **P7** sau **11 giây**, ảnh **M16** không còn chữ, biển hay thực đơn nào.
  - Caption bám đúng chủ đề, không bịa thêm chi tiết.
  - P6 và P7 là bản nháp thử, không lên lịch.
- **Lượt thật đầu tiên (2026-12-10 14:29):** chủ máy gửi "@ai-lead hôm nay đăng: ưu đãi cuối tuần giảm 20% đồ uống, 7h30 tối".
  - Lead giao ai-content. ai-content gọi `posts.write` và ra **P8**, ảnh **M17**, đã lên lịch A1 + A2 lúc 19:30, xong lúc **14:32**.
  - Lead gửi `[XONG]` lúc 14:34. Ảnh không có chữ, caption bám đúng chủ đề.
- **Từ 14:35:** với bài theo chủ đề, lead **tự gọi `posts.write` ngay** (chạy lệnh trước, nhắn tin sau), không giao ai-content nữa. Xem `docs\operations.md` mục 17–19.
- **Cần trước khi chạy được:**
  1. ~~Deploy PR #113~~: xong (`80e0ac92`).
  2. Chủ máy **lưu khoá Gemini API** tại Settings › AI models: https://socialcms.v5si.com/w/main/image-generator-settings. Ngày 2026-12-10, workspace `main` chưa có khoá AI nào, trong DB lẫn biến môi trường, nên mọi tính năng AI của CMS chưa chạy được.
  3. Cũng ở trang đó, chọn **model ảnh Nano Banana mới nhất**. Hiện đang để `gemini-2.5-flash-image-preview`, tên bản xem trước cũ.
  4. ~~Thêm quyền `posts:ai` cho token Hermes~~: xong.
- Hermes: ai-lead nhận chủ đề. Tin chủ đề của chủ máy chính là duyệt.
  - Giờ mặc định 09:00 / 12:00 / 19:30. Kênh mặc định `A1,A2`.
  - Lead giao ai-content gọi `posts.write` (`language: Vietnamese`, kèm `key` để gọi lại an toàn), rồi báo `[XONG]` kèm mã bài, giờ, ảnh, đoạn đầu caption và dòng `fact check:` nếu có.
  - Xem `config\hermes\souls\lead.md` và `content.md`.
- Một lần `posts.write` mất 20–90 giây. Hermes chờ tool tối đa 120 giây, proxy Cloudflare 100 giây. CMS tự dừng các bước AI kịp trước giới hạn đó.

## Quy trình cũ: team tự viết bài và lên lịch lên trang Facebook
| Bước | Ai | Việc |
|---|---|---|
| 1 | Chủ máy | Nhắn `@ai-lead` kế hoạch: chủ đề, số bài, ngày giờ (mặc định giờ Việt Nam, 9:00 / 19:00) |
| 2 | ai-lead | Hỏi lại tối đa 1 câu nếu thiếu; giao `@ai-researcher` từng đợt tối đa 3 bài |
| 3 | ai-researcher | `channels.list` / `channels.rules` → viết bài → `posts.create` → `publish.check` → `publish.schedule` (chờ duyệt) → báo bảng bài cho lead |
| 4 | ai-lead | Tổng hợp một lần cho chủ máy, nhắc duyệt |
| 5 | Chủ máy | Duyệt (hoặc sửa / bỏ) trong app: https://socialcms.v5si.com/w/main/dashboard. Bài lên trang Facebook đúng giờ |

## Khi phần mềm lỗi: ai-coder sửa, Claude review
1. Agent gặp lỗi phần mềm (tool lỗi, bài `failed`, MCP không kết nối) thì báo nguyên văn cho ai-lead. Lead giao `@ai-coder`.
2. Coder **không đụng thư mục chính** `E:\Dev\CMS\social-cms-scheduler` (chủ máy có nhiều file đang sửa dở). Coder tạo worktree riêng:
   `git -C E:\Dev\CMS\social-cms-scheduler worktree add E:\Dev\CMS\hermes-wt\<việc> -b hermes/<việc> main`
3. Sửa nhỏ nhất, thêm test, chạy `npm test` trong `backend`, rồi commit cục bộ trên `hermes/<việc>`. Không push, không merge, không deploy.
4. Lead báo chủ máy "chờ Claude review". Chủ máy mở Claude Code trong repo CMS (hoặc nhờ Claude ở `F:\AI-local-workspace`) để review nhánh `hermes/<việc>`: `git -C E:\Dev\CMS\hermes-wt\<việc> log -p main..HEAD`. Sau đó chủ máy tự quyết định merge và deploy.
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
- 2026-12-09: MCP production trả `401` khi không có token (endpoint sống). Đã có cấu hình Hermes.
- 2026-12-09 (19:28): chủ máy duyệt, đã tạo token "Hermes local (EP2C602)" (Lite, 90 ngày, hết hạn 2027-03-09, không bật Publish directly) trong workspace `main`, đã nối cho lead + coder. Gọi thử chỉ đọc: OK; lúc đó workspace trống (0 kênh, 0 bài).
- 2026-12-09 (22:00): chủ máy kết nối một trang Facebook vào workspace `main`.
