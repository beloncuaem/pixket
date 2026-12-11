import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;

import 'square_image_core.dart';

/// Tham số gửi qua isolate: compute() chỉ nhận một message.
typedef _SquareJob = ({Uint8List bytes, bool mirrorHorizontally});

Uint8List? _runSquareJob(_SquareJob job) =>
    cropToSquareBytes(job.bytes, mirrorHorizontally: job.mirrorHorizontally);

/// Cắt vuông trên mobile/desktop. Decode + encode mất ~1s với ảnh 12 MP nên chạy
/// trên isolate, nhờ animation của mống mắt sau khi chụp không bị giật.
Future<Uint8List?> squareBytes(
  Uint8List source, {
  bool mirrorHorizontally = false,
}) => compute(
  _runSquareJob,
  (bytes: source, mirrorHorizontally: mirrorHorizontally),
);
