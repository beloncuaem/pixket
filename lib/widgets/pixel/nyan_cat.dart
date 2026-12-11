import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Mèo Nyan thật trích từ video mẫu: sprite sheet 8 frame
/// (`assets/images/nyan_sprite.png`, mỗi frame 124x64, nền trong suốt)
/// chạy ngang màn hình kéo theo dải cầu vồng 6 màu đúng màu trong video.
///
/// Chỉ để trang trí (IgnorePointer + không semantics). Tĩnh ở một khung
/// hình khi hệ thống yêu cầu reduced motion, đúng quy ước hiệu ứng của app.
class NyanCat extends StatefulWidget {
  const NyanCat({super.key, this.height = 96});

  final double height;

  @override
  State<NyanCat> createState() => _NyanCatState();
}

class _NyanCatState extends State<NyanCat>
    with SingleTickerProviderStateMixin {
  static const _frames = 8;
  static const _frameW = 124.0;
  static const _frameH = 64.0;

  /// Màu 6 sọc cầu vồng đo trực tiếp từ video mẫu ở x=400.
  static const _stripes = [
    Color(0xFFFE2A10),
    Color(0xFFFEA702),
    Color(0xFFFDF100),
    Color(0xFF2DE304),
    Color(0xFF029EFD),
    Color(0xFF7851FC),
  ];

  late final AnimationController _run = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
  );

  ui.Image? _sprite;

  @override
  void initState() {
    super.initState();
    _loadSprite();
  }

  Future<void> _loadSprite() async {
    final data = await rootBundle.load('assets/images/nyan_sprite.png');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    if (!mounted) {
      frame.image.dispose();
      return;
    }
    setState(() => _sprite = frame.image);
  }

  @override
  void dispose() {
    _run.dispose();
    _sprite?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.of(context).disableAnimations;
    if (still) {
      _run.stop(canceled: false);
    } else if (!_run.isAnimating) {
      _run.repeat();
    }

    return IgnorePointer(
      child: RepaintBoundary(
        child: SizedBox(
          height: widget.height,
          width: double.infinity,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return AnimatedBuilder(
                animation: _run,
                builder: (context, _) {
                  final progress = still ? 0.35 : _run.value;
                  final frameH = widget.height * 0.85;
                  final frameW = frameH * (_frameW / _frameH);
                  final catX = -frameW + (width + frameW) * progress;
                  // 8 mốc/giây chia đều cho 8 frame của sprite sheet.
                  final frame = still ? 0 : (progress * 56).floor() % _frames;

                  return CustomPaint(
                    painter: _NyanPainter(
                      sprite: _sprite,
                      frame: frame,
                      catX: catX,
                      frameW: frameW,
                      frameH: frameH,
                      centerY: widget.height / 2,
                      stripes: _stripes,
                    ),
                    size: Size(width, widget.height),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _NyanPainter extends CustomPainter {
  final ui.Image? sprite;
  final int frame;
  final double catX;
  final double frameW;
  final double frameH;
  final double centerY;
  final List<Color> stripes;

  const _NyanPainter({
    required this.sprite,
    required this.frame,
    required this.catX,
    required this.frameW,
    required this.frameH,
    required this.centerY,
    required this.stripes,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Dải cầu vồng từ mép trái tới mép trái của tart trong sprite
    // (150px nguồn / 620px frame), chiều cao đúng tỉ lệ trail trong video.
    final trailRight = catX + frameW * (150 / 620);
    final stripeH = frameH * (282 / 320) / stripes.length;
    final trailTop = centerY - stripeH * stripes.length / 2;
    final paint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < stripes.length; i++) {
      paint.color = stripes[i];
      canvas.drawRect(
        Rect.fromLTWH(0, trailTop + i * stripeH, trailRight, stripeH),
        paint,
      );
    }

    final image = sprite;
    if (image == null) return;
    final src = Rect.fromLTWH(frame * _NyanCatState._frameW, 0, 124, 64);
    final dst = Rect.fromLTWH(catX, centerY - frameH / 2, frameW, frameH);
    canvas.drawImageRect(
      image,
      src,
      dst,
      Paint()..filterQuality = FilterQuality.none,
    );
  }

  @override
  bool shouldRepaint(_NyanPainter old) =>
      old.sprite != sprite ||
      old.frame != frame ||
      old.catX != catX ||
      old.frameW != frameW ||
      old.frameH != frameH;
}
