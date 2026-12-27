import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/widgets/responsive_body.dart';
import '../../../core/widgets/state_views.dart';
import 'widgets/challenge_card.dart';

class ChallengesScreen extends ConsumerWidget {
  const ChallengesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(overviewsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Challenges')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/challenges/new'),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New challenge'),
      ),
      body: SafeArea(
        child: async.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(
            message: 'Could not load challenges.',
            onRetry: () => ref.invalidate(overviewsProvider),
          ),
          data: (list) {
            if (list.isEmpty) {
              return EmptyState(
                icon: Icons.flag_rounded,
                title: 'No challenges yet',
                message: 'Create a savings board, a daily habit or a monthly goal and start your streak.',
                actionLabel: 'Create challenge',
                onAction: () => context.push('/challenges/new'),
              );
            }
            return ResponsiveBody(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  96,
                ),
                itemCount: list.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.md),
                itemBuilder: (_, i) => ChallengeCard(
                  overview: list[i],
                  onTap: () =>
                      context.push('/challenge/${list[i].challenge.id}'),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
