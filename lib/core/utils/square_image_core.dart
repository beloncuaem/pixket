import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Cạnh ô vuông chuẩn hoá. Đủ nét cho màn điện thoại nhưng vẫn rẻ hơn ảnh
/// full-screen vài lần về dung lượng trong bucket.
const int squareImageSide = 1200;

const int squareImageQuality = 85;

/// Hậu tố vừa đặt tên tệp tạm sau khi cắt, vừa là marker trong path object ở
/// Supabase, nên không cần thêm cột nào để biết ảnh nào đã vuông.
const String squareImageSuffix = '_sq.jpg';

bool isSquareImagePath(String? path) =>
    path != null && path.endsWith(squareImageSuffix);

/// Cắt ô vuông giữa của [bytes] rồi mã hoá JPEG. Trả null khi không giải mã
/// được (HEIC thô, tệp hỏng) để caller giữ nguyên ảnh gốc thay vì mất ảnh.
///
/// [mirrorHorizontally] lật ngang kết quả sau khi cắt: camera trước của plugin
/// trả ảnh đã soi gương trong khi preview thì không, nên ảnh lưu phải được lật
/// lại cho khớp những gì người dùng đã thấy.
Uint8List? cropToSquareBytes(
  Uint8List bytes, {
  bool mirrorHorizontally = false,
}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;

  // EXIF orientation phải được bake trước khi cắt: ảnh camera dựng đứng vẫn
  // khai width>height nên nếu cắt theo metadata sẽ cắt sai trục.
  final baked = img.bakeOrientation(decoded);
  final side = math.min(baked.width, baked.height);
  if (side <= 0) return null;

  final cropped = img.copyCrop(
    baked,
    x: (baked.width - side) ~/ 2,
    y: (baked.height - side) ~/ 2,
    width: side,
    height: side,
  );
  final scaled = side > squareImageSide
      ? img.copyResize(cropped, width: squareImageSide, height: squareImageSide)
      : cropped;

  // Lật sau khi cắt: ô vuông ở tâm nên lật-trước-rồi-cắt cũng cho cùng kết
  // quả, mà lật ảnh đã thu nhỏ thì rẻ hơn.
  final finalImage = mirrorHorizontally ? img.flipHorizontal(scaled) : scaled;

  return img.encodeJpg(finalImage, quality: squareImageQuality);
}

/// Lật ngang một ảnh JPEG đã chuẩn hoá (dùng cho nút "LẬT ẢNH" thủ công khi
/// không thể biết ảnh đến từ camera trước hay sau, ví dụ trên web).
/// Trả null khi không giải mã được, giống [cropToSquareBytes].
Uint8List? flipHorizontallyBytes(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  final baked = img.bakeOrientation(decoded);
  return img.encodeJpg(img.flipHorizontal(baked), quality: squareImageQuality);
}
