import 'package:flutter_test/flutter_test.dart';
import 'package:pixket/core/utils/auth_redirect.dart';

void main() {
  group('authRedirectUrl', () {
    test('web: giữ nguyên URL app đang chạy (GitHub Pages có subpath)', () {
      expect(
        authRedirectUrl(
          isWeb: true,
          baseUri: Uri.parse('https://beloncuaem.github.io/pixket/'),
        ),
        'https://beloncuaem.github.io/pixket/',
      );
    });

    test('web: giữ cổng của dev server local', () {
      expect(
        authRedirectUrl(
          isWeb: true,
          baseUri: Uri.parse('http://localhost:8123/'),
        ),
        'http://localhost:8123/',
      );
    });

    test('web: bỏ query và fragment thừa', () {
      expect(
        authRedirectUrl(
          isWeb: true,
          baseUri: Uri.parse(
            'https://beloncuaem.github.io/pixket/?code=abc#access_token=x',
          ),
        ),
        'https://beloncuaem.github.io/pixket/',
      );
    });

    test('mobile: luôn dùng deep link đã khai báo trong AndroidManifest', () {
      expect(
        authRedirectUrl(
          isWeb: false,
          baseUri: Uri.parse('file:///data/app/base.apk'),
        ),
        'io.supabase.pixket://login-callback/',
      );
    });
  });
}
