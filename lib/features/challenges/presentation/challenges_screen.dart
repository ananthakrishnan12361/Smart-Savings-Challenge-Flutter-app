import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/money/money.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/widgets/responsive_body.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/usecases/overview_usecase.dart';
import 'widgets/challenge_card.dart';

enum _Filter { all, active, completed, investments }

class ChallengesScreen extends ConsumerStatefulWidget {
  const ChallengesScreen({super.key});

  @override
  ConsumerState<ChallengesScreen> createState() => _ChallengesScreenState();
}

class _ChallengesScreenState extends ConsumerState<ChallengesScreen> {
  _Filter _filter = _Filter.all;

  bool _match(ChallengeOverview o) => switch (_filter) {
    _Filter.all => true,
    _Filter.active =>
      o.challenge.status == ChallengeStatus.active ||
          o.challenge.status == ChallengeStatus.paused,
    _Filter.completed => o.challenge.status == ChallengeStatus.completed,
    _Filter.investments => o.challenge.category == EntryKind.investment,
  };

  static String _label(_Filter f) => switch (f) {
    _Filter.all => 'All',
    _Filter.active => 'Active',
    _Filter.completed => 'Completed',
    _Filter.investments => 'Investments',
  };

  @override
  Widget build(BuildContext context) {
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
            final shown = list.where(_match).toList();
            final active = list
                .where((o) => o.challenge.status == ChallengeStatus.active)
                .length;
            final primary = list.first.challenge.currency;
            var saved = Money.zero(primary);
            for (final o in list) {
              if (o.challenge.currency.code == primary.code) saved += o.saved;
            }
            return ResponsiveBody(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  96,
                ),
                children: [
                  Text(
                    '$active active • ${saved.whole.format()} saved',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final f in _Filter.values) ...[
                          ChoiceChip(
                            label: Text(_label(f)),
                            selected: _filter == f,
                            onSelected: (_) => setState(() => _filter = f),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (shown.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(AppSpacing.xl),
                      child: Center(child: Text('Nothing in this filter yet.')),
                    ),
                  for (final o in shown) ...[
                    ChallengeCard(
                      overview: o,
                      onTap: () => context.push('/challenge/${o.challenge.id}'),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
