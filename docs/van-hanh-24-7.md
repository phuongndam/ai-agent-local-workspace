# Cho máy chạy team AI 24/7 (việc chủ máy tự làm một lần)

Team AI cần ba điều để tự chạy lại sau mọi sự cố: máy **tự bật** khi có điện lại, Windows **tự đăng nhập**, và Windows Update **không tự khởi động lại** giữa chừng. Phần còn lại (bật llama-server và gateway) do tác vụ "AI-local-team watchdog" lo: nó chạy lúc đăng nhập và mỗi 5 phút (`install\08-autostart.ps1`).

Máy này: bo mạch **ASRock EP2C602**, BIOS AMI P1.80, có chip quản trị từ xa (BMC/IPMI). Windows 11 Pro, tài khoản **Microsoft**. Hiện đang bật "chỉ cho đăng nhập bằng Windows Hello".

## 1. BIOS: máy tự bật khi có điện lại
1. Khởi động lại, bấm **F2** (hoặc **Del**) để vào BIOS.
2. Vào **Advanced → Chipset Configuration** (ở một số bản BIOS là **Advanced → South Bridge Configuration**). Tìm mục **Restore on AC/Power Loss** và chọn **Power On**. Chọn *Last State* cũng được: máy bật lại nếu lúc mất điện nó đang chạy.
3. **F10** để lưu và thoát.

Cách khác, không cần vào BIOS: trang web quản trị BMC (địa chỉ IP của cổng IPMI LAN) → *Server Power Control* / *Power Restore Policy* → **Always On**.

Thử lại: rút điện vài giây rồi cắm lại, máy phải tự lên.

## 2. Windows tự đăng nhập
Tài khoản Microsoft đang bật "chỉ đăng nhập bằng Windows Hello", nên phải tắt mục đó trước:
1. **Settings → Accounts → Sign-in options**: tắt *"For improved security, only allow Windows Hello sign-in for Microsoft accounts on this device"*.
2. Bấm **Win + R**, gõ `netplwiz`, Enter.
3. Bỏ dấu tích **"Users must enter a user name and password to use this computer"** → **Apply**.
4. Nhập **mật khẩu tài khoản Microsoft** (không phải mã PIN) hai lần → OK. Windows cất mật khẩu ở dạng mã hoá (LSA secret).
5. Khởi động lại để thử: Windows phải tự vào desktop, rồi khoảng 1–2 phút sau team tự chạy (xem `logs\watchdog.log`).

Đổi lại: ai bật được máy cũng vào thẳng tài khoản. Nếu máy để nơi người khác dùng được, khoá phòng hoặc khoá máy tay (Win + L) khi rời máy. Team vẫn chạy khi màn hình bị khoá, chỉ riêng ai-operator (điều khiển chuột, bàn phím) không thao tác được cho tới khi mở khoá.

Muốn tắt tự đăng nhập: chạy `netplwiz` và tích lại ô ở bước 3.

## 3. Windows Update không tự khởi động lại máy
Hiện giờ hoạt động (active hours) là 08:00–02:00, nên Windows được phép tự khởi động lại trong 02:00–08:00. Đó lại đúng giờ ca làm video (01:30) và ca lên lịch bài (05:30).

Cách đặt: mở **PowerShell (Run as administrator)** và chạy:
```powershell
$k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'
New-Item -Path $k -Force | Out-Null
Set-ItemProperty -Path $k -Name NoAutoUpdate -Type DWord -Value 0
Set-ItemProperty -Path $k -Name AUOptions -Type DWord -Value 3                     # tự tải, chờ chủ máy bấm cài
Set-ItemProperty -Path $k -Name NoAutoRebootWithLoggedOnUsers -Type DWord -Value 1 # đang có người đăng nhập thì không tự khởi động lại
gpupdate /force
```
Cùng cài đặt đó bằng giao diện: `gpedit.msc` → Computer Configuration → Administrative Templates → Windows Components → Windows Update → Manage end user experience:
- **Configure Automatic Updates** = Enabled, chọn *3 – Auto download and notify for install*;
- **No auto-restart with logged on users for scheduled automatic updates installations** = Enabled.

Sau đó tự cài bản cập nhật khi tiện, ví dụ mỗi Chủ nhật sau 21:00 (sau báo cáo tuần). Bỏ cài đặt: xoá khoá `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU` rồi `gpupdate /force`.

## 4. Giới hạn công suất GPU và kiểm tra bộ nguồn
Từ 11 đến 14/12 máy tắt đột ngột 4 lần. Lần nào cũng có Kernel-Power 41, BugcheckCode 0, không bấm nút nguồn, và hai lần xảy ra đúng lúc RTX 3090 chạy hết công suất. Nghi bộ nguồn tự ngắt khi card hút điện vọt lên (xem `docs\operations.md`, mục 25).
- **Giới hạn 280 W, giữ sau mỗi lần khởi động:** mở PowerShell bằng quyền Administrator, chạy một lần:
  ```powershell
  powershell -ExecutionPolicy Bypass -File F:\AI-local-workspace\install\10-gpu-power-limit.ps1
  ```
  Đổi mức: thêm `-Watts 250`. Bỏ giới hạn: thêm `-Remove`. Kiểm tra: `nvidia-smi --query-gpu=power.limit --format=csv`. Model gần như không chậm đi, vì tốc độ sinh chữ phụ thuộc băng thông bộ nhớ hơn là công suất.
- **Card MSI có 3 đầu 8-pin:** không có đầu chính hay đầu phụ, phải cắm đủ cả 3. Mỗi đầu nên đi một cáp PCIe riêng từ bộ nguồn, không dùng một cáp có 2 đầu cho 2 ổ trên card. Tuyệt đối không cắm cáp CPU (EPS 4+4, ghi "CPU"): chân 12V và mát của nó đảo so với cáp PCIe. Không dùng đầu chuyển từ Molex hay SATA.
- **Bộ nguồn:** RTX 3090 (370 W, kèm những cú vọt rất ngắn cao hơn nhiều), 2 Xeon (~230 W), bo mạch, RAM và ổ đĩa (~100 W). Nên dùng bộ nguồn tốt khoảng 1000 W, thấp nhất 850 W loại đời mới.

## 5. Nên có thêm
- **UPS** (bộ lưu điện) khoảng 1000–1500 VA, nếu chỗ đặt máy hay mất điện. Lần tắt máy lúc 13:19 ngày 11/12 không có màn hình xanh và không có lỗi phần cứng, giống mất điện hoặc treo cứng.
- Theo dõi: mở `logs\watchdog.log` xem lần cuối team được bật lại. Kênh ~ai-team mỗi ngày có tin số liệu lúc 23:00 và tin bài lúc 05:30. Thiếu hai tin này là máy hoặc team có vấn đề.
