import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../core/providers/app_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/calendar.dart';
import '../../../../core/utils/format.dart';
import '../../../../domain/usecases/overview_usecase.dart';

/// Board view for scheduled challenges (weekly, monthly, daily, 52-week...).
/// Each planned instalment is a box; what you have saved fills them in order,
/// so extra savings fill upcoming boxes and any leftover shows as partial
/// progress on the next one.
class PlanBoardCard extends ConsumerWidget {
  const PlanBoardCard({super.key, required this.o});
  final ChallengeOverview o;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(plannerProvider).planFor(o.challenge);
    if (plan == null || plan.items.isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context);
    final today = dateOnly(ref.watch(clockProvider)());
    var credit = o.saved.minor < 0 ? 0 : o.saved.minor;
    var filled = 0;
    final fills = <double>[];
    for (final i in plan.items) {
      final need = i.amount.minor;
      if (credit >= need) {
        fills.add(1);
        credit -= need;
        filled++;
      } else {
        fills.add(credit > 0 ? credit / need : 0);
        credit = 0;
      }
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Savings board', style: t.textTheme.titleMedium),
                ),
                Text(
                  '$filled / ${plan.items.length} filled',
                  style: t.textTheme.labelLarge?.copyWith(
                    color: AppColors.success,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Every saving fills the next boxes in order, even future ones.',
              style: t.textTheme.bodySmall?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 76,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1,
              ),
              itemCount: plan.items.length,
              itemBuilder: (_, i) {
                final item = plan.items[i];
                final f = fills[i];
                final overdue =
                    f < 1 &&
                    item.dueDate != null &&
                    item.dueDate!.isBefore(today);
                final done = f >= 1;
                final fg = done
                    ? Colors.white
                    : overdue
                    ? AppColors.danger
                    : t.colorScheme.onSurface;
                return Container(
                  decoration: BoxDecoration(
                    color: done
                        ? AppColors.success
                        : overdue
                        ? AppColors.danger.withValues(alpha: 0.12)
                        : t.colorScheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: done
                        ? null
                        : Border.all(
                            color: overdue
                                ? AppColors.danger
                                : t.colorScheme.outlineVariant.withValues(
                                    alpha: 0.5,
                                  ),
                          ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(11),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (f > 0 && !done)
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: FractionallySizedBox(
                              heightFactor: f,
                              widthFactor: 1,
                              child: ColoredBox(
                                color: AppColors.success.withValues(
                                  alpha: 0.35,
                                ),
                              ),
                            ),
                          ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (done)
                                const Icon(
                                  Icons.check_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              Text(
                                item.amount.format(compact: true),
                                style: TextStyle(
                                  color: fg,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                              if (item.dueDate != null)
                                Text(
                                  formatShort(item.dueDate!),
                                  style: TextStyle(
                                    color: fg.withValues(alpha: 0.8),
                                    fontSize: 10,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
