import 'package:flutter/widgets.dart';

/// Nền tảng không có `env(safe-area-inset-*)`: không đệm gì thêm.
EdgeInsets readSafeAreaInsets() => EdgeInsets.zero;
