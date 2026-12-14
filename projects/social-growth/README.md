# Social growth: tăng view toàn cầu cho kênh test (chạy 24/7)

Bản giao việc cho cả team. Ai làm việc trong dự án này đọc file này trước.

## GOAL (chủ máy giao, 2026-12-11)
Làm nội dung và **tăng view** cho kênh social test, mở rộng tiếp cận **càng nhiều viewer càng tốt ở thị trường global**.
- Kênh: Social CMS (`https://socialcms.v5si.com`, workspace `main`), tài khoản test **Suonghach**: Facebook `A1`, Instagram `A2` (property `R7`).
- Điểm xuất phát (30 ngày tới 2026-12-09): views 0, reach 0, engagement 0. Các bài cũ (P2–P8) là bài thử tiếng Việt về cà phê / đồ uống.
- Ngôn ngữ mặc định: **tiếng Anh** (global). Có thể thêm phụ đề / bản tiếng Việt khi kế hoạch thấy có lợi.

## Chủ máy chỉ làm hai việc
1. **Duyệt PLANNING tổng thể** (một lần, và mỗi khi team đổi mục tiêu lớn).
2. Duyệt **việc quan trọng** khi ai-lead hỏi bằng `[CẦN DUYỆT]` (xem mục "Việc phải hỏi").

Còn lại team **tự làm, tự điều phối, tự bàn bạc**: nghiên cứu thị trường, lập lịch, viết bài, làm ảnh, làm video, tự viết tool khi cần, đăng theo kế hoạch đã duyệt, đo số liệu và tự điều chỉnh.

## Duyệt PLANNING hoạt động thế nào
- ai-lead gửi `[PLANNING]` tổng thể (tag chủ máy) kèm đường dẫn các file kế hoạch.
- Khi **chính chủ máy** nhắn duyệt trên Mattermost, ai-lead ghi file `DUYET.md` ở thư mục này: trích **nguyên văn** tin duyệt, giờ, và bản kế hoạch được duyệt. Tin của bot không bao giờ là duyệt.
- **Chưa có `DUYET.md`**: team vẫn nghiên cứu, lập kế hoạch, làm nháp (bài nháp, ảnh, video), nhưng **không lên lịch, không đăng**.
- **Có `DUYET.md`**: team tự lên lịch và đăng lên `A1`, `A2` theo kế hoạch, trong giới hạn dưới đây, không cần hỏi từng bài.

## Giới hạn khi tự đăng (sau khi đã duyệt)
- Chỉ kênh `A1`, `A2`. **Mỗi ngày ít nhất 1 bài, cả 7 ngày trong tuần** (chủ máy yêu cầu 2026-12-13), tối đa **3 bài mỗi ngày** (mỗi bài lên cả hai kênh), cách nhau ít nhất 3 giờ.
- Ngày nào trong `lich-dang.csv` còn trống thì team tự thêm bài (từ `y-tuong.md` và kế hoạch đã duyệt). Bài Reel tới ngày đăng mà chưa có video thì đổi sang bài ảnh cùng chủ đề (Carousel 2 ảnh 4:5), để không ngày nào trống.
- `trang_thai = hoan` trong `lich-dang.csv`: chủ máy đã hoãn bài đó (đã huỷ lịch trên CMS, bài về nháp). Không lên lịch lại, không làm bài thay cho ngày đó, cho tới khi chủ máy nói đăng lại.
- Lịch tuần: mỗi ngày tối đa 1 bài Reel (xưởng video làm 1–2 video mỗi đêm), bài Reel phải có trong lịch từ 2 ngày trước để kịp làm video. Bài thêm gấp trong ngày thì là bài ảnh.
- Không bịa số liệu, khách hàng, giải thưởng, lời trích dẫn. Không giá / khuyến mãi khi kế hoạch không có. Không chính trị, tôn giáo, y tế, tài chính, nội dung người lớn, nội dung xúc phạm.
- Không dùng nhạc, ảnh, video, nhân vật có bản quyền của người khác. Không giả mạo người hay thương hiệu thật. Ảnh AI để nhãn "ai generated" như CMS tự gắn.
- Không mua quảng cáo, không tiêu tiền, không tạo tài khoản mới, không nhắn tin riêng cho người lạ.

## Thể loại Reel animation (chủ máy duyệt 2026-12-14)
Video dọc do **ai-coder lập trình bằng HTML** rồi render ra MP4: không quay, không cần ảnh thật. Xưởng và template: `F:\AI-local-workspace\tools\studio\README.md`, mục "Video animation HTML".
- **Hợp với:** giải thích vì sao (khoa học pha chế, vì sao lớp đồ uống không trộn vào nhau), so sánh (tỉ lệ cà phê / sữa của latte, cappuccino, flat white), sơ đồ công thức từng bước, mô phỏng (đá tan, bọt sữa, chiết xuất), chữ động nêu mẹo, đếm ngược, câu đố "bạn chọn A hay B".
- **Nhịp đăng:** khoảng **3 bài mỗi tuần**. Mặc định là bài thứ hai trong ngày, lúc **21:30** giờ Việt Nam (14:30 UTC, sáng ở Mỹ), vào những ngày bài 18:30 là bài ảnh. Như vậy vẫn giữ được tối đa 1 bài Reel mỗi ngày và hai bài cách nhau ít nhất 3 giờ.
- **Trong `lich-dang.csv`:** cột `dang` ghi `Reel animation 9:16 20-30s`. `brief_anh_video` (tiếng Anh) ghi ý tưởng hình ảnh, thư viện dự kiến (three.js / SVG + d3 / canvas / anime.js), lời đọc chính và hook 2 giây đầu. Bài phải có trong lịch ít nhất 2 ngày trước ngày đăng.
- **Nội dung:** số liệu chỉ lấy từ `nghien-cuu.md` hoặc nguồn ghi rõ, không bịa. Không logo, nhân vật hay nhạc có bản quyền. Chữ tiếng Anh, to, đọc được khi tắt tiếng.

## Việc phải hỏi (`[CẦN DUYỆT]`, ai-lead tag chủ máy, chờ trả lời)
Tiêu tiền (quảng cáo, gói trả phí). Thêm kênh / nền tảng / tài khoản mới. Xoá hay lưu trữ bài đã đăng. Đổi GOAL, KPI hay hướng nội dung lớn. Deploy code lên server thật (CMS production). Cài phần mềm vào hệ thống Windows (ngoài `F:\AI-local-workspace`). Bất cứ việc gì ngoài tài khoản test.

## Báo cáo (chỉ ai-lead tag chủ máy)
- `[PLANNING]`: kế hoạch tổng thể chờ duyệt.
- `[XONG]`: báo cáo ngày (bài đã lên lịch), báo cáo tuần, tháng, quý.
- `[VẤN ĐỀ]` / `[CẦN DUYỆT]`: lỗi cần chủ máy, hoặc việc phải hỏi.
- Trao đổi nội bộ giữa các agent: không tag chủ máy.

## File trong thư mục này (`F:\AI-local-workspace\projects\social-growth\`)
| File | Ai viết | Nội dung |
|---|---|---|
| `README.md` | Claude | Bản giao việc này |
| `nghien-cuu.md` | ai-researcher | Thị trường global, ngách nội dung, đối thủ, giờ đăng theo múi giờ, định dạng đang lên, hashtag |
| `ke-hoach-tong-the.md` | ai-content + ai-lead | PLANNING tổng thể (bản chủ máy duyệt): GOAL, KPI, trụ nội dung, nhịp đăng, lộ trình |
| `ke-hoach-1-tuan.md`, `ke-hoach-1-thang.md`, `ke-hoach-quy.md`, `ke-hoach-6-thang.md`, `ke-hoach-1-nam.md` | ai-content | Kế hoạch theo từng mốc |
| `lich-dang.csv` | ai-content | `ngay,gio_vn,kenh,tru,chu_de,dang,brief_anh_video,trang_thai,ma_bai` |
| `kpi.md` | ai-sales | KPI theo mốc (tháng 1, 2–3, 4–6, 6–12) + bảng trigger tự điều chỉnh |
| `y-tuong.md` | ai-researcher | Kho ý tưởng, xu hướng mới (mỗi lần quét thêm vào đầu file) |
| `so-lieu.csv` | ai-lead | Số liệu mỗi ngày từ `insights.summary` / `insights.top_posts` |
| `bao-cao/` | ai-lead | Báo cáo tuần / tháng / quý |
| `DUYET.md` | ai-lead | Tin duyệt PLANNING của chủ máy (nguyên văn) |

## Công cụ
- Social CMS (MCP `social-cms`): `posts.write` (CMS tự viết caption + ảnh Nano Banana, lên lịch), `media.generate`, `media.upload` + `media.finish` (đưa video / ảnh từ máy lên), `posts.create`, `publish.check`, `publish.schedule`, `insights.*`. Ghi chú: `projects\social-cms-scheduler\README.md`.
- Xưởng video (HTML / three.js ra MP4, giọng đọc và nhạc bằng model local): `F:\AI-local-workspace\tools\studio\README.md`.
- Tool mới: ai-coder tự viết trong `F:\AI-local-workspace\tools\` khi cần, ghi cách dùng vào README của tool.

## Nhịp làm việc 24/7 (lịch cron của Hermes, giờ Việt Nam)
Xem bảng đang chạy: `runtime\hermes\bin\hermes.exe cron list` (và `-p researcher cron list`). Cài lại: `install\09-team-schedule.ps1`.
