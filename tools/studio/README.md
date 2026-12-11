# Xưởng video của team (studio)

Làm video dọc (Reels, 9:16) từ một trang HTML / three.js, thêm giọng đọc và nhạc nền. Mọi thứ chạy trên máy, không cần cloud:
- **Hình:** `render.mjs` mở trang bằng Chrome (không cửa sổ), tua từng khung hình, ghép thành MP4 bằng ffmpeg. Tua chính xác theo thời gian, nên WebGL chạy phần mềm (chậm) vẫn cho video mượt.
- **Giọng đọc:** `audio\tts.py`, model **Kokoro-82M** (Apache-2.0), chạy bằng CPU, tiếng Anh.
- **Nhạc nền:** `audio\music.py`, nhạc tạo bằng thuật toán (không model, không bản quyền của ai), cùng `--seed` ra cùng bản nhạc.

GPU đã dành cho model chính (llama), nên xưởng chỉ dùng CPU. Video 15 giây mất khoảng 2–5 phút.

## Cài đặt (đã cài, chạy lại khi chuyển máy)
`powershell -ExecutionPolicy Bypass -File F:\AI-local-workspace\tools\studio\setup.ps1`

## Template có sẵn (`templates\`)
| Template | Dùng cho | Ghi chú |
|---|---|---|
| `reel-threejs` | Cảnh 3D, đồ hoạ minh hoạ, mô phỏng, trình chiếu ý tưởng | Sửa `SCRIPT` hoặc viết lại phần three.js |
| `slideshow` | Video công thức / hướng dẫn từng bước từ ảnh tĩnh (ví dụ ảnh AI tạo bằng `cms op=media.generate`) | Zoom chậm (Ken Burns), nhãn STEP, chữ, CTA. Tải ảnh về cạnh `index.html` (`curl -o slide1.jpg <url ảnh của media>`), mỗi ảnh một bước. 18 giây render khoảng 4 phút |

### Chọn cách làm theo brief
Team không quay được video thật. Brief viết "quay cận tay", "rót latte art", "time-lapse" thì làm bằng **ảnh AI + template `slideshow`**:
1. Mỗi bước một ảnh, 3–5 ảnh: `cms op=media.generate args={"prompt":"<mô tả cảnh, close-up, photorealistic, no text>","ratio":"9:16","name":"<ten>-1"}`. Lệnh trả mã `M…`. `cms op=media.get` lấy URL, rồi `curl -o slide1.jpg <url>` vào thư mục video.
2. Giữ cùng phong cách giữa các ảnh: cùng ly, cùng ánh sáng, cùng góc máy. Ghi rõ trong mỗi prompt, ví dụ "same tall clear glass, warm morning light, dark wood counter, top-down 45° close-up".
3. Chữ trên video (bước, mẹo) do template vẽ. Ảnh **không** chứa chữ.

Brief dạng giải thích, so sánh, số liệu, mô phỏng thì dùng `reel-threejs` (đồ hoạ), có thể kèm ảnh AI làm nền. Hài / skit chưa có công cụ phù hợp: làm dạng trình chiếu ảnh AI kèm chữ thoại, hoặc báo ai-lead đổi sang bài khác.

## Làm một video: 5 bước
Thư mục của mỗi video: `F:\AI-local-workspace\projects\social-growth\video\<yyyy-mm-dd>-<ten-ngan>\`. Lệnh dưới đây chạy trong Git Bash.
```bash
S=/f/AI-local-workspace/tools/studio
PY=$S/audio/.venv/Scripts/python.exe
V=/f/AI-local-workspace/projects/social-growth/video/2026-12-12-ten-video
mkdir -p "$V" && cp -r $S/templates/reel-threejs/* "$V/"   # hoặc templates/slideshow cho video từ ảnh
```
1. **Kịch bản:** sửa khối `SCRIPT` trong `$V/index.html`: `title` (hook 2–3 giây đầu), `captions` (chữ hiện trên video, khớp lời đọc), `cta`, `duration`, `palette`. Muốn cảnh khác thì viết lại phần three.js, nhưng giữ **hợp đồng** bên dưới.
2. **Giọng đọc:** viết `$V/vo.txt` (tiếng Anh, mỗi câu một dòng), rồi:
   `$PY $S/audio/tts.py --file "$V/vo.txt" --out "$V/vo.wav" --voice af_heart`
   Lệnh in ra độ dài giọng. Đặt `duration` trong SCRIPT bằng độ dài đó + 2 giây, và chỉnh giờ `captions` cho khớp.
3. **Nhạc:** `$PY $S/audio/music.py --seconds 15 --mood calm --seed 3 --out "$V/bed.wav"` (mood: `calm`, `lofi`, `upbeat`, `epic`).
4. **Render:** `node $S/render.mjs "$V/index.html" --out "$V/reel.mp4" --voice "$V/vo.wav" --music "$V/bed.wav"`
   Không có giọng thì bỏ `--voice` (nhạc tự to hơn). Xem trước trong trình duyệt: `node $S/render.mjs "$V/index.html" --serve`.
5. **Kiểm tra:** lấy 3 khung hình rồi xem bằng vision:
   `for s in 1 6 12; do ffmpeg -loglevel error -y -ss $s -i "$V/reel.mp4" -frames:v 1 "$V/check-$s.png"; done`
   Chữ phải đọc được, không bị che, không lỗi chính tả. Ghi đường dẫn `reel.mp4` vào cột `brief_anh_video` của `lich-dang.csv`, `trang_thai` = `video-xong`.

## Hợp đồng của trang HTML
```js
window.STUDIO = { width: 1080, height: 1920, fps: 30, duration: 15, ready: Promise, seek(t) { /* vẽ đúng thời điểm t giây */ } };
```
- Mọi chuyển động chỉ phụ thuộc `t`. Không dùng `Date.now()`, không dựa vào nhịp `requestAnimationFrame`, không `Math.random()` (dùng hàm ngẫu nhiên có seed như trong template).
- Thư mục của trang được phục vụ ở `/`, thư viện của xưởng ở `/_studio/` (three.js: import map trong template). File ảnh, font, model 3D để cạnh `index.html`.
- Chừa lề an toàn: trên 250 px, dưới 400 px (giao diện Instagram che chỗ đó). Chữ to (từ 56 px), có nền tối phía sau.

## Quy tắc nội dung video
- 9:16, 1080×1920, 15–45 giây. Hook trong 2 giây đầu. Luôn có chữ trên video (đa số xem không bật tiếng).
- Không dùng nhạc, ảnh, logo, nhân vật có bản quyền của người khác. Không giả người thật hay thương hiệu thật.
- Không bịa số liệu. Chủ đề theo `lich-dang.csv` và kế hoạch đã duyệt.

## Đăng video lên CMS (có từ 2026-12-11, PR #118)
1. **Tải file lên:** `cms op=media.upload args={"name":"reel.mp4","mime":"video/mp4","bytes":<số byte đúng của file>}`. Lấy số byte bằng `stat -c %s reel.mp4` (Git Bash). Lệnh trả về mã `M…` và một URL dùng trong 15 phút.
2. **Gửi file:** `curl -sS -X PUT -H "Content-Type: video/mp4" --data-binary @reel.mp4 "<URL>"`. Số byte phải đúng như đã khai, nếu không thì bị từ chối (403).
3. **Hoàn tất:** `cms op=media.finish args={"ref":"M…"}`. Sau đó `media.get` cho tới khi hết trạng thái đang chuyển đổi. Chỉ gọi `media.finish` cho đúng mã vừa nhận ở bước 1.
4. **Tạo bài:** `cms op=posts.create`: caption tiếng Anh, `media` = mã video, kênh `A1,A2` → `publish.check`. Facebook đăng thành video của trang, Instagram thành Reel; mỗi bài chỉ một video, không trộn với ảnh.
5. **Lên lịch:** có `projects\social-growth\DUYET.md` thì `publish.schedule` đúng giờ trong `lich-dang.csv`. Chưa có thì để nháp.

Giới hạn: video tối đa 300 MB, ảnh 15 MB, 20 lần tải mỗi giờ. Khi lệnh lỗi thì nhờ `@ai-operator` upload `reel.mp4` qua giao diện web (Library → Upload Media), rồi làm tiếp từ bước 4.

## Nâng cấp về sau (ai-coder tự làm khi team cần)
- Nhạc bằng AI: **ACE-Step 1.5** (MIT, không cần đăng nhập để tải). Nặng (khoảng 10 GB, 12–16 GB RAM), chạy CPU mất vài phút mỗi bài: đo thử một bản 30 giây trước khi dùng thường xuyên. Cài trong `F:\AI-local-workspace\tools\acestep\`.
- Giọng tiếng Việt: **VieNeu-TTS** (Apache-2.0), hoặc Piper giọng `vi_VN-vais1000-medium` (CC BY, cần ghi nguồn).
- Template mới (biểu đồ số liệu, trình chiếu ảnh, mô phỏng): thêm thư mục trong `templates\` kèm một dòng mô tả ở đây.
