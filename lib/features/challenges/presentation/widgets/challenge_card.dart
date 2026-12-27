import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/calendar.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/progress_ring.dart';
import '../../../../core/widgets/ui_kit.dart';
import '../../../../domain/entities/enums.dart';
import '../../../../domain/usecases/overview_usecase.dart';

String strategyLabel(StrategyType t) => switch (t) {
  StrategyType.numberBoard => 'Savings board',
  StrategyType.progressiveDaily => 'Progressive daily',
  StrategyType.fixedDaily => 'Fixed daily',
  StrategyType.weekly => 'Weekly',
  StrategyType.monthly => 'Monthly',
  StrategyType.fiftyTwoWeek => '52-week',
  StrategyType.custom => 'Custom',
};

({String label, Color color}) statusStyle(ChallengeStatus s) => switch (s) {
  ChallengeStatus.active => (label: 'Active', color: AppColors.success),
  ChallengeStatus.paused => (label: 'Paused', color: AppColors.warning),
  ChallengeStatus.completed => (label: 'Completed', color: AppColors.primary),
  ChallengeStatus.cancelled => (label: 'Cancelled', color: AppColors.danger),
};

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final ChallengeStatus status;

  @override
  Widget build(BuildContext context) {
    final s = statusStyle(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: s.color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        s.label,
        style: TextStyle(
          color: s.color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

class ChallengeCard extends StatelessWidget {
  const ChallengeCard({super.key, required this.overview, required this.onTap});
  final ChallengeOverview overview;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = overview.challenge;
    final inv = c.category == EntryKind.investment;
    final st = statusStyle(c.status);
    final done = c.status == ChallengeStatus.completed;
    final ringColor = done
        ? AppColors.primary
        : inv
        ? AppColors.warning
        : AppColors.accent;
    final streak = overview.streak.currentStreak;
    final missed = overview.streak.missedCount;
    final today = dateOnly(DateTime.now());
    final showNext =
        c.status == ChallengeStatus.active && overview.nextDue != null;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              ProgressRing(
                percent: overview.percent,
                size: 64,
                strokeWidth: 7,
                trackColor: t.colorScheme.onSurface.withValues(alpha: 0.09),
                colors: [ringColor, ringColor.withValues(alpha: 0.65)],
                child: done
                    ? Icon(Icons.check_rounded, color: ringColor, size: 28)
                    : Text(
                        '${overview.percent.toStringAsFixed(0)}%',
                        style: t.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.title,
                            style: t.textTheme.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (c.status != ChallengeStatus.active) ...[
                          const SizedBox(width: 8),
                          StatusChip(c.status),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${strategyLabel(c.strategyType)} • ${inv ? 'Investment' : 'Savings'}',
                      style: t.textTheme.bodySmall?.copyWith(
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: overview.saved.format(),
                            style: t.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          TextSpan(
                            text: ' of ${c.target.format()}',
                            style: t.textTheme.bodySmall?.copyWith(
                              color: t.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (streak >= 3 || missed > 0 || showNext) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (streak >= 3)
                            Pill(
                              '$streak',
                              icon: Icons.local_fire_department_rounded,
                              color: AppColors.warning,
                            ),
                          if (missed > 0)
                            Pill(
                              '$missed missed',
                              icon: Icons.schedule_rounded,
                              color: AppColors.danger,
                            ),
                          if (showNext)
                            Pill(
                              '${relativeDay(overview.nextDue!, today)}'
                              '${overview.nextDueAmount == null ? '' : ' • ${overview.nextDueAmount!.format()}'}',
                              icon: Icons.event_rounded,
                              color: st.color == AppColors.success
                                  ? t.colorScheme.primary
                                  : st.color,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
