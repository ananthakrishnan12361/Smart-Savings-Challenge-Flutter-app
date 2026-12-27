import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/enums.dart';
import '../../domain/entities/ledger_entry.dart';
import '../../domain/entities/savings_board.dart';
import '../../domain/services/challenge_planner.dart';
import '../../domain/strategies/strategy_registry.dart';
import '../../domain/usecases/challenge_service.dart';
import '../../domain/usecases/overview_usecase.dart';
import '../../domain/usecases/savings_service.dart';
import '../database/database_providers.dart';

/// Injectable clock so tests (and timezone-sensitive logic) control "now".
final clockProvider = Provider<DateTime Function()>((_) => DateTime.now);

final strategyRegistryProvider = Provider((_) => StrategyRegistry.defaults());
final plannerProvider = Provider(
  (ref) => ChallengePlanner(ref.watch(strategyRegistryProvider)),
);

final overviewUseCaseProvider = Provider(
  (ref) => OverviewUseCase(
    challenges: ref.watch(challengeRepositoryProvider),
    ledger: ref.watch(ledgerRepositoryProvider),
    planner: ref.watch(plannerProvider),
  ),
);

final challengeServiceProvider = Provider((ref) {
  final db = ref.watch(appDatabaseProvider);
  return ChallengeService(
    challenges: ref.watch(challengeRepositoryProvider),
    boards: ref.watch(boardRepositoryProvider),
    registry: ref.watch(strategyRegistryProvider),
    runInTransaction: <T>(Future<T> Function() action) =>
        db.transaction(action),
    clock: ref.watch(clockProvider),
  );
});

final savingsServiceProvider = Provider(
  (ref) => SavingsService(
    ledger: ref.watch(ledgerRepositoryProvider),
    challenges: ref.watch(challengeRepositoryProvider),
    overviews: ref.watch(overviewUseCaseProvider),
    settings: ref.watch(settingsRepositoryProvider),
    clock: ref.watch(clockProvider),
  ),
);

/// All non-deleted challenges with computed progress, streaks and predictions.
/// Recomputed whenever challenges, ledger or board boxes change.
final overviewsProvider = StreamProvider<List<ChallengeOverview>>((ref) async* {
  final db = ref.watch(appDatabaseProvider);
  final useCase = ref.watch(overviewUseCaseProvider);
  final clock = ref.watch(clockProvider);
  yield await useCase.loadAll(clock());
  final updates = db.tableUpdates(
    TableUpdateQuery.onAllTables([
      db.challenges,
      db.ledgerEntries,
      db.boardItems,
    ]),
  );
  await for (final _ in updates) {
    yield await useCase.loadAll(clock());
  }
});

final overviewProvider =
    Provider.family<AsyncValue<ChallengeOverview?>, String>((ref, id) {
      return ref.watch(overviewsProvider).whenData((list) {
        for (final o in list) {
          if (o.challenge.id == id) return o;
        }
        return null;
      });
    });

final boardProvider = FutureProvider.family<SavingsBoard?, String>((
  ref,
  challengeId,
) {
  ref.watch(overviewsProvider); // refresh together with challenge changes
  return ref.watch(boardRepositoryProvider).boardForChallenge(challengeId);
});

final boardItemsProvider = StreamProvider.family<List<BoardItem>, String>(
  (ref, boardId) => ref.watch(boardRepositoryProvider).watchItems(boardId),
);

final recentEntriesProvider = StreamProvider<List<LedgerEntry>>(
  (ref) => ref.watch(ledgerRepositoryProvider).watchRecent(limit: 5),
);

/// Convenience: only challenges that are running.
final activeOverviewsProvider = Provider<AsyncValue<List<ChallengeOverview>>>(
  (ref) => ref
      .watch(overviewsProvider)
      .whenData(
        (l) => l
            .where((o) => o.challenge.status == ChallengeStatus.active)
            .toList(),
      ),
);

/// User choice: fill the smallest or the biggest board boxes first.
final boardFillOrderProvider = StreamProvider<BoardFillOrder>(
  (ref) => ref
      .watch(settingsRepositoryProvider)
      .watch<String>(boardFillOrderKey)
      .map(
        (v) => enumByName(
          BoardFillOrder.values,
          v ?? '',
          BoardFillOrder.smallestFirst,
        ),
      ),
);
