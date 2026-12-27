import 'package:material_ui/material_ui.dart';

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
