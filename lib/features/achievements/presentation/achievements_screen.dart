import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/providers/achievement_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/responsive_body.dart';
import '../../../core/widgets/state_views.dart';
import '../../../domain/entities/achievement.dart';

IconData badgeIcon(String name) => switch (name) {
  'flag' => Icons.flag_rounded,
  'savings' => Icons.savings_rounded,
  'calendar' => Icons.calendar_month_rounded,
  'fire' => Icons.local_fire_department_rounded,
  'plan' => Icons.edit_calendar_rounded,
  'half' => Icons.timelapse_rounded,
  'trophy' => Icons.emoji_events_rounded,
  'chart' => Icons.show_chart_rounded,
  _ => Icons.star_rounded,
};

Color tierColor(BadgeTier t) => switch (t) {
  BadgeTier.bronze => const Color(0xFFCD7F32),
  BadgeTier.silver => const Color(0xFF9FA8B5),
  BadgeTier.gold => AppColors.gold,
};

class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statuses = ref.watch(achievementStatusesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Achievements')),
      body: SafeArea(
        child: statuses.when(
          loading: () => const LoadingView(),
          error: (_, _) =>
              const ErrorView(message: 'Could not load achievements.'),
          data: (list) {
            final done = list.where((s) => s.unlocked).length;
            final sorted = [...list]
              ..sort((a, b) {
                if (a.unlocked != b.unlocked) return a.unlocked ? -1 : 1;
                return b.fraction.compareTo(a.fraction);
              });
            return ResponsiveBody(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  Text(
                    '$done of ${list.length} unlocked',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: done / list.length),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => LinearProgressIndicator(
                      value: v,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  for (final s in sorted) ...[
                    _BadgeTile(s: s),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    'Badges are earned from what you record. Reversing an entry never takes a badge away.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.s});
  final AchievementStatus s;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final color = s.unlocked ? tierColor(s.def.tier) : t.disabledColor;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: s.unlocked ? 0.2 : 0.12),
                border: Border.all(color: color, width: 2),
              ),
              child: Icon(badgeIcon(s.def.icon), color: color),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.def.title, style: t.textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(s.def.description, style: t.textTheme.bodySmall),
                  const SizedBox(height: 6),
                  if (s.unlocked)
                    Text(
                      'Unlocked ${DateFormat('d MMM yyyy').format(s.unlockedAt!)}',
                      style: t.textTheme.labelSmall?.copyWith(color: color),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: LinearProgressIndicator(
                            value: s.fraction,
                            minHeight: 5,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${s.progress}/${s.def.target}',
                          style: t.textTheme.labelSmall,
                        ),
                      ],
                    ),
                ],
              ),
            ),
            if (s.unlocked) Icon(Icons.verified_rounded, color: color),
          ],
        ),
      ),
    );
  }
}
