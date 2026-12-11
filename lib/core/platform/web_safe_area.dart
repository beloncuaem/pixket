import 'package:flutter/widgets.dart';

import 'web_safe_area_stub.dart'
    if (dart.library.js_interop) 'web_safe_area_web.dart' as impl;

/// Safe-area thật của trình duyệt. Engine Flutter web 3.47.6 không đọc
/// `env(safe-area-inset-*)` (không có xử lý nào trong SDK), nên iOS PWA tràn
/// dưới status bar vẫn nhận MediaQuery.padding = 0.
EdgeInsets webSafeAreaInsets() => impl.readSafeAreaInsets();

/// Gộp inset web vào MediaQuery để SafeArea của toàn app hoạt động đúng
/// trên iPhone PWA. Nền tảng khác nhận EdgeInsets.zero nên không đổi gì.
MediaQueryData applyWebSafeArea(MediaQueryData data) {
  final insets = webSafeAreaInsets();
  if (insets == EdgeInsets.zero) return data;
  return data.copyWith(
    padding: data.padding + insets,
    viewPadding: data.viewPadding + insets,
  );
}
