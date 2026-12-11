import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import 'app_icon.dart';

/// Mèo Nyan pixel chạy ngang màn hình kéo theo dải cầu vồng 6 màu.
///
/// Chỉ để trang trí (IgnorePointer + không semantics). Tĩnh ở một khung hình
/// khi hệ thống yêu cầu reduced motion, đúng quy ước hiệu ứng của app.
class NyanCat extends StatefulWidget {
  const NyanCat({super.key, this.height = 96});

  final double height;

  @override
  State<NyanCat> createState() => _NyanCatState();
}

class _NyanCatState extends State<NyanCat>
    with SingleTickerProviderStateMixin {
  late final AnimationController _run = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
  );

  @override
  void dispose() {
    _run.dispose();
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
                  final catSize = widget.height * 0.8;
                  final catX = -catSize + (width + catSize) * progress;
                  // Nhún hai bậc rời nhau cho đúng chất pixel, không nội suy mượt.
                  final bob = (progress * 28).floor().isEven ? 0.0 : 2.0;

                  return Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _TrailPainter(
                            accents: context.palette.accents,
                            catX: catX,
                            catSize: catSize,
                            centerY: widget.height / 2,
                          ),
                        ),
                      ),
                      Positioned(
                        left: catX,
                        top: (widget.height - catSize) / 2 + bob,
                        child: AppIcon(
                          name: 'nyanCat',
                          size: catSize,
                          color: context.palette.rose,
                          secondary: context.palette.feedMuted,
                        ),
                      ),
                    ],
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

/// Dải cầu vồng 6 dải màu phía sau mèo, dài đúng tới vị trí mèo.
class _TrailPainter extends CustomPainter {
  final List<Color> accents;
  final double catX;
  final double catSize;
  final double centerY;

  const _TrailPainter({
    required this.accents,
    required this.catX,
    required this.catSize,
    required this.centerY,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (catX <= 0 || accents.isEmpty) return;
    final paint = Paint()..style = PaintingStyle.fill;
    final stripe = catSize / 12;
    final top = centerY - (accents.length * stripe) / 2;
    for (var i = 0; i < accents.length; i++) {
      paint.color = accents[i];
      canvas.drawRect(
        Rect.fromLTWH(0, top + i * stripe, catX, stripe),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_TrailPainter old) =>
      old.catX != catX || old.accents != accents || old.catSize != catSize;
}
