import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

/// Đọc `env(safe-area-inset-*)` bằng một div dò ẩn: CSS là nơi duy nhất trình
/// duyệt trả các giá trị này, JavaScript không có API đọc trực tiếp.
EdgeInsets readSafeAreaInsets() {
  final body = web.document.body;
  if (body == null) return EdgeInsets.zero;

  final probe = web.document.createElement('div') as web.HTMLDivElement;
  probe.style
    ..position = 'fixed'
    ..top = '0'
    ..left = '0'
    ..width = '0'
    ..height = '0'
    ..visibility = 'hidden'
    ..pointerEvents = 'none';
  // Một shorthand thay vì bốn setProperty: giá trị env() do CSS phân giải.
  probe.style.padding =
      'env(safe-area-inset-top) env(safe-area-inset-right) '
      'env(safe-area-inset-bottom) env(safe-area-inset-left)';
  body.append(probe);

  final style = web.window.getComputedStyle(probe);
  double read(String name) =>
      double.tryParse(
        style.getPropertyValue(name).replaceAll('px', '').trim(),
      ) ??
      0;
  final insets = EdgeInsets.fromLTRB(
    read('padding-left'),
    read('padding-top'),
    read('padding-right'),
    read('padding-bottom'),
  );
  probe.remove();
  return insets;
}
