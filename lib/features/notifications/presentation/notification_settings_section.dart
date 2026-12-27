import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers/notification_providers.dart';
import '../../../domain/entities/notification.dart';

/// Reminder controls shown on the Profile & settings screen.
class NotificationSettingsSection extends ConsumerWidget {
  const NotificationSettingsSection({super.key});

  static const _days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  Future<void> _pickTime(
    BuildContext context,
    int minutes,
    void Function(int) onPicked,
  ) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    if (picked != null) onPicked(picked.hour * 60 + picked.minute);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(notificationPrefsProvider);
    final notifier = ref.read(notificationPrefsProvider.notifier);
    final t = Theme.of(context);

    Widget toggle(
      String title,
      String sub,
      bool value,
      NotificationPrefs Function(NotificationPrefs, bool) apply,
    ) => SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(sub),
      value: value,
      onChanged: prefs.enabled
          ? (v) => notifier.update((p) => apply(p, v))
          : null,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Reminders', style: t.textTheme.titleMedium),
        const SizedBox(height: 4),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Smart reminders'),
          subtitle: const Text(
            'Local notifications only. Nothing leaves your device.',
          ),
          value: prefs.enabled,
          onChanged: (v) => notifier.update((p) => p.copyWith(enabled: v)),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          enabled: prefs.enabled,
          title: const Text('Reminder time'),
          subtitle: Text(_fmt(context, prefs.reminderMinutes)),
          trailing: const Icon(Icons.schedule_rounded),
          onTap: () => _pickTime(
            context,
            prefs.reminderMinutes,
            (m) => notifier.update((p) => p.copyWith(reminderMinutes: m)),
          ),
        ),
        const SizedBox(height: 4),
        Text('Remind me on', style: t.textTheme.bodyMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          children: [
            for (var i = 0; i < 7; i++)
              FilterChip(
                label: Text(_days[i]),
                showCheckmark: false,
                selected: prefs.weekdays.contains(i + 1),
                onSelected: prefs.enabled
                    ? (on) {
                        final next = {...prefs.weekdays};
                        on ? next.add(i + 1) : next.remove(i + 1);
                        if (next.isEmpty) return; // keep at least one day
                        notifier.update((p) => p.copyWith(weekdays: next));
                      }
                    : null,
              ),
          ],
        ),
        const SizedBox(height: 8),
        toggle(
          'Missed contribution notice',
          'The next morning at ${_fmt(context, prefs.missedMinutes)}, if a due contribution was not recorded.',
          prefs.missedEnabled,
          (p, v) => p.copyWith(missedEnabled: v),
        ),
        toggle(
          'Streak milestones',
          'Celebrate 3, 7, 14, 30, 50, 100 and 365 in a row.',
          prefs.milestoneEnabled,
          (p, v) => p.copyWith(milestoneEnabled: v),
        ),
        toggle(
          'Goal completed',
          'When your recorded savings reach the target.',
          prefs.completionEnabled,
          (p, v) => p.copyWith(completionEnabled: v),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final service = ref.read(notificationServiceProvider);
              final ok = service.gateway.isSupported;
              final granted = await service.sendTest();
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    !ok
                        ? 'Device notifications work in the Android and iOS apps, not in this browser.'
                        : granted
                        ? 'Test notification sent.'
                        : 'Notifications are blocked. Allow them in system settings.',
                  ),
                ),
              );
            },
            icon: const Icon(Icons.notifications_active_outlined),
            label: const Text('Send a test notification'),
          ),
        ),
      ],
    );
  }

  static String _fmt(BuildContext context, int minutes) =>
      TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60).format(context);
}
