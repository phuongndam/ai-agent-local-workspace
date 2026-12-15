[Việc theo tin chủ máy lúc 21:32 ngày 15/12 trên ~ai-team; tin đến khi gateway đang tắt nên bạn chưa nhận được] Nguyên văn tin của chủ máy:
"tôi cần bạn tìm kiếm các aparment xung quanh khu vực này Apartment houston texas , có những căn apartment nào , tôi cần bạn thu thập thông tin bao gồm ( email contact, phone number, website ) , để từ đó đanh giá về website, google map review có tích cực hay tiêu cực , RANKING của các apartmetn trong khu vực so sánh với nhau chênh lệnh ra sao , các website có Form contact submit hoạt động tốt -> các email yêu cầu trên website có được phản hồi lại email submit hay không ? Trong thời gian bao lâu ,etc... Tạo thành một file Excel , sáng ngày mai tôi cần bạn gửi ( nghĩa là 10 tiếng nửa )"

Cách làm:
- Khu vực: Houston, Texas. Chọn khoảng 30–40 khu apartment (complex) có website riêng, ưu tiên các khu trung tâm (Downtown, Midtown, Montrose, Galleria / Uptown, Medical Center, Heights). Ghi rõ đã chọn khu vực nào và vì sao.
- Mỗi khu thu thập: tên, địa chỉ, khu vực, website, số điện thoại leasing office, email liên hệ (chỉ email công khai của doanh nghiệp trên website hoặc trang chính thức, không lấy email cá nhân của nhân viên), điểm Google Maps và số lượt review.
- Tóm tắt review: chủ yếu tích cực hay tiêu cực, 2–3 ý khen và 2–3 ý chê thường gặp. Không đọc được Google Maps thì dùng điểm hiện trên kết quả Google Search, apartments.com hoặc Yelp, và ghi rõ nguồn. Gặp CAPTCHA thì bỏ qua, không vượt.
- Đánh giá website, chấm 1–5 kèm lý do: có HTTPS, tốc độ tải cảm nhận, xem tốt trên điện thoại, có giá và floor plan, có nộp hồ sơ online hay đặt lịch xem nhà, có chat.
- Form liên hệ: mở trang có form, ghi lại có form hay không, các ô bắt buộc, có CAPTCHA không, trang có báo lỗi không. **KHÔNG bấm gửi form và không gửi email nào**: gửi thử để đo thời gian phản hồi là gửi tin thật tới doanh nghiệp, phải chờ chủ máy quyết dùng email nào, nội dung gì. Cột "Phản hồi form" ghi: "chưa gửi, chờ chủ máy duyệt".
- RANKING: điểm tổng (gợi ý: Google rating 40%, số review 20%, website 25%, liên hệ dễ 15%), xếp hạng từ cao xuống thấp, kèm chênh lệch giữa các khu.
- Không bịa: thông tin nào không tìm được thì để trống và ghi "không tìm thấy". Ghi nguồn (link) cho mỗi khu.

Kết quả là file Excel F:\AI-local-workspace\research\houston-apartments-2026-12-16.xlsx, tạo bằng Python openpyxl, gồm 3 sheet:
1. "Danh sach": mỗi khu một dòng, đủ các cột trên.
2. "Xep hang": hạng, tên, điểm tổng, điểm thành phần.
3. "Ghi chu & nguon": cách chấm điểm, khu vực đã chọn, giới hạn (ví dụ: chưa gửi form), link nguồn.
Mở lại file kiểm tra đủ 3 sheet trước khi báo xong. Hạn chót 07:00 ngày 16/12; làm xong sớm thì báo sớm.

Không gọi lệnh posts.* hay publish.* của CMS.
Câu trả lời cuối của bạn được đăng lên kênh ~ai-team: 8–12 dòng tóm tắt (số khu, top 5, nhận xét chính) và đường dẫn file. Không tag ai.
