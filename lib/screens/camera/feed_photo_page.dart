import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/platform/local_draft_store.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/icon_helper.dart';
import '../../core/utils/save_to_gallery.dart';
import '../../core/utils/square_image.dart';
import '../../core/utils/storage_paths.dart';
import '../../data/models/category.dart';
import '../../data/models/expense.dart';
import '../../data/models/priority_level.dart';
import '../../widgets/pixel/app_icon.dart';
import '../../widgets/pixel/feed_hud.dart';
import '../../widgets/pixel/friend_identity.dart';
import '../../widgets/pixel/pixel_badge.dart';
import '../../widgets/pixel/pixel_receipt_image.dart';
import '../../widgets/pixel/pixel_star_field.dart';

/// Một trang ảnh trong nhật ký: ảnh vuông ở trên, panel thông tin trong suốt
/// ở dưới, một nền sao chạy liền toàn trang; không gì đè hay làm mờ ảnh.
class FeedPhotoPage extends StatelessWidget {
  final Expense expense;
  final Category? category;
  final PriorityLevel? priority;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  /// Vị trí hiện tại trong feed, chỉ để hiển thị "3/12"; null là ẩn.
  final int? photoIndex;
  final int? photoCount;

  const FeedPhotoPage({
    super.key,
    required this.expense,
    required this.onEdit,
    required this.onDelete,
    this.category,
    this.priority,
    this.photoIndex,
    this.photoCount,
  });

  Future<void> _saveToGallery(BuildContext context) async {
    // Bắt messenger trước khi chờ: BuildContext sau await không còn hợp lệ.
    final messenger = ScaffoldMessenger.of(context);
    // Gán trong cả `try` lẫn `catch` nên không để `final`: trình phân tích không
    // chứng minh được biến chỉ ghi một lần.
    String message;
    try {
      final error = await saveReceiptToGallery(
        signedUrl: expense.displayImageUrl,
        bytes: await _localReceiptBytes(expense.imagePath),
        name: 'pixket_${expense.id ?? DateTime.now().millisecondsSinceEpoch}',
      );
      message = error ?? 'Đã lưu ảnh vào thư viện.';
    } catch (_) {
      // Đường cùng: lỗi không gọi được tên (đọc draft hỏng, plugin chết giữa
      // chừng) vẫn phải để lại một câu trả lời — im lặng chính là lỗi mà vòng
      // review này bắt. Chuỗi này của bản cũ, giờ chỉ còn xuất hiện khi thật sự
      // không biết thủ phạm.
      message = 'Không lưu được ảnh về máy.';
    }
    messenger.showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final categoryName = category?.name ?? 'Khác';
    final priorityName = priority?.name ?? expense.priorityLabel;
    // Ảnh legacy chưa cắt mà ép cover sẽ mất hai bên, nên chỉ vuông mới cover.
    final fit = isSquareImagePath(expense.imagePath)
        ? BoxFit.cover
        : BoxFit.contain;
    final topInset = MediaQuery.of(context).padding.top;

    return ColoredBox(
      color: palette.feedBg,
      child: Stack(
        children: [
          // Một trường sao duy nhất phủ toàn trang: khoảng trống quanh ảnh
          // vuông, dải dưới HUD và cả panel dưới đều cùng nền sao liền mạch.
          // Ảnh đặc vẽ đè lên nên sao không bao giờ nằm sau nội dung ảnh.
          const Positioned.fill(child: PixelStarField()),
          Column(
            children: [
              SizedBox(height: topInset + feedHudBarHeight),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: PixelReceiptImage.fromExpense(
                              expense,
                              fit: fit,
                              radius: 4,
                              semanticLabel:
                                  'Ảnh khoản chi ${expense.caption.isEmpty ? expense.amount.toInt() : expense.caption}',
                            ),
                          ),
                          // Tag mint "BẠN": ảnh của mình không bao giờ mang màu
                          // của bạn bè, và ngược lại.
                          Positioned(
                            top: 8,
                            left: 8,
                            child: OwnerTag(
                              name: 'Bạn',
                              accent: palette.mint,
                              isSelf: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Panel trong suốt, không viền: nền sao full-bleed phía sau chạy
              // liền một mạch từ đỉnh trang xuống hết panel dưới.
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FeedCaptionPanel(
                        expense: expense,
                        categoryName: categoryName,
                        categoryGlyph: IconHelper.normalizeIconKey(
                          category?.icon ?? 'tag',
                        ),
                        priorityName: priorityName,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          PixelIconButton(
                            key: const ValueKey('feed-edit'),
                            icon: 'edit',
                            tooltip: 'Chỉnh sửa khoản chi',
                            onPressed: onEdit,
                            background: palette.feedPanel,
                            borderColor: palette.feedInk,
                            iconColor: palette.feedInk,
                          ),
                          const SizedBox(width: 8),
                          PixelIconButton(
                            key: const ValueKey('feed-download'),
                            icon: 'download',
                            tooltip: 'Tải ảnh về máy',
                            onPressed: () => _saveToGallery(context),
                            background: palette.feedPanel,
                            borderColor: palette.feedInk,
                            iconColor: palette.feedInk,
                          ),
                          const SizedBox(width: 8),
                          PixelIconButton(
                            key: const ValueKey('feed-delete'),
                            icon: 'trash',
                            tooltip: 'Chuyển vào thùng rác',
                            onPressed: onDelete,
                            background: palette.feedPanel,
                            borderColor: palette.feedInk,
                            iconColor: palette.feedInk,
                          ),
                          if (photoIndex != null && photoCount != null) ...[
                            const Spacer(),
                            Text(
                              '$photoIndex/$photoCount',
                              style: text.bodySmall?.copyWith(
                                color: palette.feedMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Bytes của ảnh còn nằm trên máy: handle draft hoặc đường dẫn legacy cạnh tệp
/// tạm của camera. null khi giá trị đang lưu là path Cloud — khi đó
/// `saveReceiptToGallery` tự lấy qua signed URL, dùng đúng phép thử
/// `storagePathOf` mà `expense_image_mapping` đã dùng để quyết định ký URL.
Future<Uint8List?> _localReceiptBytes(String? storedValue) async {
  final value = storedValue?.trim();
  if (value == null || value.isEmpty) return null;
  if (storagePathOf(value) != null) return null;
  return localDraftStore.readBytes(value);
}

/// Panel thông tin khoản chi phía dưới ảnh.
class FeedCaptionPanel extends StatelessWidget {
  final Expense expense;
  final String categoryName;
  final String priorityName;
  final String categoryGlyph;

  const FeedCaptionPanel({
    super.key,
    required this.expense,
    required this.categoryName,
    required this.priorityName,
    this.categoryGlyph = 'tag',
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final caption = expense.caption.trim();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: PixelBadge(
                glyph: categoryGlyph,
                label: categoryName,
                accent: palette.accentForCategory(categoryName),
                ink: palette.feedInk,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: PixelBadge(
                glyph: 'sparkle',
                label: priorityName,
                accent: palette.priorityColor(expense.priority),
                ink: palette.feedInk,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            CurrencyFormatter.format(expense.amount),
            style: text.displaySmall?.copyWith(
              color: palette.feedInk,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          caption.isEmpty ? 'Một khoảnh khắc chi tiêu' : caption,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: text.titleMedium?.copyWith(color: palette.feedInk),
        ),
        const SizedBox(height: 4),
        Text(
          '${DateFormatter.formatDate(expense.createdAt)} • ${DateFormatter.formatTime(expense.createdAt)}',
          style: text.bodySmall?.copyWith(color: palette.feedMuted),
        ),
      ],
    );
  }
}
