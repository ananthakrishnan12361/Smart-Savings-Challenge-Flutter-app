import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/achievement_repository_impl.dart';
import '../../domain/entities/achievement.dart';
import '../../domain/repositories/achievement_repository.dart';
import '../../domain/usecases/achievement_service.dart';
import '../database/database_providers.dart';
import 'app_providers.dart';

final achievementRepositoryProvider = Provider<AchievementRepository>(
  (ref) => DriftAchievementRepository(ref.watch(appDatabaseProvider)),
);

final achievementServiceProvider = Provider(
  (ref) => AchievementService(
    overviews: ref.watch(overviewUseCaseProvider),
    repository: ref.watch(achievementRepositoryProvider),
    clock: ref.watch(clockProvider),
  ),
);

/// Every badge with its progress. Recomputed when data or unlocks change.
final achievementStatusesProvider = FutureProvider<List<AchievementStatus>>((
  ref,
) {
  ref.watch(overviewsProvider);
  ref.watch(_unlockedProvider);
  return ref.watch(achievementServiceProvider).statuses();
});

final _unlockedProvider = StreamProvider(
  (ref) => ref.watch(achievementRepositoryProvider).watchUnlocked(),
);

/// Badges earned since the last time the UI showed them.
class NewBadgesNotifier extends Notifier<List<AchievementDef>> {
  @override
  List<AchievementDef> build() => const [];
  void add(List<AchievementDef> defs) => state = defs;
  void clear() => state = const [];
}

final newBadgesProvider =
    NotifierProvider<NewBadgesNotifier, List<AchievementDef>>(
      NewBadgesNotifier.new,
    );

/// Watch once near the root: unlocks badges whenever the data changes.
final achievementSyncProvider = Provider<void>((ref) {
  final service = ref.watch(achievementServiceProvider);
  Future<void> run() async {
    try {
      final fresh = await service.sync();
      if (fresh.isNotEmpty && ref.mounted) {
        ref.read(newBadgesProvider.notifier).add(fresh);
      }
    } catch (_) {}
  }

  run();
  ref.listen(overviewsProvider, (_, next) {
    if (next.hasValue) run();
  });
});
