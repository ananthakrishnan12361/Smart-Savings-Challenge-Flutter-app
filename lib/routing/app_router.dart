import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/analytics/presentation/analytics_screen.dart';
import '../features/challenges/presentation/challenges_screen.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/savings_boards/presentation/savings_board_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import 'app_shell.dart';

abstract final class AppRoutes {
  static const home = '/home';
  static const challenges = '/challenges';
  static const board = '/board';
  static const analytics = '/analytics';
  static const settings = '/settings';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  GoRoute tab(String path, Widget Function() builder) =>
      GoRoute(path: path, builder: (_, _) => builder());

  return GoRouter(
    initialLocation: AppRoutes.home,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: [tab(AppRoutes.home, DashboardScreen.new)]),
          StatefulShellBranch(routes: [tab(AppRoutes.challenges, ChallengesScreen.new)]),
          StatefulShellBranch(routes: [tab(AppRoutes.board, SavingsBoardScreen.new)]),
          StatefulShellBranch(routes: [tab(AppRoutes.analytics, AnalyticsScreen.new)]),
          StatefulShellBranch(routes: [tab(AppRoutes.settings, SettingsScreen.new)]),
        ],
      ),
    ],
  );
});
