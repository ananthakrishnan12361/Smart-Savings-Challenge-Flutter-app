import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/providers/app_providers.dart';
import '../../../domain/entities/enums.dart';
import '../../../core/money/currency.dart';
import '../../../core/providers/preferences.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/responsive_body.dart';
import '../../../core/widgets/ui_kit.dart';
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
    final badges = ref
        .watch(achievementStatusesProvider)
        .whenOrNull(data: (l) => (l.where((s) => s.unlocked).length, l.length));

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(4, AppSpacing.xl, 0, AppSpacing.sm),
      child: Text(
        text,
        style: t.textTheme.titleSmall?.copyWith(
          color: t.colorScheme.onSurfaceVariant,
          letterSpacing: 0.3,
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Profile & settings')),
      body: SafeArea(
        child: ResponsiveBody(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            children: [
              _ProfileHeader(badges: badges),
              heading('YOUR SPACE'),
              GroupedCard(
                children: [
                  ListTile(
                    onTap: () => context.push('/achievements'),
                    leading: const IconBadge(
                      icon: Icons.emoji_events_rounded,
                      color: AppColors.gold,
                    ),
                    title: const Text('Achievements'),
                    subtitle: Text(
                      badges == null
                          ? 'Badges you earn by saving consistently'
                          : '${badges.$1} of ${badges.$2} badges unlocked',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                  ),
                  ListTile(
                    onTap: () => context.push('/backup'),
                    leading: const IconBadge(
                      icon: Icons.backup_rounded,
                      color: AppColors.success,
                    ),
                    title: const Text('Backup & transfer'),
                    subtitle: const Text(
                      'Export, restore, move to another phone',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                  ),
                  ListTile(
                    onTap: () => context.push('/premium'),
                    leading: const IconBadge(
                      icon: Icons.workspace_premium_rounded,
                      color: AppColors.primary,
                    ),
                    title: const Text('Premium'),
                    subtitle: const Text('Ad-free lifetime and cloud backup'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
              heading('PREFERENCES'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Appearance', style: t.textTheme.titleMedium),
                      const SizedBox(height: 10),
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
                      const SizedBox(height: AppSpacing.lg),
                      Text('Board fill order', style: t.textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        'When you add savings, which boxes should fill first?',
                        style: t.textTheme.bodySmall?.copyWith(
                          color: t.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SegmentedButton<BoardFillOrder>(
                        segments: const [
                          ButtonSegment(
                            value: BoardFillOrder.smallestFirst,
                            label: Text('Smallest first'),
                          ),
                          ButtonSegment(
                            value: BoardFillOrder.biggestFirst,
                            label: Text('Biggest first'),
                          ),
                        ],
                        selected: {
                          ref.watch(boardFillOrderProvider).value ??
                              BoardFillOrder.smallestFirst,
                        },
                        onSelectionChanged: (s) async {
                          await ref
                              .read(settingsRepositoryProvider)
                              .set(boardFillOrderKey, s.first.name);
                        },
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text('Default currency', style: t.textTheme.titleMedium),
                      const SizedBox(height: 10),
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
                      const SizedBox(height: 6),
                      Text(
                        'Used for new challenges and the dashboard totals.',
                        style: t.textTheme.bodySmall?.copyWith(
                          color: t.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              heading('NOTIFICATIONS'),
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: NotificationSettingsSection(),
                ),
              ),
              heading('PRIVACY'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const IconBadge(
                        icon: Icons.lock_rounded,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Your data stays on this device',
                              style: t.textTheme.titleSmall,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Smart Savings Challenge works fully offline. There is no account and nothing is uploaded. '
                              'It is a tracking tool: it never moves money or invests for you. Entries are what you tell it you saved.',
                              style: t.textTheme.bodySmall?.copyWith(
                                color: t.colorScheme.onSurfaceVariant,
                              ),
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
        ),
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.badges});
  final (int, int)? badges;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final unlocked = badges?.$1 ?? 0;
    final total = badges?.$2 ?? 0;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.savings_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Smart Saver',
                  style: t.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  total == 0
                      ? 'Private • works offline'
                      : '$unlocked of $total badges • private, offline',
                  style: t.bodySmall?.copyWith(color: Colors.white70),
                ),
                if (total > 0) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: unlocked / total,
                      minHeight: 5,
                      backgroundColor: Colors.white24,
                      color: AppColors.accent,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
