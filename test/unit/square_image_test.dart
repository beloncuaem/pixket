import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:pixket/core/utils/square_image.dart';

Uint8List jpeg(int width, int height) =>
    img.encodeJpg(img.Image(width: width, height: height), quality: 90);

/// Nửa trái đỏ, nửa phải xanh: đủ bất đối xứng để test lật ngang nhìn ra.
Uint8List halfRedHalfBlue(int width, int height) {
  final image = img.Image(width: width, height: height);
  img.fillRect(
    image,
    x1: 0,
    y1: 0,
    x2: width ~/ 2 - 1,
    y2: height - 1,
    color: img.ColorRgb8(255, 0, 0),
  );
  img.fillRect(
    image,
    x1: width ~/ 2,
    y1: 0,
    x2: width - 1,
    y2: height - 1,
    color: img.ColorRgb8(0, 0, 255),
  );
  return img.encodeJpg(image, quality: 100);
}

void main() {
  group('isSquareImagePath', () {
    test('nhận marker của ảnh đã vuông', () {
      expect(isSquareImagePath('user-1/1710_204533_sq.jpg'), isTrue);
    });

    test('ảnh legacy không marker trả false', () {
      expect(isSquareImagePath('user-1/1710_204533.jpg'), isFalse);
      expect(isSquareImagePath(null), isFalse);
      expect(isSquareImagePath(''), isFalse);
    });
  });

  group('cropToSquareBytes', () {
    test('vuông lớn hơn cạnh chuẩn thì hạ về 1200', () {
      final out = cropToSquareBytes(jpeg(2000, 1500));
      expect(out, isNotNull);
      final decoded = img.decodeImage(out!);
      expect(decoded!.width, squareImageSide);
      expect(decoded.height, squareImageSide);
    });

    test('ảnh dọc cắt theo chiều rộng rồi hạ về cạnh chuẩn', () {
      final out = cropToSquareBytes(jpeg(1500, 2400));
      final decoded = img.decodeImage(out!);
      expect(decoded!.width, squareImageSide);
      expect(decoded.height, squareImageSide);
    });

    test('ảnh ngang cắt theo chiều cao, cạnh nhỏ hơn chuẩn thì giữ nguyên', () {
      final out = cropToSquareBytes(jpeg(1600, 900));
      final decoded = img.decodeImage(out!);
      expect(decoded!.width, 900);
      expect(decoded.height, 900);
    });

    test('ảnh nhỏ hơn cạnh chuẩn thì không phóng to', () {
      final out = cropToSquareBytes(jpeg(300, 200));
      final decoded = img.decodeImage(out!);
      expect(decoded!.width, 200);
      expect(decoded.height, 200);
    });

    test('bytes không giải mã được trả null để caller giữ ảnh gốc', () {
      expect(cropToSquareBytes(Uint8List.fromList([1, 2, 3, 4])), isNull);
    });

    test('mirrorHorizontally lật ngang sau khi cắt (camera trước)', () {
      final source = halfRedHalfBlue(400, 300);
      final normal = img.decodeImage(cropToSquareBytes(source)!)!;
      final mirrored = img.decodeImage(
        cropToSquareBytes(source, mirrorHorizontally: true)!,
      )!;

      final mid = normal.height ~/ 2;
      expect(normal.getPixel(20, mid).r > normal.getPixel(20, mid).b, isTrue);
      expect(
        normal.getPixel(normal.width - 20, mid).b >
            normal.getPixel(normal.width - 20, mid).r,
        isTrue,
      );
      // Bản lật: trái thành xanh, phải thành đỏ.
      expect(
        mirrored.getPixel(20, mid).b > mirrored.getPixel(20, mid).r,
        isTrue,
      );
      expect(
        mirrored.getPixel(mirrored.width - 20, mid).r >
            mirrored.getPixel(mirrored.width - 20, mid).b,
        isTrue,
      );
    });

    test('flipHorizontallyBytes đảo trái phải và giữ nguyên kích thước', () {
      final flipped = img.decodeImage(flipHorizontallyBytes(halfRedHalfBlue(400, 300))!)!;
      expect(flipped.width, 400);
      expect(flipped.height, 300);
      final mid = flipped.height ~/ 2;
      expect(flipped.getPixel(20, mid).b > flipped.getPixel(20, mid).r, isTrue);
      expect(
        flipped.getPixel(flipped.width - 20, mid).r >
            flipped.getPixel(flipped.width - 20, mid).b,
        isTrue,
      );
    });

    test('flipHorizontallyBytes trả null cho bytes rác', () {
      expect(flipHorizontallyBytes(Uint8List.fromList([1, 2, 3])), isNull);
    });
  });

  group('squareBytes (nền IO)', () {
    test('trả bytes vuông đúng cạnh squareImageSide cho ảnh to', () async {
      final out = await squareBytes(jpeg(2000, 1500));
      expect(out, isNotNull);
      final decoded = img.decodeImage(out!)!;
      expect(decoded.width, squareImageSide);
      expect(decoded.height, squareImageSide);
    });

    test('ảnh nhỏ hơn cạnh chuẩn vẫn vuông, không phóng lên', () async {
      final out = await squareBytes(jpeg(300, 200));
      final decoded = img.decodeImage(out!)!;
      expect(decoded.width, 200);
      expect(decoded.height, 200);
    });

    test('bytes rác trả null để caller giữ ảnh gốc', () async {
      expect(await squareBytes(Uint8List.fromList([1, 2, 3, 4])), isNull);
    });

    test('squareBytes cho kết quả giống hệt cropToSquareBytes', () async {
      final source = jpeg(1800, 1200);
      expect(await squareBytes(source), equals(cropToSquareBytes(source)));
    });
  });
}
