import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/money/currency.dart';
import '../../../core/providers/preferences.dart';
import '../../../core/widgets/responsive_body.dart';
import '../../../core/providers/achievement_providers.dart';

import 'package:go_router/go_router.dart';

import '../../notifications/presentation/notification_settings_section.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeModeProvider);
    final currency = ref.watch(defaultCurrencyProvider);
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Profile & settings')),
      body: SafeArea(
        child: ResponsiveBody(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              _AchievementsTile(
                onTap: () => context.push('/achievements'),
                summary: ref
                    .watch(achievementStatusesProvider)
                    .whenOrNull(
                      data: (l) =>
                          '${l.where((s) => s.unlocked).length} of ${l.length} badges unlocked',
                    ),
              ),
              Card(
                child: ListTile(
                  onTap: () => context.push('/backup'),
                  leading: const Icon(Icons.backup_rounded),
                  title: const Text('Backup & transfer'),
                  subtitle: const Text(
                    'Export, restore, move to another phone',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                ),
              ),
              Card(
                child: ListTile(
                  onTap: () => context.push('/premium'),
                  leading: const Icon(Icons.workspace_premium_rounded),
                  title: const Text('Premium'),
                  subtitle: const Text('Ad-free lifetime and cloud backup'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                ),
              ),
              const SizedBox(height: 24),
              Text('Appearance', style: t.textTheme.titleMedium),
              const SizedBox(height: 8),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.system,
                    label: Text('System'),
                    icon: Icon(Icons.brightness_auto_rounded),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    label: Text('Light'),
                    icon: Icon(Icons.light_mode_rounded),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    label: Text('Dark'),
                    icon: Icon(Icons.dark_mode_rounded),
                  ),
                ],
                selected: {theme},
                onSelectionChanged: (s) =>
                    ref.read(themeModeProvider.notifier).set(s.first),
              ),
              const SizedBox(height: 24),
              Text('Default currency', style: t.textTheme.titleMedium),
              const SizedBox(height: 8),
              DropdownButtonFormField<Currency>(
                isExpanded: true,
                initialValue: currency,
                items: [
                  for (final c in Currency.supported)
                    DropdownMenuItem(
                      value: c,
                      child: Text('${c.code} • ${c.name}'),
                    ),
                ],
                onChanged: (c) => c == null
                    ? null
                    : ref.read(defaultCurrencyProvider.notifier).set(c),
              ),
              const SizedBox(height: 4),
              Text(
                'Used for new challenges and the dashboard totals.',
                style: t.textTheme.bodySmall,
              ),
              const SizedBox(height: 24),
              const NotificationSettingsSection(),
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.lock_rounded,
                            color: t.colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Your data stays on this device',
                              style: t.textTheme.titleSmall,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Smart Savings Challenge works fully offline. There is no account and nothing is uploaded. '
                        'It is a tracking tool: it never moves money or invests for you. Entries are what you tell it you saved.',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AchievementsTile extends StatelessWidget {
  const _AchievementsTile({required this.onTap, this.summary});
  final VoidCallback onTap;
  final String? summary;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      onTap: onTap,
      leading: const Icon(Icons.emoji_events_rounded),
      title: const Text('Achievements'),
      subtitle: Text(summary ?? 'Badges you earn by saving consistently'),
      trailing: const Icon(Icons.chevron_right_rounded),
    ),
  );
}
