import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/achievements/presentation/achievements_screen.dart';
import '../features/backup/presentation/backup_screen.dart';
import '../features/backup/presentation/transfer_screens.dart';
import '../features/premium/presentation/premium_screen.dart';
import '../features/analytics/presentation/analytics_screen.dart';
import '../features/challenges/presentation/challenge_detail_screen.dart';
import '../features/challenges/presentation/challenges_screen.dart';
import '../features/challenges/presentation/create_challenge_screen.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/notifications/presentation/notifications_screen.dart';
import '../features/savings_boards/presentation/savings_board_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/transactions/presentation/history_screen.dart';
import 'app_shell.dart';

abstract final class AppRoutes {
  static const home = '/home';
  static const challenges = '/challenges';
  static const board = '/board';
  static const analytics = '/analytics';
  static const settings = '/settings';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  GoRoute tab(String path, Widget Function(GoRouterState) builder) =>
      GoRoute(path: path, builder: (_, s) => builder(s));

  return GoRouter(
    initialLocation: AppRoutes.home,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [tab(AppRoutes.home, (_) => const DashboardScreen())],
          ),
          StatefulShellBranch(
            routes: [
              tab(AppRoutes.challenges, (_) => const ChallengesScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              tab(
                AppRoutes.board,
                (s) => SavingsBoardScreen(
                  challengeId: s.uri.queryParameters['challenge'],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [tab(AppRoutes.analytics, (_) => const AnalyticsScreen())],
          ),
          StatefulShellBranch(
            routes: [tab(AppRoutes.settings, (_) => const SettingsScreen())],
          ),
        ],
      ),
      // Full-screen pages (no bottom navigation).
      GoRoute(path: '/backup', builder: (_, _) => const BackupScreen()),
      GoRoute(
        path: '/backup/send',
        builder: (_, _) => const TransferSendScreen(),
      ),
      GoRoute(
        path: '/backup/receive',
        builder: (_, _) => const TransferReceiveScreen(),
      ),
      GoRoute(path: '/premium', builder: (_, _) => const PremiumScreen()),
      GoRoute(
        path: '/achievements',
        builder: (_, _) => const AchievementsScreen(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (_, _) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/challenges/new',
        builder: (_, _) => const CreateChallengeScreen(),
      ),
      GoRoute(
        path: '/challenge/:id',
        builder: (_, s) => ChallengeDetailScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/challenge/:id/history',
        builder: (_, s) => HistoryScreen(challengeId: s.pathParameters['id']!),
      ),
    ],
  );
});
