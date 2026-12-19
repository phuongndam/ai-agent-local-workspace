# Vận hành và theo dõi team AI

## Kiểm tra nhanh mỗi ngày
```powershell
scripts\team-health.bat        # mặc định 24 giờ qua; team-health.bat 6 = 6 giờ qua
```
Báo cáo gồm:
- **State**: llama-server có chạy không, gateway, bot nào đã kết nối Mattermost.
- **Agent sessions**: mỗi phiên làm việc gồm giờ bắt đầu, agent, nguồn (`mattermost`, `kanban`, `sub` = subagent, `oneshot`), số phút, số lần gọi model (`calls`), số lần dùng tool, token sinh ra, tỉ lệ "suy nghĩ ẩn" (`reasoning`).
  - Dòng `!! ... two agents started ... within the same 2 minutes` báo hai agent nhận cùng một tin, khả năng cao là làm trùng việc.
- **Hermes errors / warnings**: lỗi và cảnh báo, gom theo loại, kèm số lần xuất hiện.
- **llama-server**: số token đọc/sinh, tốc độ, số lần phải đọc lại hơn 15K token (cache miss).

Các chỗ khác cần xem khi có vấn đề:
| Xem gì | Ở đâu |
|---|---|
| Agent đang làm gì | Thread trên Mattermost: bot sửa liên tục tin "⏳ Working — N min — iteration …" |
| Log chi tiết | `runtime\hermes\logs\agent.log`, `gateway.log`, `errors.log` |
| Log model | `logs\llama-server-<giờ>.log` (`prompt eval time` = đọc prompt, `eval time` = sinh chữ) |
| Bảng việc kanban | `scripts\status-team.bat` |

## Những điểm bất cập đã tìm ra và cách sửa (2026-12-09)
Số đo lấy từ buổi chạy thật đầu tiên trên Mattermost: lead + coder đọc 2 dự án, viết MCP cho V5 Landing Kit, gọi thử MCP Social CMS.

| # | Bất cập | Bằng chứng | Đã sửa |
|---|---|---|---|
| 1 | **Lead trả lời mọi tin trong kênh**, kể cả tin gửi `@ai-coder` hay gửi đồng nghiệp | Tin `@ai-coder …` làm cả lead lẫn coder cùng chạy (2 phiên bắt đầu cùng giây, cùng sửa một file). Tin `@canhphan .` cũng làm lead trả lời. | Lead cũng phải được `@ai-lead` (hoặc DM) mới làm. Tuỳ chọn `LEAD_FREE_RESPONSE` trong `mattermost.local.env`, mặc định `false`. |
| 2 | **Bot nhắc tên nhau qua lại** chỉ để xác nhận ("khớp", "Rõ", "Em standby") | Mỗi tin có `@bot` mở một lượt làm việc 1–3 phút trên GPU duy nhất. Lead ghi công "@ai-coder đã viết xong" làm coder mở lượt mới chỉ để đối chiếu. | SOUL cả 4 agent: chỉ dùng `@` khi giao việc; nhắc tên thì không có `@`; không trả lời chỉ để xác nhận; báo xong **một lần**. |
| 3 | **Ghi công sai**: chủ máy bảo "giao ai-coder", lead lại tự làm bằng `delegate_task` rồi báo "ai-coder đã viết xong" | Phiên `sub` (subagent của lead) 26 phút viết `mcp/server.mjs` | SOUL lead: chủ máy chỉ định agent nào thì giao đúng agent đó (`@ai-coder` trong thread hoặc kanban); subagent không phải ai-coder; báo đúng ai làm. |
| 4 | Hermes gửi mức suy nghĩ `medium`, model không nhận | Lỗi `HTTP 400 reasoning_effort "medium" is not supported` ở đầu mỗi phiên, rồi Hermes gửi lại | `agent.reasoning_effort = high` (trong `install\05-setup-agents.ps1`) |
| 5 | Sinh tiêu đề phiên tốn thêm một lượt gọi model | `title_generation timed out after 30s` khi GPU đang bận | `auxiliary.title_generation.model_upgrade_enabled = false` (giữ tiêu đề tạo ngay, không gọi model) |
| 6 | `connect_timeout` trong cấu hình MCP HTTP đã lỗi thời | Cảnh báo `connect_timeout is deprecated` | Bỏ khỏi `config\hermes\mcp-social-cms.yaml` |
| 7 | **Lần giao việc thứ hai bị nuốt mất.** Bộ chống lặp (`gateway.bot_loop_guard`) tính theo cả kênh. Tin của chủ máy chỉ reset bộ đếm cho bot được @mention. Vì vậy khi coder vừa báo cho lead, lần lead giao tiếp cho coder trong vòng 10 phút bị coi là "trả lời câu trả lời" và bị bỏ | Lúc 21:10, lead giao `@ai-coder` nhưng coder im. Log riêng của coder: `Bot loop guard ended a bot exchange ... (reply_to_reply from <lead>)` | `bot_replies_expect_reply: true`, `max_hops: 6` cho cả 4 profile. Vòng lặp vẫn bị chặn bởi `max_hops`, `max_events` và quy tắc trong SOUL. `team-health.bat` giờ đọc log của cả 4 profile và đếm các tin bị bộ chống lặp bỏ. |

| 8 | **Script cài đặt làm hỏng `config.yaml`.** PowerShell 5.1 đọc file không kèm `-Encoding` theo mã ANSI (1252), nên ký tự không phải ASCII bị đọc sai rồi ghi lại thành UTF-8 hỏng. Lỗi chỉ xảy ra khi `07-link-projects.ps1` phải ghi lại cả file (profile đã có `mcp_servers`) | Lúc 21:53, coder báo `formatting error ... #x008f`; Hermes giữ cấu hình cũ trong bộ nhớ | Đã khôi phục file (đổi ngược 1252 → UTF-8, kiểm bằng `hermes config check`; bản hỏng lưu ở `config.yaml.broken-20261209`). Mọi `Get-Content` trong `install\05/06/07` giờ có `-Encoding UTF8`. Đã thử lại trên researcher: chỉ thêm đúng 207 byte, không lỗi. |
| 9 | Agent tạo `hermes-notes.md` **trong repo dự án** (`E:\Website\v5-landing-kit\`) thay vì thư mục ghi chú | Tin giao việc chỉ ghi "`hermes-notes.md` hai dự án", không có đường dẫn | Đã chuyển nội dung về `projects\v5-landing-kit\hermes-notes.md` và xoá file lạc. SOUL của lead, coder, researcher có quy tắc ghi chú **luôn** ở `F:\AI-local-workspace\projects\<tên>\`. |

| 10 | Team thiếu vai trò cho việc marketing / sales; Claude giao việc trên Mattermost bằng chính tài khoản của chủ máy | Chủ máy yêu cầu (2026-12-09 tối) | Thêm `ai-content` (Marketing) và `ai-sales` (Sales). Sơ đồ: Điều hành / Marketing / Sales / IT. Giao việc **tuần tự có bàn giao** qua ai-lead. `max_hops` nâng lên 12 cho chuỗi bàn giao dài. Claude **không còn nhắn bằng tài khoản chủ máy**: điều phối thuộc về ai-lead. |
| 11 | Chủ máy bị tag ở mọi tin, và có thể bị agent "nhận nhầm việc" khi nói chuyện với người thật trong kênh | Chủ máy yêu cầu | Chỉ ai-lead tag chủ máy, với `[PLANNING]` / `[XONG]` / `[VẤN ĐỀ]`. Mọi agent chỉ nhận việc khi được @tag (gateway chặn sẵn, SOUL nhắc lại). Username của chủ máy không nằm trong repo: SOUL dùng `{{OWNER_MENTION}}`, `05-setup-agents.ps1` điền từ `OWNER_USERNAME` trong `mattermost.local.env`. |

| 12 | **Tốc độ sinh chữ tụt từ ~22 xuống 0,2–1 token/giây** trong vài phút rồi tự hồi phục | Log llama 23:15, task 79995: context 81K, gen 22 → 0,2–1 tok/s trong ~2,5 phút. Các lượt ngay sau, context 81–84K, lại chạy ~21 tok/s → **không phải do context dài**. Lúc đó operator đang upload video qua Chrome. llama chạy `-t 20` = toàn bộ 20 lõi vật lý, nên chương trình khác chỉ cần chiếm vài lõi là luồng của llama bị kẹt. VRAM gần đầy (15,4/16 GB; dwm 0,5 GB, Chrome, Parsec cũng dùng GPU). | llama-server chạy ở ưu tiên **AboveNormal** (`scripts\llama.ps1` tự đặt khi model sẵn sàng). Hermes nén context ở **64K token** (`compression.threshold_tokens = 65536`) thay vì ~147K. Còn nên đo thêm `-t 18` khi team rảnh. |

| 13 | **Task kanban làm xong nhưng bị tính là crash** và phải chạy lại | Operator upload xong cả 4 file (run 3, 29 phút) nhưng kết thúc bằng câu trả lời chữ, không gọi `kanban_complete`. Dispatcher ghi `protocol_violation` và chạy lại run 4 (thêm 11 phút) chỉ để kiểm tra | SOUL của 5 agent làm việc: task kanban **luôn** kết thúc bằng `kanban_complete` (hoặc `kanban_block` nếu kẹt). Kiểm tra: `hermes kanban show <task>` → mục Runs. |

| 14 | **Agent cần chủ máy quyết định mà không tag chủ máy**, nên chủ máy không nhận được thông báo | Lúc 23:47, lead viết "chờ anh duyệt" nhưng không tag: thread bắt đầu trước khi đổi SOUL, và Hermes giữ prompt hệ thống cũ suốt phiên | Plugin **`owner-ping`** (`config\hermes\plugins\owner-ping`, hook `transform_llm_output`) tự chèn tag chủ máy vào mọi câu trả lời trên Mattermost có `[PLANNING]` / `[XONG]` / `[VẤN ĐỀ]` / `[CẦN DUYỆT]` hoặc câu kiểu "chờ / cần anh duyệt, quyết, xác nhận". Có hiệu lực cả với phiên cũ. Plugin được cài vào **từng profile** (mỗi profile tìm plugin trong thư mục riêng) bởi `05-setup-agents.ps1`. |
| 15 | Chủ máy nhắn "duyệt" trên Mattermost nhưng bài vẫn kẹt "chờ duyệt" trong app | Token ở chế độ duyệt: chỉ người bấm duyệt trong app CMS mới cho bài đăng đi | Theo lựa chọn của chủ máy: token Hermes chuyển sang `direct`. Đã sửa thẳng trong DB trên cav-vps (2026-12-10 08:57, có sao lưu; xem `projects\social-cms-scheduler\README.md`). Chủ máy duyệt trên Mattermost; quy tắc trong SOUL lead / content / researcher bắt agent chờ tin duyệt của chính chủ máy. Code CMS mới (chính sách theo workspace + CLI) nằm trên nhánh `feat/agent-direct-publish-policy`, chưa deploy. |
| 16 | Máy khởi động lại lúc 00:02 làm tắt model, gateway và việc đang dở | Log gateway dừng ngang lúc lead đang xử lý tin duyệt | Bật lại bằng `scripts\start-team.bat`. Đề xuất: tự chạy `start-team.bat` khi đăng nhập Windows (Task Scheduler). Nguyên nhân máy sập: xem mục "Màn hình xanh" bên dưới. |
| 17 | **Chủ máy chỉ muốn đưa chủ đề**, nhưng team phải tự viết caption, tự làm ảnh rồi upload | Chủ máy yêu cầu 2026-12-10 | CMS có lệnh `posts.write`, nhận chủ đề rồi tự viết caption từng kênh (Gemini), tự tạo ảnh 4:5 (Nano Banana 2) và lên lịch. Code ở PR #113 và #114 của repo CMS, chi tiết trong `projects\social-cms-scheduler\README.md`. Lượt thật đầu tiên lúc 14:29: tin chủ đề → bài P8 đã lên lịch 19:30 sau **3 phút** → lead gửi `[XONG]` lúc 14:34. |
| 18 | Lượt đó vẫn chậm hơn cần thiết: lead giao ai-content, ai-content mới gọi lệnh | Lead chạy `date` trong terminal, viết tin giao việc, rồi ai-content (mức suy nghĩ cao) mất một lượt nữa | Theo yêu cầu chủ máy ("ưu tiên chạy lệnh trước"), với bài theo chủ đề **lead tự gọi `posts.write` ngay**: không giao việc, không gửi `[PLANNING]`. Gọi xong mọi chủ đề mới gửi **một** tin `[XONG]`. Lấy giờ hiện tại bằng `cms op=overview.get`. |
| 19 | Plugin owner-ping tag chủ máy ở **tin giao việc** và tag hai lần ở `[XONG]` | Tin "không cần `[PLANNING]`. @ai-content …" bị chèn tag chủ máy. Lead tự viết sai thành `@[tên]` nên plugin chèn thêm một tag | Nhãn báo cáo chỉ được tính khi đứng **đầu dòng**. Tin có `@ai-…` (giao việc cho bot) không bị tag theo các câu kiểu "cần chủ máy". Dạng `@[tên]` được sửa thành tag đúng. Đã thử 16 mẫu tin. Plugin được chép vào cả 6 profile, gateway khởi động lại lúc 14:35. |
| 20 | Agent **không tự đăng nhập và phải hỏi cả khi test** app chạy trên máy | Chủ máy hỏi vì sao AI local lại có quy tắc này, rồi chọn nới quy tắc (2026-12-10) | (A) Trang tài khoản thật: chủ máy đăng nhập một lần trong Chrome của agent, agent dùng lại phiên đó. (B) Tài khoản test: `scripts\agent-login.ps1 -Site <tên>` tự điền vào Chrome của agent từ `config\hermes\test-logins.local.env`, nên mật khẩu không vào ngữ cảnh hay log của agent. Script chỉ điền **đúng trang đăng nhập** đã khai (cùng địa chỉ và đường dẫn, form có đúng một ô mật khẩu), luôn mở tab mới, và từ chối http trên máy khác. Đã thử 9 tình huống trên trang giả local: đăng nhập được, giữ đúng ký tự đặc biệt và tiếng Việt, từ chối trang chuyển hướng sang địa chỉ khác, từ chối trang đổi mật khẩu, không đụng tab cài đặt có ô mật khẩu. (C) Trên localhost, ai-operator tự làm mọi thao tác test, sao lưu trước khi sửa hay xoá dữ liệu có sẵn. Trang thật (CMS, Facebook…) vẫn phải hỏi trước khi xoá, gửi, đăng, lên lịch. SOUL của lead, operator, researcher đã cập nhật. |
| 21 | Team chỉ làm khi chủ máy nhắn, và dừng hẳn khi máy hay gateway tắt | Chủ máy muốn team chạy 24/7, tự điều phối, chỉ duyệt PLANNING tổng thể (2026-12-11) | Dự án `projects\social-growth` (bản giao việc + `DUYET.md`). Lịch cron cho lead / researcher / coder (`install\09-team-schedule.ps1`, xem `docs\agents.md`). `scripts\watchdog.ps1` tự bật lại team mỗi 5 phút: tác vụ Windows phải do chủ máy cài (`install\08-autostart.ps1`), vì Claude không được phép tạo tác vụ lịch. Xưởng video `tools\studio` (HTML / three.js ra MP4, giọng Kokoro, nhạc bằng thuật toán): video 15 giây có giọng và nhạc render trong 2 phút 24 giây. CMS thêm `media.upload` / `media.finish` (PR #118, đã deploy, đã thử với R2 thật) để agent tự đưa video lên; PR #119 (đã deploy) chặn `media.finish` xoá nhầm media cũ: chỉ xoá upload dưới 1 giờ chưa gắn bài. |
| 22 | Tin khởi động bị đăng **ba lần**, và agent không được giao vẫn trả lời "không phải việc của tôi" | Lịch `1m` của Hermes là **mỗi phút**, không phải một lần. Prompt liệt kê các bước dạng `@ai-content → …` nên mọi agent có tên đều bị đánh thức | Việc chạy một lần thì thêm `--repeat 1`. Trong prompt, danh sách bước chỉ ghi tên không có `@`; chỉ dòng giao việc cuối có `@` của đúng một agent. Đã khởi động lại gateway để huỷ lượt lặp. |
| 23 | **Máy tắt đột ngột lúc 13:19 ngày 11/12 và nằm im 27 giờ**: mất trọn một ngày làm việc | Kernel-Power 41, BugcheckCode 0, không có màn hình xanh, không có lỗi phần cứng (WHEA), không bấm nút nguồn: kiểu mất điện hoặc treo cứng. Sau đó Windows Update tự khởi động lại máy 2 lần (16:46, 17:11 ngày 12/11). Team chỉ tự chạy lại khi có người đăng nhập (tác vụ canh chừng chạy khi đăng nhập), và các ca cron trễ quá thời gian cho phép thì bị bỏ, không chạy bù | Tác vụ canh chừng đã tự bật lại model và gateway lúc 17:20, sau khi đăng nhập. Còn chờ chủ máy quyết: BIOS bật lại máy khi có điện trở lại, tự đăng nhập Windows, giờ hoạt động của Windows Update, UPS. Sửa thêm: log của watchdog bị lẫn UTF-16 (`*>>` của PowerShell 5.1), nay ghi UTF-8. |
| 24 | Chủ máy muốn **ngày nào cũng có bài** (2026-12-13), nhưng lịch đã duyệt chỉ có 4 bài/tuần, thứ 3 đến thứ 6. Bài Reel tới ngày đăng mà chưa có video thì bị để lại, nên ngày đó không có bài | Lịch được lập theo tuần; không có bước nào lấp ngày trống. Ngoài ra, `install\09` xoá rồi tạo lại mọi việc, nên huỷ luôn lượt đang chạy của việc khác | `DUYET.md` ghi thêm tin của chủ máy. `bai-hom-nay` tự thêm bài ảnh cho ngày trống và đổi Reel chưa có video sang Carousel 2 ảnh. Việc mới `giu-nhip-ngay` lúc 15:00 làm bài bù nếu hôm nay vẫn chưa có bài nào, không có gì phải làm thì im (`[SILENT]`). `xuong-video` làm tối đa 2 video mỗi đêm. `tong-ket-tuan` lập đủ 7 ngày. `install\09` thêm `-Only` để chỉ cài lại việc đã sửa. Ghi chú: lúc 21:05 ngày 12/12, llama và gateway cùng tắt mà log không ghi lỗi gì; watchdog đã tự bật lại trong vòng 5 phút. |
| 25 | **Máy tắt đột ngột 4 lần** trong 11–14/12, cả 4 lần đều có Kernel-Power 41, BugcheckCode 0, không ai bấm nút nguồn, không có lỗi WHEA: 11/12 13:19, 14/12 00:27 (lúc agent đang chạy), 14/12 09:03 (lúc đo perplexity, GPU chạy hết công suất), 14/12 16:30. Sau mỗi lần, team đứng tới khi có người đăng nhập Windows (00:27 → 08:20) | Nghi bộ nguồn tự ngắt vì RTX 3090 (giới hạn 370 W) có những cú hút điện vọt rất ngắn, cộng với 2 Xeon; hoặc dây PCIe tiếp xúc kém, cắm kiểu nối tiếp, cắm nhầm cáp CPU. Card MSI có 3 đầu 8-pin; lúc nghỉ, HWMonitor thấy cả 3 đầu đều có 12,0 V | 14/12 16:4x: hạ giới hạn công suất GPU xuống **280 W** (`nvidia-smi -pl 280`, chạy qua UAC). Để mức này giữ sau mỗi lần khởi động: chủ máy chạy `install\10-gpu-power-limit.ps1` một lần bằng quyền Administrator. Chủ máy cần kiểm tra bộ nguồn: công suất (nên khoảng 1000 W), mỗi đầu 8-pin đi một cáp PCIe riêng, không dùng cáp CPU (EPS), không dùng đầu chuyển. Phép so sánh IQ4 dừng lại cho tới khi hết sập. Đã tạm hoãn P10 và P11 trên CMS (`publish.cancel`, bài trở lại thành bản nháp) và khoá ca `giu-nhip-ngay`, chờ chủ máy quyết khi nào đăng lại. **Lần sập thứ 5: 14/12 lúc 19:05:56, khi giới hạn 280 W đang có hiệu lực**, lúc ai-content đang chạy model (chỉ dùng GPU, CPU nhẹ). Vậy giới hạn 280 W chưa đủ, và nghi vấn chuyển sang bộ nguồn yếu hoặc hỏng, cáp nguồn, hay chính card. Sau lần sập, GPU về lại 370 W vì chưa cài `install\10`. Chủ máy chọn quay lại model IQ3_XXS (20:59). Đổi bản model không phải là cách sửa: lúc sập 00:27, máy đang chạy chính IQ3_XXS. Bước tiếp theo: xem Event Log của BMC (giao diện web IPMI của bo ASRock Rack) ở các thời điểm sập, để biết có lỗi nguồn hay điện áp không. **Lần sập thứ 6: 15/12 lúc 00:23:38**, GPU ở 370 W theo lựa chọn của chủ máy. Lúc 09:40, watchdog bật team hai lần nhưng llama-server đều tắt khi đang nạp model (log dừng ở giây 2,4). Không có sự kiện crash, không có lỗi đĩa, RAM còn trống 61 GB, file model còn nguyên; nguyên nhân chưa rõ. 09:42: theo yêu cầu của chủ máy, đã **tắt (Disable) tác vụ watchdog**, nên bật máy thì team không tự chạy nữa. **Lần sập thứ 7: 15/12 lúc 11:52:35**, khi ai-researcher đang chạy. **12:00: chủ máy thay bộ nguồn mới.** Lần chạy nặng đầu tiên với bộ nguồn mới (12:28–13:02, ai-researcher làm báo cáo vĩ mô, GPU ở 370 W, trên 200 W suốt khoảng 11 phút, đỉnh đo được 304 W): không sập. Cần theo dõi thêm vài ngày mới kết luận được. |
| 26 | **llama-server tự thoát khi đang nạp model** (15/12 lúc 09:40 và 09:41), sau khoảng 15 giây, đúng lúc đẩy model lên GPU. Log của llama không ghi lỗi; Windows không có sự kiện crash, lỗi driver NVIDIA hay lỗi đĩa. 15 phút sau, chạy lại đúng lệnh đó thì lên sau 53 giây | Chưa chứng minh được. Khả năng cao nhất: cả hai lần đều do watchdog chạy ngay lúc chủ máy vừa đăng nhập (09:39:43), khi Docker, Chrome, Parsec, Mattermost, Zalo, OneDrive, Ollama cùng khởi động và giành VRAM, RAM. Lỗi CUDA khiến llama.cpp dừng (thoát với mã 3) chỉ in ra cửa sổ LLAMA-SERVER, không vào `--log-file`, nên không còn dấu vết | `scripts\llama.ps1` (phần `serve`) giờ ghi mã thoát và giờ thoát vào cuối file log của lần chạy: mã 3 là lỗi CUDA hoặc ggml tự dừng, `0xC0000005` là crash, `0xC000013A` là Ctrl+C hoặc đóng cửa sổ. Lần sau hỏng là biết ngay loại nào. Watchdog đang tắt nên không còn chạy lúc đăng nhập. Nếu bật lại thì nên tăng độ trễ khi đăng nhập từ 1 lên 3 phút (`install\08-autostart.ps1`). |
| 27 | **llama-server văng lúc 16:24 ngày 15/12** với mã `0xC0000409`, ngay sau lỗi "got exception: bad allocation". Gateway cũng dừng theo, nên team tắt hẳn tới 21:34 | **Hết bộ nhớ cấp phát (commit 84 GB).** Windows ghi 3 lần "low virtual memory" (16:16, 16:23, 16:24): llama-server 38,7 GB, máy ảo WSL của Docker 19,8–21,9 GB. llama-server ngay sau khi nạp chỉ chiếm 19,4 GB, rồi tăng dần do bộ đệm prompt `--cache-ram 16384` (16 GB). Docker được bật lại lúc 11:5x cho worker của cav-site | Hạ `CacheRamMiB` trong `profile-rtx3090-24gb.ps1` từ 16384 xuống **6144**, để llama-server tối đa khoảng 25 GB. Mã thoát mới ghi trong log (mục 26) đã giúp tìm ra lỗi này. Nếu vẫn thiếu: giới hạn RAM của WSL bằng `memory=` trong `%USERPROFILE%\.wslconfig` (chủ máy quyết), hoặc tăng pagefile. |
| 28 | **Chủ máy lắp lại RTX 4060 Ti 16GB** (17/12), thay cho RTX 3090 | Script tự chọn profile `rtx4060ti-16gb` theo VRAM, Hermes không phụ thuộc card. Riêng llama-server giờ giữ 15,8 GB RAM ngay sau khi nạp (ngày 9/12 chỉ 6–7 GB), nên `--cache-ram 16384` có thể đẩy nó lên khoảng 35 GB, dễ chạm giới hạn commit như mục 27 | `CacheRamMiB` của profile 4060 Ti hạ xuống 8192. Đo lại: VRAM 15,5–15,7 / 16,4 GB, sinh chữ 19–22 tok/s, đọc prompt khoảng 1.000 tok/s. Team mở lại 17/12 14:42; các job lỡ khi team tắt (16/12 tối đến 17/12 trưa) được Hermes chạy bù |
| 29 | **llama-server và gateway "tự tắt" lúc 16:18 ngày 17/12 và 15:17 ngày 18/12**, và cả hai lần watchdog bật lại toàn bộ trong vòng 5 phút | 18/12: chủ máy nhắn ai-lead "tắt toàn bộ hệ thống, giải phóng VRAM". ai-lead chạy `taskkill /PID … /F /T` lên llama-server (mã thoát 1 là của `taskkill /F`), sau đó gateway dừng lúc khoảng 15:18:51. Không có cờ `team.paused`, nên 15:20 watchdog bật lại cả team và VRAM đầy lại. 17/12: không có lệnh, crash, BSOD, TDR, cập nhật hay phiên Claude nào trùng giờ. Hai tiến trình chết cùng giây, và cả hai PowerShell bọc ngoài đều không kịp ghi mã thoát lẫn sự kiện "Stopped" Hai khả năng: team hôm đó do một phiên Claude desktop bật lúc 14:42, mà tiến trình Claude desktop bật sẽ bị tắt theo khi phiên Claude kết thúc (xem "Quy tắc khi vận hành"); hoặc cửa sổ Windows Terminal bị đóng (hai cửa sổ LLAMA-SERVER và HERMES-TEAM chạy chung một tiến trình WindowsTerminal.exe). Từ 18/12 Claude bật lại team qua tác vụ watchdog (`Start-ScheduledTask`), không bật trực tiếp | Thêm `team.ps1 -Action off [-ReplyTo <post id>] [-DelaySeconds 20] [-DryRun]`. Lệnh bật cờ tạm dừng ngay, chạy `llama.ps1 -Action killall` trong một tiến trình WMI tách khỏi cây tiến trình của gateway, rồi ai-lead tự báo `[XONG]` kèm VRAM còn lại (nhật ký: `logs\team-off.log`). SOUL của ai-lead: tắt team chỉ bằng lệnh này, không bao giờ `taskkill`. Tiêu đề hai cửa sổ ghi rõ: đóng cửa sổ thì watchdog bật lại sau 5 phút, muốn tắt hẳn dùng `kill-all-ai.bat` |
| 30 | **Yêu cầu trên Mattermost phải chờ lâu** khi có thêm người dùng (2 đồng nghiệp). Ví dụ: caption CAV Studio gửi lúc 16:34 ngày 18/12 chờ 44 phút | llama chỉ có 1 slot, nên tin nhắn xếp hàng sau từng bước của việc cron. Đo 17/12 16:20 → 18/12 15:17: llama bận khoảng 10 giờ, 85% là sinh chữ, phần lớn là suy nghĩ (researcher: 1,45 triệu ký tự suy nghĩ so với 25 nghìn ký tự trả lời). 1% số lượt sinh trên 17.500 token (tới 12 phút). `quet-xu-huong` chạy cả ban ngày (08:15, 12:15, 16:15, 20:15) | 19/12: `Parallel = 2` + `--kv-unified` (hai việc chạy cùng lúc, mỗi việc khoảng 18 tok/s, tổng khoảng 36 so với 25,6); `--reasoning-budget 8192`; `quet-xu-huong` chỉ chạy 00:15 và 04:15; mức suy nghĩ `low` cho `quet-xu-huong`, `giu-nhip-ngay`, `so-lieu-ngay` (`install\09-team-schedule.ps1`). llama không nhận `medium` (lỗi 400). Chi tiết: `docs\llama-tuning.md` |
| 31 | **Sau khi lắp GTX 1050 Ti (19/12), llama chạy mà không dùng GPU** (4060 Ti 0 MiB), rồi sập ở yêu cầu đầu tiên. `/health` vẫn OK nên watchdog không biết | Driver được thay từ 621.47 sang **581.57** (nhánh cuối còn hỗ trợ Pascal) đúng lúc watchdog bật llama (16:28) | Khởi động lại llama: chạy đúng trên 4060 Ti. Llama đã được ghim vào card nhiều VRAM nhất (`CUDA_VISIBLE_DEVICES`). Driver 581 báo VRAM trống ít hơn khoảng 1,1 GB, nên `FitTargetMiB` hạ từ 1024 xuống 256: sinh chữ 27–29 tok/s (trước 25,6), đọc prompt 979 tok/s. Giữ driver ở nhánh 580; sau khi đổi driver phải khởi động lại llama. Chi tiết: `docs\van-hanh-24-7.md` mục 5 |

Về nén context và phiên làm việc: Hermes **đã có sẵn** cơ chế nén (`compression.enabled`). Mặc định với cửa sổ 192K, nó chỉ nén khi phiên lên ~147K (75%). Mỗi thread Mattermost và mỗi task kanban đã là **một phiên riêng**. Context phình to trong **một** task dài, ví dụ operator chụp màn hình và quét cây giao diện Chrome nhiều lần.

### Mức suy nghĩ: lead `low`, các agent làm việc `high`
- Với một bước đơn lẻ, gọi thẳng model: `low` và `high` chênh nhau chỉ 60–90 token.
- Nhưng **lead** có prompt hệ thống lớn và phải lập kế hoạch: ở `high`, một lần giao việc sinh ~7.400 token (90% là suy nghĩ ẩn), mất ~5 phút GPU. Ở `low` chỉ còn ~1.300 token, nội dung giao việc vẫn rõ ràng và đúng.
- Kết quả: lead `agent.reasoning_effort = low`; coder / researcher / operator giữ `high` vì làm việc chuyên môn.

### Kết quả kiểm tra sau khi sửa (2026-12-09 tối)
| Bài | Trước khi sửa | Sau khi sửa |
|---|---|---|
| Tin chỉ gửi `@ai-coder` | Lead và coder cùng chạy, cùng sửa một file | Chỉ coder trả lời (84 giây) |
| Lead giao 1 bước cho coder | Lead và coder xác nhận qua lại thêm 2–4 lượt | Giao 1 tin, coder báo 1 tin, lead tổng hợp 1 tin (8,4 phút, lead còn ở `high`) |
| Lead giao 2 bước liên tiếp cho coder | Lần giao thứ hai bị nuốt mất (mục 7) | Đủ 2 bước, tổng **3 phút** (lead ở `low`) |
- **Cache prompt của llama-server:** khi chỉ một agent chạy, phần lớn yêu cầu dùng lại cache (LCP similarity 0,9–0,99). Khi hai agent chạy xen kẽ, model phải đọc lại 15–72K token, mất 30–100 giây mỗi lần. Đây thêm một lý do phải tránh việc hai agent làm cùng lúc.

## Màn hình xanh và máy tự khởi động lại (điều tra 2026-12-10)
Lấy từ Event Viewer 40 ngày (`System`: Kernel-Power 41, storahci 129, volmgr 161, Hyper-V-Hypervisor 129; `Application`: WER 1001).

**Bằng chứng**
- 3 lần màn hình xanh **0xEF CRITICAL_PROCESS_DIED** (một tiến trình hệ thống bắt buộc phải sống đã chết): 2026-12-09 19:40, 12-10 00:02, 12-10 10:46. Lần nào Windows cũng **không ghi được file dump** (volmgr 161), nên không biết tiến trình nào.
- Lúc sập, team đang **rảnh**: gateway không có việc từ 10:21 đến 10:46, 23:55 đến 00:02. Vậy **tải AI không phải thứ làm sập máy**.
- Không có lỗi phần cứng WHEA (RAM ECC, CPU, PCIe). Không có lỗi driver card đồ hoạ (nvlddmkm, TDR). Không thiếu bộ nhớ (commit 16/96 GB, không có sự kiện low-memory).
- **storahci 129 "Reset to device, \Device\RaidPort0"** 9 lần từ 2026-11-09, **trước khi có dự án AI**. `RaidPort0` là chip SATA **Marvell 88SE9230** (PCI bus 8, gắn vào cổng PCIe của chipset). Chip này đang giữ **ổ hệ thống C:** (SSD P3-256, cổng 2) và HDD D: (cổng 0). SSD TEAM (E:) cắm ở chip Intel C602, NVMe (F:) ở cổng PCIe của CPU2.
- Trước dự án AI máy đã sập: 11-17, 11-24, 11-26, 11-30 (treo, không có mã lỗi) và 12-04 **0x154 UNEXPECTED_STORE_EXCEPTION** (thường do đọc ổ đĩa lỗi).
- Chiều 2026-12-09 (14:03–15:20, lúc vào BIOS đổi PCIe sang Gen3): 6 lần treo **khi đang tắt máy**, 2 lần phải giữ nút nguồn, mã 0xA0 và 0x9F.
- Từ 2026-12-09 14:37, Windows thấy **IOMMU (Intel VT-d) bật**: 23 lần khởi động trước đó ghi `Hardware present: false`, 8 lần sau đó ghi `true`. Ba lần 0xEF đều sau thời điểm này: sập từ khoảng 1 lần/tuần tăng lên 3 lần trong 15 giờ.
- WER `LiveKernelEvent 193` (dxgkrnl live dump) xuất hiện ngay sau mỗi lần khởi động và vài lần ban đêm. Đây là bản ghi, không làm sập máy.

**Kết luận (khả năng cao nhất).** Ổ hệ thống C: nằm sau chip Marvell 9230, chip này tự reset. Khi ổ C không trả lời, tiến trình hệ thống không đọc được trang bộ nhớ từ đĩa và chết, gây 0xEF. File dump cũng phải ghi qua chính chip đó nên ghi không được. Từ khi VT-d bật, máy sập dày hơn. Trên Linux, chip Marvell 9230 cần bản vá riêng mới chạy ổn với IOMMU. HDD D: tự tắt sau 20 phút không dùng (power plan), lúc quay lại có thể làm chip treo. Chưa chứng minh được vì không có file dump.

**Cách xử lý, theo thứ tự** (bước 1–3 do chủ máy làm, cần tắt máy):
1. Chuyển **SSD ổ C sang cổng SATA của chip Intel C602**: cổng 6 Gb/s còn trống, cạnh cổng của SSD TEAM. Chuyển HDD sang cổng Intel 3 Gb/s. Sau đó chỉnh lại thứ tự boot trong BIOS. Khi không còn ổ nào trên Marvell, có thể tắt chip này trong BIOS.
2. Nếu chưa chuyển cáp được: **tắt Intel VT-d** trong BIOS (cùng trang North Bridge Configuration với PCIe link speed), để máy về lại trạng thái trước 2026-12-09. WSL2 và Docker chỉ cần VT-x, không cần VT-d.
3. Thay cáp SATA của ổ C. Xem SMART bằng CrystalDiskInfo (cần quyền admin): chú ý "UDMA CRC Error Count" (lỗi cáp) và "Reallocated Sectors".
4. Không cho HDD tự ngủ: `powercfg /change disk-timeout-ac 0`. **Đã làm 2026-12-10 11:18** (power plan High performance: trước 1200 giây, nay 0 = không bao giờ).
5. Để team tự chạy lại sau mỗi lần máy khởi động: thêm `scripts\start-team.bat` vào Task Scheduler (chạy khi đăng nhập).

**Kiểm tra sau khi chủ máy đổi cổng SATA và tắt VT-d (khởi động lại 2026-12-10 11:29):**
- VT-d: **đã tắt**. Lần khởi động 11:29 ghi `Hardware present: false`.
- Cổng SATA: **chưa đúng ý**. Cả 3 ổ SATA giờ đều nằm trên chip Marvell (PCI bus 8): D: cổng 0, E: (SSD TEAM) cổng 1, C: cổng 2. Chip Intel C602 không còn ổ nào. SSD TEAM đã bị chuyển từ chip Intel sang Marvell, còn ổ C vẫn ở chỗ cũ.
- Lần tắt máy 11:21 chưa tắt xong thì máy mất điện (Kernel-Power 41, `SleepInProgress = 6`).
- Cách tự kiểm tra sau khi đổi cáp: `Get-Disk | ft Number,FriendlyName,Location`. Ổ trên Marvell hiện `Bus 8`, ổ trên Intel hiện `Bus 0 : Device 31 : Function 2`.

**Lần đổi thứ hai (khởi động lại 2026-12-10 11:50): đã đúng.**
- Cả 3 ổ SATA đã sang chip Intel C602 (`Bus 0 : Device 31 : Function 2 : Adapter 1`): D: (HDD) cổng 0, E: (SSD TEAM) cổng 1, C: (ổ hệ thống) cổng 2. Chip Marvell không còn ổ nào. VT-d vẫn tắt.
- Theo thông số chip C602, cổng 0–1 chạy 6 Gb/s, cổng 2–5 chạy 3 Gb/s. Ổ C đang ở cổng 3 Gb/s. Máy vẫn ổn định, nhưng nên đổi chỗ cáp của C: và D: để SSD hệ thống dùng cổng 6 Gb/s (HDD không cần).
- Ngay trước lần đổi này, máy lại sập **khi đang tắt** (0xA0 INTERNAL_POWER_ERROR, tham số 1 = 0xC, `SleepInProgress = 6`) và dump lại không ghi được. Đây là cùng mã với lần 2026-12-09 14:03, cả hai lần đều khi ổ C còn trên Marvell. Fast Startup đang bật: khi tắt máy, Windows ghi xuống ổ C qua cùng đường mà file dump dùng.
- Cần theo dõi tiếp: nếu ổ C trên Intel mà vẫn sập, Windows sẽ ghi được file dump vào `C:\Windows\Minidump`, nên sẽ biết được nguyên nhân thật.
- Đo tốc độ đọc thật, không qua cache (`FILE_FLAG_NO_BUFFERING`), lúc 12:00: ổ C khoảng **250 MB/s**, đúng trần cổng 3 Gb/s. Ổ E (cổng 1, 6 Gb/s) được 387 MB/s. Vậy ổ C vẫn đang ở cổng 3 Gb/s.

**Kiểm tra lại sau lần đổi cáp thứ ba (khởi động 2026-12-10 13:44, do chủ máy khởi động lại):**

| Ổ | Kết nối | Tốc độ đọc thật (không qua cache) | Đánh giá |
|---|---|---|---|
| C: SSD P3-256 (hệ thống) | Intel C602 cổng 0, SATA 6 Gb/s | **476 MB/s** (trước 250 MB/s ở cổng 3 Gb/s) | Đã tối ưu |
| E: SSD TEAM T253LE | Intel cổng 1, 6 Gb/s | 419 MB/s | Tốt |
| D: HDD WD 1TB | Intel cổng 2, 3 Gb/s | 193 MB/s | Tối đa của HDD, cổng 3 Gb/s không làm chậm |
| F: NVMe Kingston NV2 (AI) | Cổng PCIe 2a của CPU2, **Gen2 ×4** (ổ hỗ trợ Gen4, khe chạy được Gen3) | 1.486 MB/s | Chạy được khoảng gấp đôi nếu đặt khe đó Gen3 trong BIOS |

- TRIM đang bật. Các phân vùng căn lề 4K, NTFS. AHCI, driver Intel. Ổ cứng không tự tắt. ASPM tắt (power plan High performance). Lịch Optimize Drives đang bật.
- Chip Marvell không còn ổ nào, có thể tắt trong BIOS.
- Từ 11:51 không còn lần sập (Kernel-Power 41) hay reset SATA nào.
- Pagefile do chủ máy đổi lúc 13:43: `C:\pagefile.sys` 4–8 GB, không còn để Windows tự quản lý. Đủ cho file dump nhỏ.
- F: chậm chỉ ảnh hưởng lúc nạp model, khoảng 10 giây thay vì 5. Khi chạy, model đã nằm trong RAM và VRAM.

## Ổ đĩa: C cho Windows, F chỉ cho AI local
Quy định của chủ máy: **C: dành cho Windows và phần mềm chính, F: (NVMe) chỉ dùng cho AI local.**

Kiểm tra 2026-12-10: phần nặng của AI **đã nằm trên F: từ đầu**:
- llama-server (`runtime\llama.cpp`) và model (`models\...`, đọc qua mmap từ F:);
- Hermes, kèm Python, Node, session, log (`runtime\hermes`);
- Windows-MCP (`runtime\uv`), profile Playwright (`runtime\playwright-profile`), log model (`logs\`).

Lúc máy sập, team không đọc model từ ổ C. Nhưng Windows luôn cần ổ C, nên ổ C hỏng thì máy vẫn sập, dù AI chạy ở đâu.

Còn lại trên C: một số phần nhỏ. Đã chuyển sang F: ngày 2026-12-10:
| Phần | Trước (C:) | Giờ (F:) |
|---|---|---|
| opencode, playwright-mcp, chrome-devtools-mcp (đọc lúc agent khởi động) | `%APPDATA%\npm` | `runtime\npm`. `scripts\team.ps1` đưa thư mục này lên đầu PATH. `install\03-install-tools.ps1` cài thẳng vào đây (`npm install -g --prefix`) |
| File tạm của gateway và mọi tool nó chạy | `%LOCALAPPDATA%\Temp` | `runtime\tmp` (biến `TEMP` / `TMP` chỉ đặt trong `team.ps1`, không đổi cho cả Windows) |
| Cache npm / uv / opencode | `%LOCALAPPDATA%\npm-cache`, `%LOCALAPPDATA%\uv`, `~\.cache` | `runtime\cache\{npm,uv,xdg}` |

Những thứ vẫn còn trên C:, không thuộc team:
- Bản cũ của 3 công cụ npm trong `%APPDATA%\npm`. Team không dùng nữa; xoá được khi chủ máy đồng ý.
- Ollama (`%LOCALAPPDATA%\Programs\Ollama`, 3,4 GB, không có model nào). Đây là ứng dụng riêng của chủ máy, không thuộc team. Nó tự chạy nền cùng Windows.
- Thư mục tạm và plugin của Claude desktop.
- File pagefile của Windows.

**Giới hạn đang đặt cho AI local:**
- llama-server: `-t 20` (một nửa số luồng của 2 CPU), `--parallel 1`, context 192K, ưu tiên AboveNormal (không phải Realtime).
- Hermes: một agent chạy một lúc (`kanban.max_in_progress = 1`), nén context ở 64K token.
- Chưa giới hạn công suất GPU, vì không có lỗi GPU nào.

Tải AI làm máy chạy 24/7. Nhờ vậy lỗi ổ đĩa lộ ra thường hơn, nhưng tải không phải nguyên nhân.

## Quy tắc khi vận hành
- **Nhắn đúng người:** `@ai-lead` cho việc cần chia; `@ai-coder` / `@ai-researcher` / `@ai-operator` khi biết rõ ai làm. Mỗi tin chỉ nhắc một bot.
- **Bật/tắt team từ Explorer hoặc từ terminal của bạn** (bấm đúp `scripts\start-team.bat`). Tiến trình mà Claude desktop bật từ bên trong ứng dụng sẽ bị tắt theo khi phiên Claude kết thúc (gateway ghi `exited UNCLEANLY`).
- Sửa `config.yaml` / `.env` khi gateway đang chạy: Hermes tự nạp lại (log `Re-scanned profile ... after config/.env change`). MCP mới cũng tự nạp cho phiên mới. Đổi `SOUL.md` thì áp dụng từ phiên (thread) mới.
- Agent đang làm (thread còn "⏳ Working") thì đừng khởi động lại gateway: việc đang làm sẽ bị ngắt.
