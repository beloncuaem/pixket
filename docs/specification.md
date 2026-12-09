# Đặc tả ứng dụng Pixket

> Phiên bản app: **2.6.0+8** (khớp `AppInfo` và `pubspec.yaml`).
> Ngày đối chiếu: **09/12/2026**, commit `6ab084f`.
> Trạng thái: **đặc tả as-built** — mô tả đúng những gì mã nguồn đang làm, không phải
> danh sách mong muốn. Chỗ nào chưa được xác minh trên thiết bị/database thật được ghi rõ.

Tài liệu này là nguồn mô tả đầy đủ cho toàn bộ Pixket: kiến trúc, luồng người dùng,
từng màn hình, quy tắc dữ liệu, bảo mật, bản web/PWA và giới hạn đã biết.

---

## 1. Tổng quan

### 1.1 Mục tiêu

Pixket là nhật ký chi tiêu cá nhân dạng ảnh:

- Mở app là một **nhật ký ảnh kiểu Locket**: trang đầu là camera, các trang sau là
  ảnh của từng khoản chi, lướt dọc, mới nhất trước.
- Mỗi khoản chi có ảnh, số tiền, danh mục, mức độ cần thiết, ghi chú và thời điểm.
- Người dùng theo dõi tổng chi hôm nay/tuần/tháng, thống kê theo kỳ, đặt ngân sách
  tháng và nhận cảnh báo khi vượt 80%, 90%, 100%.
- Bạn bè (kết bạn hai chiều) được xem ảnh và thông tin từng khoản chi của nhau,
  nhưng **không** xem thống kê/tổng hợp trong giao diện.

### 1.2 Phạm vi nền tảng

| Nền tảng | Cách dùng | Ghi chú |
| --- | --- | --- |
| Android | APK build bởi GitHub Actions | Bản đầy đủ; camera live, thông báo hệ thống |
| Web/PWA | GitHub Pages, cài qua "Add to Home Screen" | Dùng được trên iOS/Android/desktop; **cần mạng** |
| iOS | Chỉ qua PWA, không có bản native/App Store | Không cần chứng chỉ, không cần cài lại |

Ứng dụng khoá hướng **dọc** (`portraitUp`). Không có chế độ khách, không có dữ liệu
tài chính ngoại tuyến.

### 1.3 Người dùng

- **Người dùng cá nhân**: đăng nhập bằng email/mật khẩu hoặc Google; chỉ thấy dữ liệu
  của mình.
- **Bạn bè**: hai tài khoản đã chấp nhận kết bạn; mỗi bên thấy ảnh và thông tin khoản
  chi của bên kia trong feed bạn bè.
- Không có vai trò quản trị, không có bảng điều khiển quản trị.

### 1.4 Nguyên tắc dữ liệu

- **Cloud-only**: khoản chi, danh mục, ngân sách, cảnh báo và ảnh nằm trên Supabase.
- Không lưu bản sao dữ liệu tài chính trên thiết bị; chỉ giữ:
  - cờ onboarding, theme, tuỳ chọn biểu đồ trong `shared_preferences`;
  - phiên đăng nhập do Supabase client quản lý;
  - ảnh nháp tạm trong lúc chụp/chọn ảnh;
  - cache ảnh đã tải (bị xoá khi đăng xuất).
- Mất mạng hoặc cloud lỗi: báo lỗi, **không** lưu khoản chi; không fallback SQLite.
- Tiền tệ hiển thị và nhập theo định dạng Việt Nam (VND, dấu chấm nhóm nghìn).

### 1.5 Ngôn ngữ giao diện

Bộ giao diện Pixel tự vẽ:

- `AppPalette` (ThemeExtension) là nguồn màu duy nhất, có theme sáng và tối.
- 63 glyph 16×16 vẽ bằng `CustomPainter`; không dùng `Icons.*` hay emoji.
- Font bundle offline: VT323 cho tiêu đề/số, Be Vietnam Pro cho nội dung.
- Panel viền cứng, bóng lệch không blur, vùng chạm tối thiểu 48 dp.
- Hiệu ứng thương hiệu luôn bật (bầu trời sao ở theme tối, phi thuyền khi chụp, sao lóe
  khi lưu), tôn trọng `MediaQuery.disableAnimations`. Chỉ toggle `chart_spend_ramp`
  trong Cài đặt.

---

## 2. Kiến trúc hệ thống

### 2.1 Thành phần

```text
Flutter (Android / Web)
  ├── Screens + widget Pixel
  ├── Riverpod StateNotifier (auth, expense, category, budget, statistics,
  │   priority, settings, theme, friends)
  ├── Repositories (Supabase + storage + shared_preferences)
  └── Seam nền tảng (camera, thông báo, lưu ảnh, draft store, cắt ảnh)
          │
          ▼
Supabase
  ├── Auth (email, Google, reset password)
  ├── PostgreSQL + Row Level Security
  └── Storage
      ├── expense-receipts (private, signed URL 1 giờ)
      └── avatars (public)
```

Không có backend riêng. Client dùng **anon/publishable key** từ `.env`; không bao giờ
dùng `service_role` trong app hay workflow.

### 2.2 Luồng dữ liệu

- Màn hình đọc state qua Riverpod, gọi notifier; notifier gọi repository; repository
  gọi Supabase.
- Lỗi mạng/RLS được repository chuyển thành `StateError` với thông báo tiếng Việt;
  UI hiển thị snackbar/banner và cho thử lại.
- Sau khi thêm/sửa/xoá/khôi phục khoản chi, app làm mới dashboard, ngân sách tháng
  hiện tại (kèm kiểm tra cảnh báo) và thống kê.
- Đăng nhập: nạp dashboard, danh mục, mức độ cần thiết, ngân sách.
- Đăng xuất: invalidate toàn bộ provider dữ liệu và xoá cache ảnh hoá đơn.

### 2.3 Cấu trúc mã nguồn chính

```text
lib/
├── main.dart                 # migration cài đặt cũ, Supabase, notifier, runApp
├── app.dart                  # MaterialApp + cổng onboarding/auth/reset/main
├── core/
│   ├── config/               # đọc .env, khởi tạo Supabase
│   ├── constants/            # AppInfo (2.6.0+8), nhãn mức độ
│   ├── icons/                # bảng 63 glyph pixel
│   ├── navigation/           # enum 4 khu vực
│   ├── platform/             # seam IO/web/stub: camera, notifier, gal, draft
│   ├── theme/                # AppPalette, AppTheme, text theme
│   └── utils/                # tiền, ngày, ảnh vuông, storage path, icon
├── data/
│   ├── database/             # migration một lần từ SQLite cũ
│   ├── models/               # Expense, Category, Budget, PriorityLevel, Friendship
│   └── repositories/         # auth, expense, category, budget, friend, profile...
├── providers/                # Riverpod StateNotifier
├── screens/
│   ├── main_screen.dart      # drawer + 4 khu vực + vuốt ngang
│   ├── onboarding/
│   ├── auth/
│   ├── camera/               # feed, camera, form, lưới ảnh, trang ảnh
│   ├── home/                 # tổng quan, lọc
│   ├── statistics/
│   ├── budget/
│   ├── categories/
│   ├── friends/
│   ├── settings/
│   └── trash/
└── widgets/
    ├── app_drawer.dart
    └── pixel/                # bộ kit giao diện dùng chung
```

### 2.4 Ranh giới nền tảng

Các plugin chỉ có trên mobile được nhốt sau conditional import:

- `photo_capture_io.dart` dùng `camera`; `photo_capture_web.dart` dùng `image_picker`;
  `photo_capture_stub.dart` cho nền tảng không hỗ trợ.
- `receipt_notifier_io.dart` dùng `flutter_local_notifications`;
  `receipt_notifier_web.dart` dùng Web Notifications API.
- `gallery_saver_io.dart` dùng `gal`; `gallery_saver_web.dart` tải tệp xuống trình duyệt.
- `local_draft_store_io.dart` ghi tệp tạm; bản web giữ draft trong bộ nhớ/phiên.

`test/unit/web_platform_boundary_test.dart` chốt: không file nào ngoài `*_io.dart` được
import `dart:io`, `camera`, `gal` hay `flutter_local_notifications`; `flutter build web`
một mình không bắt được lỗi loại này vì dart2js chỉ stub `dart:io`.

---

## 3. Khởi động, onboarding và điều hướng

### 3.1 Trình tự khởi động

1. `WidgetsFlutterBinding.ensureInitialized()`.
2. Ở bản release, tắt `debugPrint` để không rơi stack trace ra log.
3. Khoá hướng dọc.
4. `LegacySettingsMigration().run()`: đọc một lần database SQLite cũ (nếu có) để chép
   `onboarding_complete`, `theme_mode`, `chart_spend_ramp` sang `shared_preferences`.
5. `SupabaseConfig.initialize()`: đọc `.env`, khởi tạo Supabase, lưu lỗi cấu hình nếu có.
6. Khởi tạo `receiptNotifier`.
7. `runApp(ProviderScope(PixketApp()))`.

Nếu `.env` thiếu hoặc sai, app vẫn mở màn đăng nhập nhưng hiển thị panel cảnh báo cấu
hình; không crash.

### 3.2 Cổng màn hình

Thứ tự ưu tiên trong `decideHomeTarget`:

1. **Onboarding** nếu cờ `onboarding_complete` chưa bật.
2. **Đặt lại mật khẩu** nếu đang ở `recoveryMode` và đã xác thực.
3. **Đăng nhập** nếu chưa xác thực.
4. **Màn chính** nếu đã xác thực.

Trong lúc đọc cài đặt onboarding, hiển thị loading.

### 3.3 Onboarding

- 3 trang lướt ngang, mỗi trang một glyph pixel:
  1. "Chào mừng đến với Pixket" — ghi khoản chi bằng ảnh.
  2. "Đồng bộ an toàn trên Cloud" — ảnh và dữ liệu trên cloud, máy chỉ giữ đệm tạm.
  3. "Không vượt quá ngân sách" — cảnh báo một lần ở 80/90/100%.
- Nút **BỎ QUA** và **TIẾP TỤC/BẮT ĐẦU**.
- Khi hoàn tất:
  - **Android/mobile**: xin quyền camera, rồi xin quyền thông báo.
  - **Web**: không xin quyền camera upfront; gọi xin quyền thông báo nhưng **không
    await** (iOS Safari có thể không bao giờ trả về), sau đó hoàn tất onboarding ngay.
- Cờ onboarding lưu theo **thiết bị**, không theo tài khoản. Đăng xuất không hiện lại
  onboarding.

### 3.4 Màn hình chính

`MainScreen` không có thanh tab đáy. Có 4 khu vực:

| Khu vực | Nhãn | Nội dung |
| --- | --- | --- |
| `feed` | Nhật ký ảnh | Camera + feed ảnh dọc |
| `dashboard` | Tổng quan | Tổng chi, ngân sách, tìm/lọc, danh sách khoản chi |
| `statistics` | Thống kê | Tổng hợp và biểu đồ theo kỳ |
| `budget` | Ngân sách | Ngân sách tháng tổng và theo danh mục |

Chuyển khu vực bằng `AnimatedSwitcher` fade + scale 0.98→1 trong 180 ms
(`Duration.zero` khi giảm chuyển động).

### 3.5 Drawer

- Mở bằng nút 3 gạch ở góc trên trái của mọi màn chính, hoặc **vuốt ngang**:
  - tổng `dx` > 40 px hoặc vận tốc > 180 px/s;
  - ở khu vực CHỤP chỉ nhận vuốt trong dải mép trái 24 px để không tranh cử chỉ với
    `PageView` dọc của feed;
  - ba khu vực còn lại nhận vuốt ở toàn màn.
- Nội dung drawer:
  - thẻ hồ sơ: tên hiển thị, email, nút đăng xuất;
  - **KHÔNG GIAN**: 4 khu vực;
  - **TIỆN ÍCH**: Quản lý danh mục, Thùng rác, Cài đặt, Bạn bè;
  - công tắc giao diện tối;
  - trạng thái cloud và phiên bản app.
- Mục đang chọn có nền mint mờ, viền mint và glow nhẹ. Nền drawer có bầu trời sao ở
  theme tối.
- Chọn mục tiện ích sẽ đóng drawer rồi push màn hình tương ứng.

### 3.6 Các màn hình đẩy

Các màn hình con dùng nút back pixel và mở bằng `Navigator.push`:

- Quản lý danh mục
- Thùng rác
- Cài đặt
- Chỉnh hồ sơ
- Bạn bè
- Feed bạn bè
- Lưới ảnh
- Đăng ký

---

## 4. Xác thực

### 4.1 Trạng thái

`AuthStatus`: `initial`, `loading`, `authenticated`, `unauthenticated`, `error`.
State còn giữ `user`, `errorMessage`, `isConfigured`, `recoveryMode`.

Supabase client tự phát sự kiện đăng nhập/đăng xuất/khôi phục mật khẩu; app lắng nghe
để cập nhật state, không cần polling.

### 4.2 Đăng nhập email

- Trường Email, Mật khẩu; hiện cảnh báo nếu Supabase chưa được cấu hình.
- Validate email có `@`; màn đăng nhập **không** áp sàn 8 ký tự để không khoá tài khoản
  cũ có mật khẩu ngắn.
- Lỗi thường gặp được ánh xạ sang tiếng Việt:
  - `Invalid login credentials` → "Email hoặc mật khẩu không chính xác."
  - `Email not confirmed` → nhắc mở hộp thư xác nhận.
  - `Email rate limit exceeded` → nhắc đợi vài phút.
  - lỗi mạng → "Không thể kết nối máy chủ..."
  - lỗi khác ở bản release → "Đã xảy ra lỗi không xác định..."
- Đăng nhập thành công: app chuyển sang màn chính và nạp dữ liệu.

### 4.3 Đăng ký

- Trường: Họ và tên (bắt buộc), Email, Mật khẩu, Xác nhận mật khẩu.
- Chính sách mật khẩu dùng chung `PasswordPolicy`:
  - tối thiểu 8 ký tự;
  - không nằm trong danh sách mật khẩu phổ biến;
  - không toàn một ký tự lặp;
  - không phải dãy số tăng/giảm liên tiếp.
- `signUp` gửi kèm `full_name` vào metadata.
- Nếu Supabase bật "Confirm email", đăng ký trả về user nhưng chưa có session; app báo
  kiểm tra email để xác nhận rồi đăng nhập lại. Nếu đã có session, vào app ngay.
- Lỗi "User already registered" được trả lời trung tính để hạn chế dò tài khoản.

### 4.4 Google OAuth

- Trước khi mở trình duyệt, app gọi `GET /auth/v1/settings` (timeout 8 giây) và kiểm tra
  `external.google`. Nếu provider chưa bật, báo rõ thay vì để người dùng rơi vào trang
  JSON "Unsupported provider". Nếu bước kiểm tra lỗi mạng, app vẫn cho thử đăng nhập.
- Mobile dùng redirect `io.supabase.pixket://login-callback/` (khai báo trong
  `AndroidManifest.xml`).
- Web dùng redirect mặc định theo origin hiện tại.
- Khi mở trình duyệt, app hiện thông báo hoàn tất đăng nhập rồi quay lại; state không bị
  kẹt spinner nếu người dùng quay về mà chưa đăng nhập.

### 4.5 Quên và đặt lại mật khẩu

- "Quên mật khẩu?" mở sheet nhập email.
- `resetPasswordForEmail` dùng PKCE, redirect về deep link `login-callback`.
- Thông báo sau khi gửi luôn **trung tính**: "Nếu email này có tài khoản, chúng mình đã
  gửi link đặt lại mật khẩu..." — không xác nhận email có tồn tại hay không.
- Khi deep link mở app ở chế độ `passwordRecovery`, app ưu tiên màn **Đặt lại mật khẩu**
  dù đã có session.
- Màn đặt lại: mật khẩu mới + nhập lại, cùng `PasswordPolicy`; thành công thì thoát
  `recoveryMode`; hết hạn phiên thì báo bấm "Quên mật khẩu" lại.
- Màn đặt lại có nút **Hủy** để thoát chế độ khôi phục.

### 4.6 Đăng xuất

- Từ drawer hoặc Cài đặt; Cài đặt hỏi xác nhận.
- Gọi `signOut`, xoá user khỏi state, invalidate provider dữ liệu và xoá cache ảnh.
- Không xoá cờ onboarding/theme trên thiết bị.

### 4.7 Cấu hình bên ngoài

- Bật **Email** provider trong Supabase.
- Muốn Google: bật **Google**, cấu hình Client ID/Secret, allowlist redirect URL.
- Nếu bật "Confirm email", người dùng phải xác nhận trước khi đăng nhập.
- Web cần **Site URL** `https://beloncuaem.github.io/pixket/` và redirect URL
  `https://beloncuaem.github.io/pixket/**` (thêm `http://localhost:*` khi dev).
- Deep link Android cần giữ scheme `io.supabase.pixket`, host `login-callback`.

---

## 5. Nhật ký ảnh (feed)

### 5.1 Trang camera

- Trang 0 của `PageView` dọc là camera:
  - mobile: ô ngắm vuông 1:1 nằm giữa nền sao, nút chụp dấu `+`, nút thư viện, nút đổi
    camera trước/sau nếu có;
  - web: không có ống ngắm live; nút chụp mở `<input capture>` của trình duyệt qua
    `image_picker`, nút thư viện mở file picker. Có card hướng dẫn thay cho ống ngắm.
- Khi chụp/chọn ảnh:
  - ảnh được cắt ô vuông giữa, nén JPEG cạnh 1200 px, chất lượng 85;
  - path có marker `_sq.jpg`;
  - ảnh được lưu tạm vào draft store của thiết bị/phiên;
  - mở form thêm khoản chi.
- Chụp xong có hiệu ứng phi thuyền bay ngang; lưu thành công có 12 sao lóe tại nút lưu.
- Nếu camera lỗi/không mở được, màn hình hiện thông báo tiếng Việt và nút chọn ảnh từ
  thư viện.

### 5.2 Feed dọc

- `PageView` dọc: trang 0 là camera, các trang sau là các khoản chi **có ảnh**, sắp xếp
  mới nhất trước.
- Mỗi trang ảnh:
  - ảnh vuông 1:1 hoặc full-bleed;
  - panel thông tin: danh mục, mức độ cần thiết, số tiền, ghi chú (hoặc "Một khoảnh
    khắc chi tiêu" nếu trống), ngày giờ;
  - nút sửa, tải ảnh về máy, xoá;
  - chỉ số `i/n`.
- Sau khi lưu khoản chi mới, feed tự cuộn tới ảnh vừa tạo.
- Xoá khỏi feed là **xoá mềm**; snackbar có "Hoàn tác" trong 5 giây. Snackbar cũ bị ẩn
  trước khi hiện snackbar mới.
- Ảnh lỗi/không tải được hiển thị qua `PixelReceiptImage` với placeholder
  "Không tải được ảnh" và glyph `cloudOff`; không crash.

### 5.3 Lưới ảnh

- Nút lưới ở góc phải mở `FeedGridScreen`: lưới 3 cột, đủ số ảnh, tiêu đề đếm ảnh.
- Chạm một ảnh sẽ đóng lưới và nhảy đúng trang trong feed.

### 5.4 Hiển thị ảnh cloud

- Ảnh hoá đơn nằm trong bucket **private** `expense-receipts`.
- DB chỉ lưu path `<user_id>/<file>`; không lưu public URL.
- Khi đọc danh sách, app ký **signed URL hạn 1 giờ** (3600 giây) theo lô, gắn vào
  `displayImageUrl` chỉ để hiển thị trong phiên.
- Ảnh hiển thị qua `cached_network_image`; lỗi ký URL chỉ làm ảnh trống, không mất dữ
  liệu.
- Khi đăng xuất, cache ảnh bị xoá.

### 5.5 Ảnh legacy

- Ảnh cũ chưa có marker `_sq.jpg` được migration **lazy** khi mở dashboard: tối đa 5 ảnh
  mỗi lượt.
- Quy trình: tải signed URL → cắt vuông → upload object mới → `repointImage` cột
  `image_url` → nạp lại state → xoá object cũ.
- Nếu lỗi ở bất kỳ bước nào, bỏ qua ảnh đó và thử lại ở lượt sau.

### 5.6 Tải ảnh về máy

- Trang ảnh có nút tải. App ưu tiên signed URL; nếu chưa upload thì đọc bytes từ draft.
- Android/iOS ghi vào thư viện ảnh qua `gal`; web tải tệp xuống thư mục Downloads.
- Thiếu ảnh, thiếu quyền hoặc lỗi mạng đều có thông báo tiếng Việt.

---

## 6. Khoản chi

### 6.1 Trường dữ liệu

| Trường | Quy tắc |
| --- | --- |
| Ảnh | Bắt buộc khi tạo mới; không thể thay sau khi lưu |
| Ghi chú | Tuỳ chọn; lưu dạng text, có thể trống |
| Số tiền | Bắt buộc, > 0 VND; ô nhập tự chèn dấu chấm nhóm nghìn, chặn ký tự lạ, tối đa 12 chữ số |
| Thời điểm | Bắt buộc; không được ở tương lai, không xa quá 10 năm; có nút "Bây giờ" |
| Danh mục | Tuỳ chọn; không chọn thì tự xếp vào "Khác" |
| Mức độ cần thiết | 0 Thiết yếu, 1 Rất cần, 2 Cần vừa, 3 Chưa cần; mặc định 2 |

### 6.2 Tạo khoản chi

1. Người dùng chụp/chọn ảnh.
2. Form mở với ảnh xem trước 260×260.
3. Validate:
   - số tiền parse được và > 0;
   - thời điểm hợp lệ;
   - danh mục fallback "Khác" phải tồn tại.
4. Lưu:
   - ảnh được upload lên bucket private (nếu là draft cục bộ);
   - ghi dòng `expenses` với `user_id`, `caption`, `amount`, `category_id`, `priority`,
     `image_url`, `created_at`;
   - nếu ghi DB thất bại, xoá ảnh vừa upload (best-effort) để không để object mồ côi;
   - xoá draft khỏi thiết bị;
   - làm mới dashboard, ngân sách tháng hiện tại (kèm cảnh báo), thống kê;
   - hiện toast "Đã lưu khoản chi." và hiệu ứng sao lóe.
5. Nếu lỗi, giữ form và ảnh để người dùng thử lại; báo lỗi cụ thể nếu là `StateError`.

### 6.3 Sửa khoản chi

- Mở từ feed hoặc danh sách tổng quan.
- Sửa được ghi chú, số tiền, danh mục, mức độ, thời điểm.
- **Không** thay được ảnh; form hiển thị "Ảnh không thể thay đổi sau khi đã lưu."
- Lưu xong cập nhật lại toàn bộ số liệu liên quan.

### 6.4 Xoá và khôi phục

- Xoá thường là **xoá mềm**: đặt `deleted_at`, ẩn khỏi dashboard/feed/thống kê/ngân sách.
- Có thể hoàn tác ngay trên dashboard/feed trong 5 giây.
- Khoản đã xoá nằm trong Thùng rác; có thể khôi phục hoặc xoá vĩnh viễn.
- Xoá vĩnh viễn: xoá object ảnh trên storage, xoá cache ảnh, rồi xoá dòng DB.

---

## 7. Tổng quan (dashboard)

### 7.1 Thẻ tổng chi

- Hero: tổng chi **tháng này**.
- Ba stat tile: hôm nay, tuần này (từ thứ Hai), số khoản chi.
- Thẻ tiến độ ngân sách tháng:
  - chưa đặt ngân sách: hiện lời nhắc mở Ngân sách;
  - có ngân sách: tiến độ pixel, số đã chi, số còn lại; vượt mức hiện
    "QUÁ NGÂN SÁCH: X" màu danger.

### 7.2 Tìm kiếm và lọc

- Ô tìm kiếm theo ghi chú (ilike, không phân biệt hoa thường).
- Sheet lọc gồm:
  - khoảng ngày (từ 2020 đến hôm nay);
  - danh mục;
  - mức độ cần thiết;
  - khoảng số tiền min/max.
- Nút "Xóa lọc" trên header kết quả và trong sheet.
- Có chấm butter báo hiệu bộ lọc đang bật.

### 7.3 Danh sách khoản chi

- Nhóm theo ngày, mới nhất trước.
- Mỗi dòng: icon danh mục, tên danh mục, ghi chú, số tiền, giờ.
- Chạm để sửa; vuốt để chuyển vào thùng rác kèm hoàn tác.
- Kéo xuống để làm mới (đồng thời xoá bộ lọc và nạp lại tổng).
- Trạng thái rỗng: "Chưa có khoản chi nào" + nút mở camera; nếu đang lọc:
  "Không tìm thấy khoản chi" + nút xoá bộ lọc.
- Lỗi tải: banner "Không thể tải dữ liệu chi tiêu." + nút thử lại.

---

## 8. Thống kê

### 8.1 Kỳ xem

- 4 phân đoạn: Hôm nay, Tuần này, Tháng này, Năm nay.
- Nút lịch chọn khoảng ngày tuỳ chọn (từ 2020 đến hôm nay).
- Mặc định: tháng này, từ ngày 1 đến hôm nay.
- Tuần bắt đầu từ thứ Hai.

### 8.2 Nội dung

- Tổng chi của kỳ.
- **Theo danh mục**: biểu đồ tròn thật + hàng chú thích (màu, nhãn, %, số tiền).
- **Mức độ cần thiết**: 4 hàng nhãn + % + số tiền; không dùng thanh màu.
- **Theo ngày**: biểu đồ cột, mỗi cột in số tiền của ngày trên đầu; trục ngày có nhãn.
- **Nhận xét**:
  - tổng chi tiêu;
  - trung bình mỗi ngày;
  - danh mục chi nhiều nhất và %;
  - % chi tiêu thuộc "Chưa cần".
- Toggle `chart_spend_ramp` tô cột/progress theo bậc mức chi; tắt thì tô theo danh mục.
- Rỗng: "Chưa có dữ liệu trong khoảng này."
- Lỗi tải thống kê hiện trạng thái rỗng, không crash.

---

## 9. Ngân sách và cảnh báo

### 9.1 Phạm vi tháng

- Ngân sách lưu theo tháng `yyyy-MM`.
- Màn hình có nút tháng trước/tháng sau; mặc định tháng hiện tại.
- Mỗi tháng có tối đa một ngân sách **tổng** (`category_id IS NULL`) và mỗi danh mục
  tối đa một ngân sách.

### 9.2 Ngân sách tổng

- Nhập số tiền VND (formatter nhóm nghìn).
- Chỉ lưu khi số tiền ≥ tổng đã phân bổ cho danh mục; nếu thấp hơn, báo:
  "Ngân sách tổng không thể thấp hơn phần đã phân bổ..."
- Lưu 0 hoặc xoá = xoá ngân sách tổng của tháng.
- Hiển thị:
  - tiến độ đã chi / ngân sách;
  - % đã dùng;
  - "Còn lại: X" hoặc "QUÁ NGÂN SÁCH: X";
  - hàng điều chỉnh nhanh: nhập số tiền điều chỉnh + **CỘNG / TRỪ / XÓA**.
- Xoá ngân sách hỏi xác nhận; các khoản chi vẫn giữ nguyên.

### 9.3 Ngân sách theo danh mục

- Chỉ đặt được sau khi có ngân sách tổng.
- Tổng phân bổ không được vượt ngân sách tổng.
- Mỗi danh mục:
  - ô nhập hạn mức;
  - tiến độ đã chi;
  - "Còn lại" hoặc "QUÁ NGÂN SÁCH";
  - hàng CỘNG/TRỪ/XÓA như ngân sách tổng.
- Danh mục không có hạn mức vẫn hiện số đã chi.
- Giá trị 0 hoặc bỏ trống = xoá hạn mức danh mục.

### 9.4 Cảnh báo ngưỡng

- Ngưỡng: **80%, 90%, 100%**.
- Chỉ kiểm tra cho **tháng hiện tại**.
- Mỗi ngưỡng chỉ gửi một lần cho mỗi tháng; đánh dấu trong `budget_alerts`
  (`user_id`, `month`, `threshold`).
- Thứ tự: báo trước, đánh dấu sau; lỗi thông báo không chặn việc tải ngân sách.
- Android: thông báo hệ thống qua `flutter_local_notifications`.
- Web: Web Notifications API, chỉ hiện khi app đang mở và quyền đã được cấp. Không có
  push chạy nền.

---

## 10. Danh mục

- 8 danh mục hệ thống seed sẵn, dùng chung cho mọi người, `user_id IS NULL`:
  Ăn uống, Di chuyển, Mua sắm, Hóa đơn, Giải trí, Sức khỏe, Giáo dục, Khác.
- Danh mục hệ thống:
  - không sửa, không xoá trên UI;
  - vẫn hiện trong danh sách và có thể chọn khi tạo khoản chi.
- Danh mục cá nhân:
  - thêm mới với tên + icon pixel;
  - sửa tên/icon;
  - tên không được trùng (không phân biệt hoa thường) với danh mục hiện có của cùng
    người dùng hoặc danh mục hệ thống;
  - xoá hỏi xác nhận; các khoản chi thuộc danh mục đó được chuyển sang "Khác", ngân
    sách của danh mục bị xoá.
- Icon chọn từ lưới glyph 48 dp; mặc định `dotsThreeOutline` nếu không xác định.
- Danh sách sắp xếp: danh mục hệ thống trước, sau đó theo tên.

---

## 11. Thùng rác

- Hiển thị các khoản chi có `deleted_at` khác null, mới xoá trước.
- Mỗi dòng: ảnh, số tiền, ghi chú, danh mục, thời điểm xoá.
- **KHÔI PHỤC**: bỏ `deleted_at`, nạp lại dashboard/ngân sách/thống kê; báo thành công.
- **XÓA VĨNH VIỄN**: hỏi xác nhận, sau đó xoá object ảnh + cache + dòng DB.
- Rỗng: "Thùng rác đang trống."
- Lỗi tải: panel cảnh báo + nút thử lại.

---

## 12. Bạn bè

### 12.1 Kết bạn

- Kết bạn là **hai chiều**, có lời mời và chấp nhận:
  - trạng thái: `pending`, `accepted`, `declined`;
  - mỗi cặp chỉ có một dòng `friendships` theo chiều gửi.
- Gửi lời mời:
  - nhập email bạn bè;
  - RPC `find_user_by_email` tìm chính xác theo email (trim, không phân biệt hoa
    thường), loại chính mình;
  - nếu không tìm thấy, báo "Không tìm thấy người dùng với email này.";
  - nếu tìm thấy, chèn dòng `pending`.
- Lời mời đến:
  - danh sách lời mời `pending` mà mình là `addressee`;
  - hiển thị biệt danh/avatar nếu có;
  - **✓** chấp nhận, **×** từ chối (`declined`).
- Danh sách bạn bè:
  - các cặp `accepted` mà mình là một bên;
  - hiển thị avatar + biệt danh; chưa có biệt danh thì fallback "Bạn";
  - **×** huỷ kết bạn: xoá dòng friendship.
- Không có danh sách lời mời **đã gửi**, không có tìm kiếm người dùng ngoài email.

### 12.2 Feed bạn bè

- Nút "Xem ảnh bạn bè" mở feed dọc.
- Dữ liệu: tối đa **50** khoản chi mới nhất của tất cả bạn bè đã `accepted`, chưa xoá.
- Mỗi trang:
  - ảnh khoản chi (nếu có);
  - avatar + biệt danh tác giả;
  - danh mục;
  - ghi chú;
  - số tiền • mức độ cần thiết • ngày.
- Không hiển thị tổng chi, thống kê, ngân sách của bạn bè.
- Rỗng: "Chưa có ảnh bạn bè nào."

### 12.3 Quyền riêng tư

- Xem hồ sơ bạn bè qua view `friend_profiles`: chỉ trả về `id`, `nickname`, `avatar_url`
  của chính mình hoặc bạn bè đã `accepted`; không lộ email.
- RLS `expenses` cho phép bạn bè `accepted` đọc toàn bộ dòng khoản chi của nhau. Vì vậy
  việc ẩn thống kê/tổng chỉ là **giao diện**, không phải giới hạn dữ liệu — client có
  quyền đọc vẫn có thể tự tính tổng. Đây là giới hạn MVP đã chấp nhận.
- Storage `expense-receipts` có policy cho bạn bè đọc object theo folder `<uid>/...`.
- Avatar nằm trong bucket public `avatars`; ai có URL đều xem được, chấp nhận cho ảnh
  đại diện.

---

## 13. Hồ sơ

- Vào từ **Cài đặt → Chỉnh hồ sơ (avatar, biệt danh)**.
- **Đổi ảnh đại diện**:
  - chọn ảnh từ thư viện qua `image_picker`;
  - nén chất lượng 80;
  - upload lên `avatars/<user_id>/avatar.jpg` (upsert);
  - lưu path vào `profiles.avatar_url`;
  - hiển thị công khai qua public URL.
- **Đổi biệt danh**:
  - nhập text, trim;
  - không cho lưu chuỗi rỗng;
  - lưu vào `profiles.nickname`;
  - invalidate `profileProvider`.
- Tên hiển thị:
  - trong feed bạn bè/quản lý bạn bè: `nickname`, nếu trống hiển thị "Bạn";
  - trong app của chính mình (drawer/tổng quan/cài đặt): `full_name` từ metadata, nếu
    trống lấy phần trước `@` của email.
- Màn Cài đặt vẫn hiển thị avatar chữ cái đầu, không dùng ảnh đại diện; ảnh đại diện
  hiện trong màn chỉnh hồ sơ và các màn bạn bè.

---

## 14. Cài đặt

Bốn nhóm:

### 14.1 DỮ LIỆU

- Quản lý danh mục.
- Thùng rác.

### 14.2 GIAO DIỆN & BIỂU ĐỒ

- **Chế độ tối**: chip SÁNG/TỐI, đổi ngay và lưu vào `shared_preferences`.
- **Biểu đồ tô theo mức chi** (`chart_spend_ramp`): bật/tắt cách tô màu biểu đồ.

### 14.3 TÀI KHOẢN

- Đăng xuất, có hộp thoại xác nhận.

### 14.4 VỀ APP

- Tên Pixket, `Phiên bản 2.6.0 • PIXEL JOURNAL`.
- Ghi chú ảnh lưu bucket private, đọc qua đường dẫn ký tạm.

Ngoài ra, panel hồ sơ phía trên hiển thị tên, email, trạng thái kết nối Supabase.

---

## 15. Dữ liệu và bảo mật

### 15.1 Bảng PostgreSQL

| Bảng | Cột chính | Ràng buộc |
| --- | --- | --- |
| `profiles` | `id` (FK auth.users), `email`, `full_name`, `avatar_url`, `nickname`, `currency_code`, `created_at`, `updated_at` | 1-1 với user; trigger tạo khi đăng ký |
| `categories` | `id`, `user_id` (nullable), `name`, `icon`, `color_hex`, `is_default` | unique `(user_id, lower(name))` cho user; unique `lower(name)` cho hệ thống |
| `expenses` | `id`, `user_id`, `category_id`, `caption`, `amount`, `priority`, `image_url`, `created_at`, `updated_at`, `deleted_at` | `category_id` FK `ON DELETE SET NULL`; amount > 0; priority 0..3; caption không rỗng (constraint `NOT VALID`) |
| `budgets` | `id`, `user_id`, `category_id`, `month`, `amount` | month `yyyy-MM`; amount ≥ 0; unique `(user_id, month, category_id)`; unique tổng mỗi tháng |
| `budget_alerts` | `id`, `user_id`, `month`, `threshold`, `created_at` | unique `(user_id, month, threshold)` |
| `priority_levels` | `id`, `level_key`, `name`, `color_value`, `sort_order` | bảng hệ thống 4 dòng, client chỉ đọc |
| `friendships` | `id`, `requester_id`, `addressee_id`, `status`, `created_at` | status `pending/accepted/declined`; unique cặp hướng gửi |

Indexes chính: `expenses(user_id, deleted_at, created_at DESC)`,
`expenses(user_id, category_id)`, `budgets(user_id, month)`,
`friendships(requester_id)`, `friendships(addressee_id)`.

### 15.2 Row Level Security

| Đối tượng | Chính sách |
| --- | --- |
| `profiles` | select/update chính mình |
| `categories` | select nếu `user_id IS NULL` hoặc của mình; insert/update/delete của mình |
| `expenses` | ALL của mình; SELECT thêm cho bạn bè `accepted` |
| `budgets`, `budget_alerts` | ALL của mình |
| `priority_levels` | select cho authenticated |
| `friendships` | select nếu là một bên; insert nếu là requester; update nếu là addressee; delete nếu là một bên |
| `storage.objects` `expense-receipts` | owner insert/select/update/delete theo folder `<uid>/`; bạn bè `accepted` được select |
| `storage.objects` `avatars` | owner insert/update/delete; bucket public nên đọc công khai |

RLS được bật trên tất cả bảng public. Bảng tạm `_ct_category_dupes` dùng trong migration
bị thu hồi quyền và drop ngay sau đó.

### 15.3 View và RPC

- View `friend_profiles`: trả `id`, `nickname`, `avatar_url` của chính mình hoặc bạn bè
  đã `accepted`.
- RPC `find_user_by_email(p_email text)`:
  - `SECURITY DEFINER`, `search_path = public`;
  - trả `id`, `nickname`, `avatar_url`;
  - so khớp `lower(email) = lower(trim(p_email))`, loại chính mình;
  - chỉ cấp execute cho `authenticated`.

### 15.4 Storage

| Bucket | Public | Nội dung | Ghi chú |
| --- | --- | --- | --- |
| `expense-receipts` | Không | Ảnh hoá đơn | Path `<uid>/<file>`; signed URL TTL 3600 giây |
| `avatars` | Có | Ảnh đại diện | Path `<uid>/avatar.jpg`; upsert |

- Ảnh hoá đơn chỉ được ghi qua app; DB không lưu URL công khai.
- Ghi DB thất bại sau khi upload → app xoá object vừa upload.
- Khi xoá vĩnh viễn, object ảnh bị xoá trước dòng DB.
- Ảnh legacy dạng public URL cũ vẫn được client quy về storage path để đọc.

### 15.5 Quy tắc ảnh

- Mọi ảnh hoá đơn mới đều vuông 1:1, JPEG cạnh 1200 px, chất lượng 85.
- Marker `_sq.jpg` nằm trong path để phân biệt ảnh đã chuẩn hoá.
- Ảnh chưa chuẩn hoá được migration lazy tối đa 5 ảnh/lượt mở dashboard.
- Mọi hiển thị ảnh đi qua `PixelReceiptImage`; lỗi có placeholder, không crash.

### 15.6 Bí mật và cấu hình

- `.env` chỉ chứa `SUPABASE_URL` và `SUPABASE_ANON_KEY`.
- `.env` là asset bắt buộc để build; không commit.
- Không dùng service role key trong client hoặc workflow.
- Session đăng nhập do Supabase client lưu; trên mobile dùng secure storage.

---

## 16. Web/PWA

### 16.1 Mục tiêu và phạm vi

- Một codebase Flutter, build web tĩnh, host trên GitHub Pages.
- Cài được lên màn hình chính; chạy standalone.
- Đầy đủ tính năng như Android, trừ các giới hạn của trình duyệt.
- **Không** có offline data/cache Supabase/hàng đợi sync.

### 16.2 Build và deploy

- Lệnh build: `flutter build web --release --base-href /pixket/`.
- Workflow `deploy-pages.yml`:
  - chạy khi push `main` hoặc thủ công;
  - tạo `.env` từ secret `SUPABASE_URL`, `SUPABASE_ANON_KEY`;
  - `flutter analyze`;
  - `flutter test test/unit/web_platform_boundary_test.dart`;
  - build web với base href `/pixket/`;
  - upload artifact và deploy GitHub Pages.
- Workflow `build-web.yml` chạy thêm `flutter test --platform chrome test/web` trên CI
  (máy dev Windows/Edge không chạy được lệnh này).
- URL đã deploy: `https://beloncuaem.github.io/pixket/`.
- `web/index.html` có meta iOS (`apple-mobile-web-app-*`, apple-touch-icon) và
  `<base href="$FLUTTER_BASE_HREF">`.
- `web/manifest.json`: tên Pixket, `start_url: "."`, `display: standalone`,
  `orientation: portrait-primary`, icon 192/512 + maskable. Màu `background_color` và
  `theme_color` vẫn là `#0175C2` (màu Flutter mặc định), chưa đổi sang màu thương hiệu.
- Service worker do Flutter sinh, chỉ cache app shell; không cache dữ liệu Supabase.

### 16.3 Cài trên iOS

1. Mở URL bằng **Safari**.
2. Chia sẻ → **Add to Home Screen**.
3. Mở từ icon trên màn hình chính; app chạy standalone.
4. Đăng nhập lại/Google OAuth phụ thuộc cấu hình URL của Supabase.

Không cần Apple Developer Program, không cần chứng chỉ, không cần cài lại khi cập nhật.

### 16.4 Khác biệt so với Android

| Hành vi | Android | Web/PWA |
| --- | --- | --- |
| Ống ngắm camera | Live viewfinder | Không có; mở `<input capture>` của trình duyệt |
| Chọn ảnh | Thư viện hệ thống | File picker |
| Lưu ảnh | `gal` ghi thư viện ảnh | Tải tệp xuống thư mục Downloads |
| Thông báo ngân sách | Thông báo hệ thống | Web Notifications, chỉ khi app đang mở |
| Quyền camera | Xin ở onboarding | Trình duyệt hỏi khi bấm chụp |
| Dữ liệu ngoại tuyến | Không | Không |
| Cache | Ảnh + draft | Ảnh + draft trong phiên; browser có thể evict |

### 16.5 Giới hạn iOS PWA

- Không có push chạy nền; app đóng thì không nhận cảnh báo.
- Không có ống ngắm live; chụp qua camera hệ thống rồi chọn ảnh.
- Bộ nhớ/cache có thể bị hệ điều hành dọn; dữ liệu tài chính vẫn ở cloud.
- Đăng nhập Google có thể bị chặn nếu Supabase chưa allowlist origin PWA.
- Deep link đặt lại mật khẩu `io.supabase.pixket://...` là scheme Android; luồng đặt lại
  mật khẩu trên web chưa được xác minh.

### 16.6 Cấu hình URL bắt buộc

Trong Supabase **Authentication → URL Configuration**:

- **Site URL**: `https://beloncuaem.github.io/pixket/`
- **Redirect URLs**:
  - `https://beloncuaem.github.io/pixket/**`
  - `http://localhost:*` (khi dev)
  - `io.supabase.pixket://login-callback/` (Android)

Nếu thiếu, Google OAuth trên web quay về `localhost` hoặc báo redirect không hợp lệ —
đây là lỗi cấu hình, không phải lỗi app.

---

## 17. Kiểm thử và CI

### 17.1 Kết quả hiện tại

- `flutter analyze`: **No issues found!**
- `flutter test`: **451 passed, 10 skipped, 0 failed**.
- 10 bài skip là test sinh icon launcher (`PIXKET_GEN_ICONS=1`) và sinh ảnh demo
  (`PIXKET_GEN_SHOTS=1`), không chạy mặc định.

### 17.2 Phạm vi test

- **Unit**: model, formatter VND/ngày, giới hạn ngày, parse số, palette/glyph, feed
  helper, storage path, cắt ảnh vuông + migration, lưu ảnh, state ngân sách/thống
  kê/auth, ranh giới nền tảng web.
- **Widget**: onboarding, login/register/quên/đặt lại mật khẩu, dashboard, form khoản
  chi, camera/feed/lưới/trang ảnh, thống kê, ngân sách, danh mục, thùng rác, cài đặt,
  drawer, điều hướng chính, hiệu ứng pixel, kit pixel.
- **Độ bền hiển thị**: text scale 1.3× và viewport hẹp 360 dp; vùng chạm 48 dp.
- **Gate dọn dẹp**: `legacy_cleanup_test.dart` chặn quay lại `AppColors`, `Icons.*`,
  gradient, tab bar đáy, các widget cũ và `fl_chart`/`google_fonts`; `pubspec.yaml`
  phải khớp `AppInfo`.
- **Web**: kiểm tra cấu trúc import (`dart:io` chỉ trong `*_io.dart`) và test trình
  duyệt thật chạy trên CI.

### 17.3 CI/CD

| Workflow | Khi chạy | Việc làm |
| --- | --- | --- |
| `build-apk.yml` | push/PR `main`, thủ công | analyze + test, build APK release, đính kèm artifact |
| `build-web.yml` | push/PR `main`, thủ công | analyze + boundary test + web test + build web |
| `deploy-pages.yml` | push `main`, thủ công | build web và deploy GitHub Pages |
| `supabase-keepalive.yml` | theo lịch | gọi Supabase giữ project free tier hoạt động |

Máy phát triển hiện tại không có Android SDK/JDK, nên APK được build bởi CI.

---

## 18. Giới hạn đã biết và việc cần xác minh

### 18.1 Giới hạn sản phẩm (đã chấp nhận)

- Không có OCR; ảnh chỉ là tệp đính kèm.
- Không thay được ảnh của khoản chi đã lưu.
- Không có đồng bộ realtime hai chiều/xử lý xung đột nâng cao.
- Không có đăng nhập Apple/Facebook/provider khác.
- Không có chế độ khách, ngoại tuyến, hàng đợi sync.
- Xuất CSV đã bị gỡ từ bản 2.5.
- Không có push chạy nền trên web/PWA.
- Bạn bè đọc được toàn bộ dòng khoản chi qua RLS; ẩn thống kê chỉ ở UI.
- Bạn bè chỉ xem được 50 khoản chi mới nhất; không phân trang.
- Không có danh sách lời mời đã gửi; không có tìm kiếm người dùng ngoài email.
- Màn Bạn bè dùng một số component Material cơ bản, chưa đồng bộ hoàn toàn với bộ Pixel.

### 18.2 Chưa xác minh trên môi trường thật

- Google OAuth trên web: cần đặt Site URL/Redirect URLs đúng; hiện là lỗi cấu hình
  đang chờ người dùng sửa.
- Onboarding web trên iOS PWA: đã sửa để không await quyền thông báo, **chưa retest**
  trên thiết bị.
- Upload avatar bằng `image_picker` trên iOS PWA: chưa kiểm tra.
- Luồng bạn bè trên Supabase thật (gửi → nhận → chấp nhận → feed → huỷ): mới chạy SQL,
  chưa xác nhận đầy đủ bằng tay.
- Policy storage cho bạn bè đọc ảnh: cần kiểm tra bằng tài khoản thật.
- Đặt lại mật khẩu + deep link trên Android và web.
- Camera thật, cắt vuông, signed URL, lưu ảnh vào thư viện trên thiết bị.
- `flutter test --platform chrome test/web` không chạy được trên máy Windows/Edge hiện
  tại; phải chạy trong CI.

### 18.3 Điểm cần kiểm tra thêm

- UI cho phép **ghi chú trống**, nhưng `supabase_setup.sql` có constraint
  `expenses_caption_not_blank CHECK (length(trim(caption)) > 0) NOT VALID`. Constraint
  `NOT VALID` vẫn được áp cho dòng mới, nên cần xác minh việc lưu khoản chi không có
  ghi chú có thành công trên database thật hay không.
- Manifest PWA vẫn dùng màu `#0175C2` của Flutter thay vì màu thương hiệu.
- README và một số tài liệu cũ ghi signed URL hạn 24 giờ; mã hiện tại dùng **1 giờ**.

---

## 19. Phụ lục: đối chiếu yêu cầu

Các mã FR-01..FR-38 trong `docs/requirements.md` vẫn là danh sách yêu cầu gốc. Đặc tả
này bao phủ toàn bộ các mã đó, bổ sung các phần mới chưa có trong requirements:

- Đăng nhập Google preflight và ánh xạ lỗi.
- Onboarding không chặn trên web.
- Bạn bè: kết bạn hai chiều, feed 50 ảnh, avatar/nickname, RLS và storage policy.
- Hồ sơ: đổi avatar và biệt danh.
- PWA: manifest, deploy GitHub Pages, giới hạn iOS.
- Thay đổi signed URL TTL từ 24 giờ xuống 1 giờ.
- Kết quả test hiện tại 451 pass / 10 skip.

### Thuật ngữ

| Thuật ngữ | Nghĩa |
| --- | --- |
| Khoản chi | Một dòng `expenses` gồm ảnh + số tiền + danh mục + mức độ + thời điểm |
| Nhật ký ảnh | Feed dọc các khoản chi có ảnh |
| Mức độ cần thiết | 0 Thiết yếu, 1 Rất cần, 2 Cần vừa, 3 Chưa cần |
| Ngân sách tổng | Hạn mức tháng cho toàn bộ chi tiêu (`category_id IS NULL`) |
| Ngân sách danh mục | Hạn mức tháng cho một danh mục |
| Bạn bè | Cặp `friendships` đã `accepted` |
| Signed URL | URL tạm do Supabase Storage ký, hết hạn sau 1 giờ |
| PWA | Bản web cài lên màn hình chính |
| Cloud-only | Không có bản sao dữ liệu tài chính trên thiết bị |

### Mã nguồn tham chiếu

- `lib/app.dart`, `lib/main.dart`, `lib/screens/main_screen.dart`
- `lib/providers/`, `lib/data/repositories/`
- `lib/screens/` (onboarding, auth, camera, home, statistics, budget, categories,
  friends, settings, trash)
- `supabase_setup.sql` (mục 10 là phần bạn bè)
- `.github/workflows/deploy-pages.yml`, `build-web.yml`, `build-apk.yml`
- `docs/requirements.md`, `docs/project-structure.md`,
  `docs/superpowers/specs/2026-11-04-pwa-design.md`
