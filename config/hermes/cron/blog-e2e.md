[Việc một lần] Kiểm tra đầu cuối tính năng blog mới của CMS. Chỉ gọi đúng các lệnh dưới đây, không gọi lệnh posts.* hay publish.* nào.
1. Gọi cms op=blog.sites (args {}). Giữ NGUYÊN VĂN kết quả.
2. Đọc file F:\AI-local-workspace\projects\cav-blog\2026-12-14-lighting-archviz.json. Lấy giờ hiện tại bằng cms op=overview.get. Gọi cms op=blog.save với:
   - site = id của site CAV Studio (provider local, url http://localhost:4490) lấy từ bước 1;
   - title và body lấy y nguyên từ file: không sửa, không thêm, không bớt ký tự nào, giữ nguyên mọi dòng trống và các dòng bắt đầu bằng "## ";
   - language = "en";
   - scheduledAt = giờ hiện tại + 30 phút, làm tròn lên phút, viết dạng YYYY-MM-DDTHH:MM+07:00 (giờ Việt Nam);
   - không gửi id, version (đây là bài mới).
   Giữ NGUYÊN VĂN kết quả.
3. Gọi cms op=blog.list với args {"site": "<id site ở bước 1>"}. Giữ NGUYÊN VĂN kết quả.
Ghi 3 kết quả nguyên văn vào F:\AI-local-workspace\projects\cav-blog\e2e-2026-12-14.md, mỗi bước một mục có tiêu đề "Bước 1/2/3", kèm giá trị scheduledAt đã gửi ở bước 2. Sau đó trả lời bằng đúng nội dung file đó. Lệnh nào lỗi thì chép nguyên văn lỗi và dừng.
