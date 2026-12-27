import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/providers/achievement_providers.dart';
import '../core/providers/ad_providers.dart';
import '../core/providers/notification_providers.dart';

/// Scaffold with the bottom navigation bar shared by the five main tabs.
/// It also keeps the notification schedule in sync with the data.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  static const _tabs = <(IconData, IconData, String)>[
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.flag_outlined, Icons.flag_rounded, 'Challenges'),
    (Icons.grid_view_outlined, Icons.grid_view_rounded, 'Board'),
    (Icons.insights_outlined, Icons.insights_rounded, 'Analytics'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
  ];

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // A new day may have started while the app was in the background.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        ref.read(notificationServiceProvider).reconcile();
        // Disabled today: returns immediately without touching any SDK.
        ref.read(adManagerProvider).maybeShowAppOpen();
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(notificationSyncProvider);
    ref.watch(achievementSyncProvider);
    ref.listen(newBadgesProvider, (_, badges) {
      if (badges.isEmpty) return;
      final text = badges.length == 1
          ? 'Badge unlocked: ${badges.first.title}'
          : '${badges.length} badges unlocked';
      ref.read(newBadgesProvider.notifier).clear();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.emoji_events_rounded, color: Colors.amber),
                const SizedBox(width: 10),
                Expanded(child: Text(text)),
              ],
            ),
            action: SnackBarAction(
              label: 'View',
              onPressed: () => context.push('/achievements'),
            ),
          ),
        );
    });
    final shell = widget.navigationShell;
    return Scaffold(
      body: shell,
      bottomNavigationBar: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (i) =>
              shell.goBranch(i, initialLocation: i == shell.currentIndex),
          destinations: [
            for (final t in AppShell._tabs)
              NavigationDestination(
                icon: Icon(t.$1),
                selectedIcon: Icon(t.$2),
                label: t.$3,
              ),
          ],
        ),
      ),
    );
  }
}
