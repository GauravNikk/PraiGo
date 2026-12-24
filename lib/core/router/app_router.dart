import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/screens/admin_device_logs_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/onboarding_screen.dart';
import '../../features/auth/presentation/screens/profile_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/user_profile_screen.dart';
import '../../features/hangouts/domain/entities/hangout.dart';
import '../../features/hangouts/presentation/screens/create_hangout_screen.dart';
import '../../features/hangouts/presentation/screens/feed_screen.dart';
import '../../features/hangouts/presentation/screens/hangout_detail_screen.dart';
import '../../features/hangouts/presentation/screens/history_screen.dart';

class AppRoutes {
  AppRoutes._();

  static const splash = 'splash';
  static const onboarding = 'onboarding';
  static const login = 'login';
  static const register = 'register';
  static const feed = 'feed';
  static const history = 'history';
  static const adminDeviceLogs = 'adminDeviceLogs';
  static const profile = 'profile';
  static const userProfile = 'userProfile';
  static const createHangout = 'createHangout';
  static const hangoutDetail = 'hangoutDetail';
}

CustomTransitionPage<void> _fadePage(LocalKey key, Widget child) =>
    CustomTransitionPage<void>(
      key: key,
      transitionDuration: const Duration(milliseconds: 420),
      child: child,
      transitionsBuilder: (_, animation, _, page) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        child: page,
      ),
    );

GoRouter createAppRouter() => GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(
      name: AppRoutes.splash,
      path: '/splash',
      pageBuilder: (_, state) => _fadePage(state.pageKey, const SplashScreen()),
    ),
    GoRoute(
      name: AppRoutes.onboarding,
      path: '/onboarding',
      pageBuilder: (_, state) =>
          _fadePage(state.pageKey, const OnboardingScreen()),
    ),
    GoRoute(
      name: AppRoutes.login,
      path: '/login',
      pageBuilder: (_, state) => _fadePage(state.pageKey, const LoginScreen()),
    ),
    GoRoute(
      name: AppRoutes.register,
      path: '/register',
      pageBuilder: (_, state) =>
          _fadePage(state.pageKey, const RegisterScreen()),
    ),
    GoRoute(
      name: AppRoutes.feed,
      path: '/',
      pageBuilder: (_, state) => _fadePage(state.pageKey, const FeedScreen()),
    ),
    GoRoute(
      name: AppRoutes.history,
      path: '/history',
      builder: (_, _) => const HistoryScreen(),
    ),
    GoRoute(
      name: AppRoutes.adminDeviceLogs,
      path: '/admin/device-logs',
      builder: (_, _) => const AdminDeviceLogsScreen(),
    ),
    GoRoute(
      name: AppRoutes.profile,
      path: '/profile',
      builder: (_, _) => const ProfileScreen(),
    ),
    GoRoute(
      name: AppRoutes.userProfile,
      path: '/users/:id',
      builder: (_, state) =>
          UserProfileScreen(userId: state.pathParameters['id'] ?? ''),
    ),
    GoRoute(
      name: AppRoutes.createHangout,
      path: '/hangouts/new',
      pageBuilder: (_, state) => CustomTransitionPage<void>(
        key: state.pageKey,
        fullscreenDialog: true,
        child: CreateHangoutScreen(
          template: state.extra is Hangout ? state.extra! as Hangout : null,
        ),
        transitionsBuilder: (_, animation, _, child) => SlideTransition(
          position: Tween(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(animation),
          child: child,
        ),
      ),
    ),
    GoRoute(
      name: AppRoutes.hangoutDetail,
      path: '/hangouts/:id',
      builder: (_, state) =>
          HangoutDetailScreen(hangoutId: state.pathParameters['id'] ?? ''),
    ),
  ],
);
