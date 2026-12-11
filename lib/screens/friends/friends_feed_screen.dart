import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/supabase_config.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/icon_helper.dart';
import '../../core/utils/square_image.dart';
import '../../data/models/category.dart';
import '../../data/models/expense.dart';
import '../../data/models/friendship.dart';
import '../../providers/category_provider.dart';
import '../../providers/friend_provider.dart';
import '../../widgets/pixel/app_icon.dart';
import '../../widgets/pixel/feed_hud.dart';
import '../../widgets/pixel/friend_identity.dart';
import '../../widgets/pixel/pixel_badge.dart';
import '../../widgets/pixel/pixel_button.dart';
import '../../widgets/pixel/pixel_empty_state.dart';
import '../../widgets/pixel/pixel_loading.dart';
import '../../widgets/pixel/pixel_panel.dart';
import '../../widgets/pixel/pixel_receipt_image.dart';
import '../../widgets/pixel/pixel_star_field.dart';
import 'friends_manage_screen.dart';

/// Dòng ảnh bạn bè kiểu Locket: dọc, có rail lọc theo từng người.
///
/// Mọi trang đều mang tín hiệu chủ sở hữu (tag trên ảnh + hàng tác giả cạnh số
/// tiền) và là read-only: không có nút sửa/xoá/tải như feed của chính mình.
class FriendsFeedScreen extends ConsumerStatefulWidget {
  const FriendsFeedScreen({super.key});

  @override
  ConsumerState<FriendsFeedScreen> createState() => _FriendsFeedScreenState();
}

class _FriendsFeedScreenState extends ConsumerState<FriendsFeedScreen> {
  String? _selectedFriendId;

  Future<void> _openManage() => Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => const FriendsManageScreen()),
  );

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final feed = ref.watch(friendsFeedProvider);
    final friends =
        ref.watch(friendsProvider).valueOrNull ?? const <FriendProfile>[];
    final profileMap = {for (final f in friends) f.id: f};
    final categories = ref.watch(categoryProvider).categories;
    final categoryMap = {
      for (final c in categories)
        if (c.id != null) c.id!: c,
    };
    // Bạn bị xoá khỏi danh sách trong lúc đang lọc thì quay về "Tất cả",
    // không kẹt ở màn trống không có lối ra.
    final selectedId =
        _selectedFriendId != null &&
            profileMap.containsKey(_selectedFriendId)
        ? _selectedFriendId
        : null;
    final selectedFriend = selectedId == null ? null : profileMap[selectedId];
    final topInset = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: palette.feedBg,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Stack(
          children: [
            const Positioned.fill(child: PixelStarField()),
            Column(
              children: [
                SizedBox(height: topInset + feedHudBarHeight),
                if (friends.isNotEmpty)
                  _FriendFilterRail(
                    friends: friends,
                    selectedId: selectedId,
                    onSelected: (id) => setState(() => _selectedFriendId = id),
                  ),
                Expanded(
                  child: feed.when(
                    loading: () => _Loading(palette: palette),
                    error: (error, _) => _Error(
                      palette: palette,
                      onRetry: () => ref.invalidate(friendsFeedProvider),
                    ),
                    data: (items) {
                      if (friends.isEmpty) {
                        return PixelEmptyState(
                          glyph: 'user',
                          title: 'Chưa có bạn bè',
                          message:
                              'Mời bạn bằng email để cùng xem ảnh chi tiêu.',
                          actionLabel: 'KẾT NỐI BẠN BÈ',
                          onAction: _openManage,
                        );
                      }
                      final visible = selectedId == null
                          ? items
                          : items
                                .where((e) => e.authorId == selectedId)
                                .toList();
                      if (visible.isEmpty) {
                        return PixelEmptyState(
                          glyph: 'holocam',
                          title: 'Chưa có ảnh',
                          message: selectedFriend == null
                              ? 'Khi bạn bè chụp khoản chi, ảnh sẽ xuất hiện ở đây.'
                              : '${selectedFriend.displayName} chưa có ảnh nào.',
                          actionLabel: selectedFriend == null
                              ? null
                              : 'XEM TẤT CẢ',
                          onAction: selectedFriend == null
                              ? null
                              : () => setState(
                                  () => _selectedFriendId = null,
                                ),
                        );
                      }
                      return PageView.builder(
                        key: ValueKey(selectedId ?? 'all'),
                        scrollDirection: Axis.vertical,
                        physics: const BouncingScrollPhysics(),
                        itemCount: visible.length,
                        itemBuilder: (context, index) {
                          final expense = visible[index];
                          final author = expense.authorId == null
                              ? null
                              : profileMap[expense.authorId];
                          return _FriendPhotoPage(
                            expense: expense,
                            authorName: author?.displayName ?? 'Người bạn',
                            avatarUrl: _avatarPublicUrl(author?.avatarUrl),
                            accent: author == null
                                ? palette.violet
                                : friendAccent(author.id, palette),
                            category: categoryMap[expense.categoryId],
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
            _buildHud(palette, friends, selectedFriend),
          ],
        ),
      ),
    );
  }

  Widget _buildHud(
    AppPalette palette,
    List<FriendProfile> friends,
    FriendProfile? selectedFriend,
  ) {
    final text = Theme.of(context).textTheme;
    final subtitle = friends.isEmpty
        ? 'Mời bạn để cùng xem ảnh'
        : selectedFriend != null
        ? 'Ảnh của ${selectedFriend.displayName}'
        : 'Ảnh từ ${friends.length} người bạn';

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: hudTopGradient(palette)),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 22),
            child: Row(
              children: [
                PixelIconButton(
                  icon: 'back',
                  tooltip: 'Quay lại',
                  onPressed: () => Navigator.of(context).pop(),
                  background: palette.feedPanel,
                  borderColor: palette.feedInk,
                  iconColor: palette.feedInk,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'TRẠM BẠN BÈ',
                          style: text.titleMedium?.copyWith(
                            color: palette.feedInk,
                            letterSpacing: 0.9,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          subtitle,
                          style: text.bodySmall?.copyWith(
                            color: palette.feedMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                PixelIconButton(
                  icon: 'user',
                  tooltip: 'Quản lý bạn bè',
                  onPressed: _openManage,
                  background: palette.feedPanel,
                  borderColor: palette.feedInk,
                  iconColor: palette.feedInk,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String? _avatarPublicUrl(String? path) {
  if (path == null) return null;
  return SupabaseConfig.client?.storage.from('avatars').getPublicUrl(path);
}

class _Loading extends StatelessWidget {
  final AppPalette palette;
  const _Loading({required this.palette});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const PixelLoading(blocks: 3),
          const SizedBox(height: 8),
          Text(
            'Đang tải ảnh bạn bè…',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: palette.feedMuted),
          ),
        ],
      ),
    );
  }
}

class _Error extends StatelessWidget {
  final AppPalette palette;
  final VoidCallback onRetry;
  const _Error({required this.palette, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: PixelPanel(
          background: palette.rose,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(name: 'alert', size: 32, color: palette.roseInk),
              const SizedBox(height: 8),
              Text(
                'Không tải được ảnh bạn bè.',
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: palette.roseInk),
              ),
              const SizedBox(height: 12),
              PixelButton(
                label: 'THỬ LẠI',
                icon: 'refresh',
                onPressed: onRetry,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FriendFilterRail extends StatelessWidget {
  final List<FriendProfile> friends;
  final String? selectedId;
  final ValueChanged<String?> onSelected;

  const _FriendFilterRail({
    required this.friends,
    required this.selectedId,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SizedBox(
      height: 72,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
        itemCount: friends.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          if (index == 0) {
            return _FilterTile(
              label: 'Tất cả',
              selected: selectedId == null,
              accent: palette.feedInk,
              onTap: () => onSelected(null),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: palette.feedPanel,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: palette.lineStrong, width: 2),
                ),
                child: Center(
                  child: AppIcon(
                    name: 'grid',
                    size: 20,
                    color: palette.feedInk,
                  ),
                ),
              ),
            );
          }
          final friend = friends[index - 1];
          final accent = friendAccent(friend.id, palette);
          return _FilterTile(
            label: friend.displayName,
            selected: selectedId == friend.id,
            accent: accent,
            onTap: () => onSelected(friend.id),
            child: FriendAvatar(
              name: friend.displayName,
              imageUrl: _avatarPublicUrl(friend.avatarUrl),
              accent: accent,
              size: 40,
            ),
          );
        },
      ),
    );
  }
}

class _FilterTile extends StatelessWidget {
  final String label;
  final Widget child;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _FilterTile({
    required this.label,
    required this.child,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: selected ? accent : Colors.transparent,
                  width: 3,
                ),
              ),
              child: child,
            ),
            const SizedBox(height: 2),
            SizedBox(
              width: 60,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: selected ? palette.feedInk : palette.feedMuted,
                  fontWeight: selected ? FontWeight.w700 : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FriendPhotoPage extends StatelessWidget {
  final Expense expense;
  final String authorName;
  final String? avatarUrl;
  final Color accent;
  final Category? category;

  const _FriendPhotoPage({
    required this.expense,
    required this.authorName,
    required this.accent,
    this.avatarUrl,
    this.category,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final categoryName = category?.name ?? 'Khác';
    final categoryGlyph = IconHelper.normalizeIconKey(category?.icon ?? 'tag');
    final priorityName = expense.priorityLabel.isEmpty
        ? 'Chưa xếp mức'
        : expense.priorityLabel;
    // Ảnh legacy chưa cắt mà ép cover sẽ mất hai bên, nên chỉ vuông mới cover.
    final fit = isSquareImagePath(expense.imagePath)
        ? BoxFit.cover
        : BoxFit.contain;

    return Column(
      children: [
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: PixelReceiptImage.fromExpense(
                        expense,
                        fit: fit,
                        radius: 4,
                        semanticLabel: 'Ảnh khoản chi của $authorName',
                      ),
                    ),
                    Positioned.fill(child: CornerBrackets(color: accent)),
                    Positioned(
                      top: 8,
                      left: 8,
                      child: OwnerTag(
                        name: authorName,
                        avatarUrl: avatarUrl,
                        accent: accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    FriendAvatar(
                      name: authorName,
                      imageUrl: avatarUrl,
                      accent: accent,
                      size: 28,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        authorName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium?.copyWith(
                          color: palette.feedInk,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    PixelBadge(
                      glyph: categoryGlyph,
                      label: categoryName,
                      accent: palette.accentForCategory(categoryName),
                      ink: palette.feedInk,
                    ),
                    PixelBadge(
                      glyph: 'sparkle',
                      label: priorityName,
                      accent: palette.priorityColor(expense.priority),
                      ink: palette.feedInk,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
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
                  expense.caption.isEmpty
                      ? 'Một khoảnh khắc chi tiêu'
                      : expense.caption,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleMedium?.copyWith(color: palette.feedInk),
                ),
                const SizedBox(height: 4),
                Text(
                  '${DateFormatter.formatDate(expense.createdAt)} • '
                  '${DateFormatter.formatTime(expense.createdAt)}',
                  style: text.bodySmall?.copyWith(color: palette.feedMuted),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
