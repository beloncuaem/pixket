import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/supabase_config.dart';
import '../../core/theme/app_palette.dart';
import '../../data/models/friendship.dart';
import '../../providers/friend_provider.dart';
import '../../widgets/pixel/app_icon.dart';
import '../../widgets/pixel/friend_identity.dart';
import '../../widgets/pixel/pixel_button.dart';
import '../../widgets/pixel/pixel_loading.dart';
import '../../widgets/pixel/pixel_panel.dart';
import '../../widgets/pixel/pixel_screen_header.dart';
import '../../widgets/pixel/pixel_text_field.dart';

/// Mời bạn bằng email + chấp nhận/từ chối lời mời + danh sách bạn bè.
class FriendsManageScreen extends ConsumerStatefulWidget {
  const FriendsManageScreen({super.key});

  @override
  ConsumerState<FriendsManageScreen> createState() =>
      _FriendsManageScreenState();
}

class _FriendsManageScreenState extends ConsumerState<FriendsManageScreen> {
  final _emailController = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) return;
    setState(() => _sending = true);
    try {
      await ref.read(friendRepositoryProvider).sendRequest(email);
      if (!mounted) return;
      _emailController.clear();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Đã gửi lời mời.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final friends = ref.watch(friendsProvider);
    final pending = ref.watch(pendingRequestsProvider);

    return Scaffold(
      backgroundColor: palette.canvas,
      body: Column(
        children: [
          SafeArea(
            bottom: false,
            child: PixelScreenHeader(
              title: 'BẠN BÈ',
              subtitle: 'Mời và quản lý kết nối',
              onBackTap: () => Navigator.of(context).pop(),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PixelPanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'MỜI MỘT NGƯỜI BẠN',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 10),
                        PixelTextField(
                          label: 'Email bạn bè',
                          hint: 'ten@example.com',
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          textCapitalization: TextCapitalization.none,
                          onSubmitted: (_) => _send(),
                        ),
                        const SizedBox(height: 10),
                        PixelButton(
                          label: 'MỜI BẰNG EMAIL',
                          icon: 'mail',
                          expanded: true,
                          isLoading: _sending,
                          onPressed: _sending ? null : _send,
                        ),
                      ],
                    ),
                  ),
                  pixelGroupHeader('LỜI MỜI ĐẾN'),
                  pending.when(
                    loading: () => const _SectionLoading(),
                    error: (_, _) => const _SectionLine(
                      'Không tải được lời mời.',
                      isError: true,
                    ),
                    data: (list) => list.isEmpty
                        ? const _SectionLine('Không có lời mời nào.')
                        : Column(
                            children: [
                              for (final item in list)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: _PendingRow(
                                    id: item['id'] as int,
                                    profile: item['profile'] as FriendProfile?,
                                  ),
                                ),
                            ],
                          ),
                  ),
                  pixelGroupHeader('BẠN BÈ'),
                  friends.when(
                    loading: () => const _SectionLoading(),
                    error: (_, _) => const _SectionLine(
                      'Không tải được danh sách bạn bè.',
                      isError: true,
                    ),
                    data: (list) => list.isEmpty
                        ? const _SectionLine('Chưa có bạn bè nào.')
                        : Column(
                            children: [
                              for (final friend in list)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: _FriendRow(friend: friend),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String? _avatarPublicUrl(String? path) {
  if (path == null) return null;
  return SupabaseConfig.client?.storage.from('avatars').getPublicUrl(path);
}

class _PendingRow extends ConsumerWidget {
  final int id;
  final FriendProfile? profile;

  const _PendingRow({required this.id, this.profile});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final name = profile?.displayName ?? 'Người bạn';
    final accent = friendAccent(profile?.id ?? 'pending-$id', palette);

    return PixelPanel(
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          FriendAvatar(
            name: name,
            imageUrl: _avatarPublicUrl(profile?.avatarUrl),
            accent: accent,
            size: 36,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          PixelIconButton(
            icon: 'check',
            tooltip: 'Chấp nhận',
            iconSize: 20,
            background: palette.mint,
            onPressed: () async {
              await ref.read(friendRepositoryProvider).accept(id);
              ref.invalidate(pendingRequestsProvider);
              ref.invalidate(friendsProvider);
            },
          ),
          const SizedBox(width: 6),
          PixelIconButton(
            icon: 'close',
            tooltip: 'Từ chối',
            iconSize: 20,
            onPressed: () async {
              await ref.read(friendRepositoryProvider).decline(id);
              ref.invalidate(pendingRequestsProvider);
            },
          ),
        ],
      ),
    );
  }
}

class _FriendRow extends ConsumerWidget {
  final FriendProfile friend;

  const _FriendRow({required this.friend});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final accent = friendAccent(friend.id, palette);

    return PixelPanel(
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          FriendAvatar(
            name: friend.displayName,
            imageUrl: _avatarPublicUrl(friend.avatarUrl),
            accent: accent,
            size: 36,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              friend.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          PixelIconButton(
            icon: 'close',
            tooltip: 'Xoá bạn',
            iconSize: 20,
            onPressed: () async {
              await ref.read(friendRepositoryProvider).remove(friend.id);
              ref.invalidate(friendsProvider);
            },
          ),
        ],
      ),
    );
  }
}

class _SectionLoading extends StatelessWidget {
  const _SectionLoading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 12),
      child: Center(child: PixelLoading(blocks: 3)),
    );
  }
}

class _SectionLine extends StatelessWidget {
  final String message;
  final bool isError;

  const _SectionLine(this.message, {this.isError = false});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: isError ? palette.danger : palette.inkMuted,
        ),
      ),
    );
  }
}
