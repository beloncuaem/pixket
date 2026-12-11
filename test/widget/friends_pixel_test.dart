import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pixket/core/theme/app_palette.dart';
import 'package:pixket/core/theme/app_theme.dart';
import 'package:pixket/data/models/expense.dart';
import 'package:pixket/data/models/friendship.dart';
import 'package:pixket/providers/category_provider.dart';
import 'package:pixket/providers/friend_provider.dart';
import 'package:pixket/screens/friends/friends_feed_screen.dart';
import 'package:pixket/screens/friends/friends_manage_screen.dart';
import 'package:pixket/widgets/pixel/friend_identity.dart';

import '../support/fakes.dart';

const _minh = FriendProfile(id: 'friend-minh', nickname: 'Minh');
const _lan = FriendProfile(id: 'friend-lan', nickname: 'Lan');

Expense _expense({String? authorId, int id = 1}) => Expense(
  id: id,
  authorId: authorId,
  caption: 'Ăn trưa',
  amount: 120000,
  categoryId: 10,
  priority: 1,
  createdAt: DateTime(2026, 11, 20, 12, 30),
);

Widget _app(Widget home) => ProviderScope(
  overrides: [
    categoryProvider.overrideWith((ref) => FakeCategoryNotifier()),
    friendsProvider.overrideWith((ref) async => [_minh, _lan]),
    friendsFeedProvider.overrideWith(
      (ref) async => [_expense(authorId: _minh.id)],
    ),
    pendingRequestsProvider.overrideWith((ref) async => []),
  ],
  child: MaterialApp(
    theme: AppTheme.dark,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: child!,
    ),
    home: home,
  ),
);

void main() {
  test('friendAccent ổn định và không dùng mint của chính mình', () {
    final palette = AppPalette.light;
    for (final id in ['a', 'friend-minh', 'friend-lan', '1234']) {
      expect(friendAccent(id, palette), friendAccent(id, palette));
      expect(friendAccent(id, palette), isNot(palette.mint));
    }
  });

  testWidgets('OwnerTag của mình ghi BẠN, của bạn ghi tên', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: Column(
            children: [
              OwnerTag(name: 'Bạn', accent: Color(0xFF57D98A), isSelf: true),
              OwnerTag(name: 'Minh', accent: Color(0xFFFF5C5C)),
            ],
          ),
        ),
      ),
    );
    expect(find.text('BẠN'), findsOneWidget);
    expect(find.text('MINH'), findsOneWidget);
  });

  testWidgets('feed bạn bè: tác giả, số tiền, rail lọc, không có hành động của mình', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const FriendsFeedScreen()));
    await tester.pumpAndSettle();

    expect(find.text('TRẠM BẠN BÈ'), findsOneWidget);
    expect(find.text('MINH'), findsOneWidget); // tag chủ sở hữu trên ảnh
    expect(find.text('Minh'), findsNWidgets(2)); // rail lọc + hàng tác giả
    expect(find.text('Lan'), findsOneWidget);
    expect(find.text('Tất cả'), findsOneWidget);
    expect(find.textContaining('120.000'), findsOneWidget);
    expect(find.text('Bún chả'), findsNothing);
    expect(find.byTooltip('Chỉnh sửa khoản chi'), findsNothing);
    expect(find.byTooltip('Tải ảnh về máy'), findsNothing);
    expect(find.byTooltip('Chuyển vào thùng rác'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('màn quản lý bạn bè dùng pixel UI và hiện danh sách', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const FriendsManageScreen()));
    await tester.pumpAndSettle();

    expect(find.text('MỜI MỘT NGƯỜI BẠN'), findsOneWidget);
    expect(find.text('MỜI BẰNG EMAIL'), findsOneWidget);
    expect(find.text('LỜI MỜI ĐẾN'), findsOneWidget);
    expect(find.text('Không có lời mời nào.'), findsOneWidget);
    expect(find.text('Minh'), findsOneWidget);
    expect(find.text('Lan'), findsOneWidget);
    expect(find.byTooltip('Xoá bạn'), findsNWidgets(2));
    expect(find.text('🖼'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
