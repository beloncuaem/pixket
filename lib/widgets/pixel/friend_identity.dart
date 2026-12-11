import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import 'app_icon.dart';

/// Accent định danh của một người bạn, ổn định theo id trên mọi nền tảng.
///
/// Mint để dành cho "bạn" nên bạn bè chỉ nhận 5 màu còn lại. Hash tự viết
/// thay vì `String.hashCode`: hashCode của Dart không đảm bảo giống nhau giữa
/// VM và web.
Color friendAccent(String id, AppPalette palette) {
  final accents = [
    palette.rose,
    palette.peach,
    palette.butter,
    palette.sky,
    palette.violet,
  ];
  var hash = 0;
  for (final unit in id.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return accents[hash % accents.length];
}

/// Avatar pixel vuông: ảnh nếu có, chữ cái đầu nếu không.
class FriendAvatar extends StatelessWidget {
  final String name;
  final String? imageUrl;
  final Color accent;
  final double size;

  const FriendAvatar({
    super.key,
    required this.name,
    required this.accent,
    this.imageUrl,
    this.size = 32,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final trimmed = name.trim();
    final fallback = Center(
      child: Text(
        trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase(),
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: palette.onAccent,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: accent,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: palette.lineStrong, width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: imageUrl == null
                ? fallback
                : Image.network(
                    imageUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => fallback,
                  ),
          ),
        ),
      ),
    );
  }
}

/// Nhãn chủ sở hữu đặt trên ảnh: BẠN (mint) hay tên bạn bè (accent của họ).
///
/// Luôn nằm cùng ảnh để không ai nhầm ảnh của người khác với ảnh của mình,
/// kể cả khi panel thông tin chưa lọt vào màn hình.
class OwnerTag extends StatelessWidget {
  final String name;
  final String? avatarUrl;
  final Color accent;
  final bool isSelf;

  const OwnerTag({
    super.key,
    required this.name,
    required this.accent,
    this.avatarUrl,
    this.isSelf = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 3, 8, 3),
      decoration: BoxDecoration(
        color: palette.feedPanel.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: accent, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isSelf)
            AppIcon(name: 'user', size: 16, color: accent)
          else
            FriendAvatar(
              name: name,
              imageUrl: avatarUrl,
              accent: accent,
              size: 20,
            ),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: Text(
              (isSelf ? 'Bạn' : name).toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: palette.feedInk,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bốn ngoặc góc kiểu "khóa tín hiệu" đánh dấu ảnh của bạn bè.
///
/// Nhẹ hơn viền kín nên không đè ảnh hóa đơn, nhưng vẫn khác hẳn khung ảnh
/// của chính mình.
class CornerBrackets extends StatelessWidget {
  final Color color;
  final double length;
  final double thickness;

  const CornerBrackets({
    super.key,
    required this.color,
    this.length = 18,
    this.thickness = 4,
  });

  @override
  Widget build(BuildContext context) {
    Widget corner({required bool top, required bool left}) => Container(
      width: length,
      height: length,
      decoration: BoxDecoration(
        border: Border(
          top: top
              ? BorderSide(color: color, width: thickness)
              : BorderSide.none,
          bottom: top
              ? BorderSide.none
              : BorderSide(color: color, width: thickness),
          left: left
              ? BorderSide(color: color, width: thickness)
              : BorderSide.none,
          right: left
              ? BorderSide.none
              : BorderSide(color: color, width: thickness),
        ),
      ),
    );

    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(top: 0, left: 0, child: corner(top: true, left: true)),
          Positioned(top: 0, right: 0, child: corner(top: true, left: false)),
          Positioned(bottom: 0, left: 0, child: corner(top: false, left: true)),
          Positioned(
            bottom: 0,
            right: 0,
            child: corner(top: false, left: false),
          ),
        ],
      ),
    );
  }
}
