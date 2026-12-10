/// Deep link mà AndroidManifest.xml khai báo cho mobile (`io.supabase.pixket`).
const String mobileAuthDeepLink = 'io.supabase.pixket://login-callback/';

/// URL quay về sau khi xác thực xong (OAuth Google, email khôi phục mật khẩu).
///
/// Trên web phải là chính địa chỉ app đang chạy: truyền `null` thì Supabase
/// dùng Site URL của project, và người dùng bị đá về localhost sau khi đăng
/// nhập Google. Query/fragment bị bỏ vì URL callback không mang state của
/// trang trước.
String authRedirectUrl({required bool isWeb, required Uri baseUri}) =>
    isWeb
        ? '${baseUri.origin}${baseUri.path}'
        : mobileAuthDeepLink;
