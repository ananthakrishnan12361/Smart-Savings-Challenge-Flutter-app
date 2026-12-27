import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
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
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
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
                  StatusChip(c.status),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                '${strategyLabel(c.strategyType)} • ${c.category == EntryKind.investment ? 'Investment' : 'Savings'}',
                style: t.textTheme.bodySmall?.copyWith(
                  color: t.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: overview.percent / 100),
                duration: const Duration(milliseconds: 800),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(value: v, minHeight: 10),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    overview.saved.format(),
                    style: t.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    ' of ${c.target.format()}',
                    style: t.textTheme.bodySmall,
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.local_fire_department_rounded,
                    size: 18,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    '${overview.streak.currentStreak}',
                    style: t.textTheme.labelLarge,
                  ),
                  if (overview.streak.missedCount > 0) ...[
                    const SizedBox(width: 10),
                    const Icon(
                      Icons.schedule_rounded,
                      size: 16,
                      color: AppColors.danger,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      '${overview.streak.missedCount}',
                      style: t.textTheme.labelLarge?.copyWith(
                        color: AppColors.danger,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
