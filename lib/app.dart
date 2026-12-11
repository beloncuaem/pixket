import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/platform/receipt_cache.dart';
import 'core/platform/web_safe_area.dart';
import 'core/theme/app_theme.dart';
import 'core/constants/app_strings.dart';
import 'providers/budget_provider.dart';
import 'providers/category_provider.dart';
import 'providers/expense_provider.dart';
import 'providers/priority_provider.dart';
import 'providers/statistics_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/app_settings_provider.dart';
import 'providers/auth_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/reset_password_screen.dart';
import 'screens/main_screen.dart';
import 'screens/onboarding/onboarding_screen.dart';

enum HomeTarget { loading, onboarding, login, resetPassword, main }

/// Routing ưu tiên: onboarding > đặt lại mật khẩu > đăng nhập > app chính.
HomeTarget decideHomeTarget({
  required bool onboardingComplete,
  required AppAuthState auth,
}) {
  if (!onboardingComplete) return HomeTarget.onboarding;
  if (auth.recoveryMode && auth.status == AuthStatus.authenticated) {
    return HomeTarget.resetPassword;
  }
  if (auth.status != AuthStatus.authenticated) return HomeTarget.login;
  return HomeTarget.main;
}

class HomeTargetLoading extends StatelessWidget {
  const HomeTargetLoading({super.key});

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class PixketApp extends ConsumerWidget {
  const PixketApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeProvider);

    return MaterialApp(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      // iOS PWA: Flutter web không biết safe area của trình duyệt; bơm inset
      // thật vào MediaQuery để SafeArea toàn app tránh Dynamic Island và
      // home indicator. Nền tảng khác nhận EdgeInsets.zero, không đổi gì.
      builder: (context, child) => MediaQuery(
        data: applyWebSafeArea(MediaQuery.of(context)),
        child: child!,
      ),
      home: const _AppHome(),
    );
  }
}

class _AppHome extends ConsumerWidget {
  const _AppHome();

  Future<void> _clearUserCaches() async {
    await clearReceiptCache();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final authState = ref.watch(authProvider);

    ref.listen<AppAuthState>(authProvider, (previous, next) {
      final wasAuthenticated = previous?.status == AuthStatus.authenticated;
      final isAuthenticated = next.status == AuthStatus.authenticated;

      if (!wasAuthenticated && isAuthenticated) {
        ref.read(expenseProvider.notifier).refreshDashboard();
        ref.read(categoryProvider.notifier).loadCategories();
        // priority_levels nằm trên Supabase và constructor của PriorityNotifier
        // nuốt lỗi đọc: nếu lần đọc đầu hỏng (mất mạng) thì đây là đường retry
        // duy nhất, không có nó danh sách mức độ rỗng tới khi restart app.
        ref.read(priorityProvider.notifier).loadLevels();
        ref
            .read(budgetProvider.notifier)
            .refreshCurrentMonthAfterExpenseChange();
      } else if (wasAuthenticated && !isAuthenticated) {
        ref.invalidate(expenseProvider);
        ref.invalidate(categoryProvider);
        ref.invalidate(priorityProvider);
        ref.invalidate(budgetProvider);
        ref.invalidate(statisticsProvider);
        unawaited(_clearUserCaches());
      }
    });

    if (settings.isLoading) {
      return const HomeTargetLoading();
    }

    final target = decideHomeTarget(
      onboardingComplete: settings.onboardingComplete,
      auth: authState,
    );

    return switch (target) {
      HomeTarget.onboarding => const OnboardingScreen(),
      HomeTarget.resetPassword => const ResetPasswordScreen(),
      HomeTarget.login => const LoginScreen(),
      HomeTarget.main => const MainScreen(),
      HomeTarget.loading => const HomeTargetLoading(),
    };
  }
}
