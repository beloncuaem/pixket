@Tags(['web'])
library;

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pixket/core/utils/square_image.dart';

Uint8List jpegOf(int w, int h) => img.encodeJpg(
  // `fill` là hàm top-level của package:image 4.x, không phải method của Image.
  img.fill(
    img.Image(width: w, height: h),
    color: img.ColorRgb8(200, 30, 30),
  ),
);

void main() {
  test('web squareBytes cắt đúng cạnh và trả JPEG hợp lệ', () async {
    final out = await squareBytes(jpegOf(2000, 1500));
    expect(out, isNotNull);
    final decoded = img.decodeImage(out!)!;
    expect(decoded.width, squareImageSide);
    expect(decoded.height, squareImageSide);
  });

  test('web squareBytes không phóng ảnh nhỏ hơn cạnh chuẩn', () async {
    final out = await squareBytes(jpegOf(300, 200));
    expect(out, isNotNull);
    final decoded = img.decodeImage(out!)!;
    expect(decoded.width, 200);
    expect(decoded.height, 200);
  });

  test('web squareBytes trả null cho bytes rác', () async {
    expect(await squareBytes(Uint8List.fromList([1, 2, 3, 4])), isNull);
  });

  test('web squareBytes lật ngang khi mirrorHorizontally (camera trước)', () async {
    final source = img.encodeJpg(
      () {
        final image = img.Image(width: 400, height: 300);
        img.fillRect(
          image,
          x1: 0,
          y1: 0,
          x2: 199,
          y2: 299,
          color: img.ColorRgb8(255, 0, 0),
        );
        img.fillRect(
          image,
          x1: 200,
          y1: 0,
          x2: 399,
          y2: 299,
          color: img.ColorRgb8(0, 0, 255),
        );
        return image;
      }(),
      quality: 100,
    );

    final normal = img.decodeImage((await squareBytes(source))!)!;
    final mirrored = img.decodeImage(
      (await squareBytes(source, mirrorHorizontally: true))!,
    )!;

    final mid = normal.height ~/ 2;
    expect(normal.getPixel(20, mid).r > normal.getPixel(20, mid).b, isTrue);
    expect(
      mirrored.getPixel(20, mid).b > mirrored.getPixel(20, mid).r,
      isTrue,
    );
  });
}
