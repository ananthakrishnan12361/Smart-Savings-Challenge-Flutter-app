import 'package:material_ui/material_ui.dart';

import '../../domain/entities/savings_board.dart';
import '../../domain/usecases/savings_service.dart';
import '../theme/app_colors.dart';
import 'confetti.dart';

/// Shows a short, lightweight celebration when a challenge completes or a
/// streak milestone is reached. Badges are announced separately (see achievement_providers).
Future<void> celebrateOutcome(
  BuildContext context,
  RecordOutcome outcome,
) async {
  final String title;
  final String body;
  final IconData icon;
  final fill = outcome.fill;
  if (fill != null && fill.filled.isNotEmpty) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => _BoxesFilledDialog(outcome: outcome, fill: fill),
    );
    return;
  }
  if (outcome.challengeCompleted) {
    title = 'Challenge completed!';
    body = 'You reached your target. Amazing consistency.';
    icon = Icons.emoji_events_rounded;
  } else if (outcome.newStreakMilestone case final m?) {
    title = '$m-streak reached!';
    body = 'You have stayed on schedule $m times in a row.';
    icon = Icons.local_fire_department_rounded;
  } else {
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            height: 0,
            child: OverflowBox(
              maxHeight: 140,
              alignment: Alignment.topCenter,
              child: ConfettiBurst(),
            ),
          ),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: Curves.elasticOut,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.accentGradient,
              ),
              child: Icon(icon, size: 48, color: Colors.white),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: Theme.of(ctx).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(body, textAlign: TextAlign.center),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Great'),
        ),
      ],
    ),
  );
}

/// Short, encouraging line about what the saved money did on the board.
String fillMessage(BoardFill fill, {required bool completed}) {
  if (completed) return 'Board complete. You did it, every box is filled!';
  final n = fill.filled.length;
  final next = fill.next;
  final head = n >= 5
      ? 'What a push! $n boxes filled at once.'
      : n > 1
      ? 'Great move! $n boxes filled.'
      : 'Nice! One more box filled.';
  if (next != null && fill.credit.minor > 0) {
    final need = next.amount - fill.credit;
    return '$head ${fill.credit.format()} is already working on the next '
        'box. Just ${need.format()} more to fill it.';
  }
  return '$head Keep the momentum going.';
}

class _BoxesFilledDialog extends StatelessWidget {
  const _BoxesFilledDialog({required this.outcome, required this.fill});
  final RecordOutcome outcome;
  final BoardFill fill;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final shown = fill.filled.length > 30
        ? fill.filled.sublist(0, 30)
        : fill.filled;
    final extra = fill.filled.length - shown.length;
    final next = fill.next;
    return AlertDialog(
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              height: 0,
              child: OverflowBox(
                maxHeight: 140,
                alignment: Alignment.topCenter,
                child: ConfettiBurst(),
              ),
            ),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppColors.accentGradient,
                ),
                child: const Icon(
                  Icons.grid_on_rounded,
                  size: 40,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '${fill.filled.length} box${fill.filled.length == 1 ? '' : 'es'} filled',
              style: t.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < shown.length; i++)
                  TweenAnimationBuilder<double>(
                    key: ValueKey(shown[i].id),
                    tween: Tween(begin: 0, end: 1),
                    duration: Duration(milliseconds: 260 + i * 70),
                    curve: Curves.easeOutBack,
                    builder: (_, v, child) => Opacity(
                      opacity: v.clamp(0.0, 1.0),
                      child: Transform.scale(scale: v, child: child),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.success,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.check_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            shown[i].amount.format(compact: true),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (extra > 0)
                  Text('+$extra more', style: t.textTheme.labelLarge),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              fillMessage(fill, completed: outcome.challengeCompleted),
              textAlign: TextAlign.center,
            ),
            if (next != null && fill.credit.minor > 0) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(
                    begin: 0,
                    end: (fill.credit.minor / next.amount.minor).clamp(
                      0.0,
                      1.0,
                    ),
                  ),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => LinearProgressIndicator(
                    value: v,
                    minHeight: 10,
                    color: AppColors.accent,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${fill.credit.format()} of ${next.amount.format()}',
                style: t.textTheme.labelMedium,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Keep going'),
        ),
      ],
    );
  }
}
