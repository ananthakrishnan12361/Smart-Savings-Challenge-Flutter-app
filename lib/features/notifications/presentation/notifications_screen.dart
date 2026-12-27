import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/providers/notification_providers.dart';
import '../../../core/widgets/responsive_body.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../domain/entities/notification.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(notificationLogProvider);
    final repo = ref.watch(notificationLogRepositoryProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Mark all as read',
            onPressed: repo.markAllRead,
            icon: const Icon(Icons.done_all_rounded),
          ),
          IconButton(
            tooltip: 'Reminder settings',
            onPressed: () => context.go('/settings'),
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: logs.when(
          loading: () => const LoadingView(),
          error: (e, _) =>
              const ErrorView(message: 'Could not load notifications.'),
          data: (list) => list.isEmpty
              ? const EmptyState(
                  icon: Icons.notifications_none_rounded,
                  title: 'No notifications yet',
                  message: 'Reminders, missed-contribution notices and milestones will be listed here.',
                )
              : ResponsiveBody(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.lg,
                      AppSpacing.xxl,
                    ),
                    itemCount: list.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (_, i) => _LogTile(
                      log: list[i],
                      onTap: () => repo.markRead(list[i].id),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _LogTile extends StatelessWidget {
  const _LogTile({required this.log, required this.onTap});
  final NotificationLog log;
  final VoidCallback onTap;

  (IconData, Color) _style(ColorScheme c) => switch (log.kind) {
    NotificationKind.reminder => (Icons.alarm_rounded, c.primary),
    NotificationKind.missed => (Icons.event_busy_rounded, c.error),
    NotificationKind.milestone => (
      Icons.local_fire_department_rounded,
      Colors.orange,
    ),
    NotificationKind.completed => (Icons.emoji_events_rounded, Colors.green),
  };

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final (icon, color) = _style(t.colorScheme);
    final at = log.shownAt;
    return Card(
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 6,
        ),
        leading: IconBadge(icon: icon, color: color),
        title: Text(
          log.title,
          style: TextStyle(
            fontWeight: log.isRead ? FontWeight.w500 : FontWeight.w700,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(log.body),
            if (at != null) ...[
              const SizedBox(height: 4),
              Text(
                DateFormat('d MMM, h:mm a').format(at),
                style: t.textTheme.bodySmall,
              ),
            ],
          ],
        ),
        trailing: log.isRead
            ? null
            : Icon(Icons.circle, size: 10, color: t.colorScheme.primary),
      ),
    );
  }
}
