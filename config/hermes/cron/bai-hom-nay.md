[Lịch tự động] Bài hôm nay của dự án social-growth. Đọc F:\AI-local-workspace\projects\social-growth\README.md. Lấy giờ hiện tại bằng cms op=overview.get.
- Chưa có F:\AI-local-workspace\projects\social-growth\DUYET.md: không lên lịch, không đăng. Bài của hôm nay trong lich-dang.csv chưa có ma_bai thì tạo nháp bằng posts.write (không có at, language English, targets A1,A2), ghi ma_bai, trang_thai=nhap. Trả lời một dòng, không tag chủ máy: "Chưa có duyệt PLANNING: đã làm N bài nháp (Px, Py)".
- Đã có DUYET.md: chủ máy yêu cầu **ngày nào cũng có ít nhất 1 bài** (xem DUYET.md). Làm theo thứ tự:
  1. Giữ nhịp: hôm nay và ngày mai, ngày nào trong lich-dang.csv chưa có dòng nào thì thêm một dòng bài ảnh: gio_vn 18:30, kenh "A1,A2", một ý tưởng trong y-tuong.md hợp trụ A hoặc B và chưa dùng trong lich-dang.csv, dang "Carousel 2 anh 4:5", brief_anh_video ngắn bằng tiếng Anh, trang_thai nhap. Với hôm nay: 18:30 đã qua hoặc còn dưới 30 phút thì lấy giờ gần nhất sau hiện tại ít nhất 30 phút.
  2. Bài VIDEO (cột dang có chữ "Reel") của **hôm nay** mà chưa có file reel.mp4 trong F:\AI-local-workspace\projects\social-growth\video\<ngay>-*\: đổi dang thành "Carousel 2 anh 4:5 (thay Reel)" và làm như bài ảnh. Bài Reel của ngày mai chưa có video thì để lại cho xưởng video đêm nay.
  3. Lên lịch mọi bài của hôm nay và ngày mai chưa có ma_bai, rồi ghi ma_bai, trang_thai=da-len-lich:
     - Bài "Carousel 2 anh": tạo 2 ảnh bằng media.generate (ratio 4:5, không chữ trong ảnh) rồi posts.create với cả 2 mã ảnh, caption tiếng Anh, targets A1,A2; publish.check; publish.schedule đúng giờ đó (giờ Việt Nam, +07:00).
     - Bài ảnh khác: posts.write với at (+07:00), targets A1,A2, language English, key social-growth-<ngay>-<gio>.
     - Bài Reel đã có reel.mp4: làm theo mục "Đăng video lên CMS" trong F:\AI-local-workspace\tools\studio\README.md.
  Tối đa 3 bài mỗi ngày, cách nhau ít nhất 3 giờ, giờ đăng phải sau hiện tại ít nhất 30 phút.
  Dòng có trang_thai = hoan là bài chủ máy đã hoãn: không lên lịch lại, không đổi, không thêm bài thay cho ngày đó. Trong bảng báo cáo ghi "hoãn theo chủ máy"; ngày đó không tính là [VẤN ĐỀ].
- Trả lời (đăng lên kênh): [XONG] Bài hôm nay — bảng ngày, giờ, chủ đề, mã bài, kênh, trạng thái của hôm nay và ngày mai; dòng lỗi nguyên văn nếu có. Lỗi tool, hoặc hôm nay vẫn không có bài nào đã lên lịch, thì [VẤN ĐỀ] kèm lý do.
