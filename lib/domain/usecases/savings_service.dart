import '../../core/money/money.dart';
import '../engines/streak_engine.dart';
import '../entities/enums.dart';
import '../entities/ledger_entry.dart';
import '../repositories/challenge_repository.dart';
import '../repositories/ledger_repository.dart';
import 'overview_usecase.dart';

/// What happened when a contribution was recorded. The UI uses it to show
/// celebrations; nothing here is persisted twice.
class RecordOutcome {
  const RecordOutcome({
    required this.entries,
    required this.challengeCompleted,
    this.newStreakMilestone,
  });
  final List<LedgerEntry> entries;
  final bool challengeCompleted;
  final int? newStreakMilestone;
}

/// Records explicitly confirmed contributions and keeps derived state
/// (completion status, milestone detection) consistent.
class SavingsService {
  SavingsService({
    required this.ledger,
    required this.challenges,
    required this.overviews,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final LedgerRepository ledger;
  final ChallengeRepository challenges;
  final OverviewUseCase overviews;
  final DateTime Function() _now;

  Future<RecordOutcome> confirm({
    required String challengeId,
    required Money amount,
    required DateTime on,
    EntryKind kind = EntryKind.savings,
    String note = '',
  }) => _record(
    challengeId,
    () async => [
      await ledger.confirmContribution(
        challengeId: challengeId,
        amount: amount,
        occurredOn: on,
        kind: kind,
        note: note,
      ),
    ],
  );

  Future<RecordOutcome> completeBoxes({
    required String challengeId,
    required List<String> boxIds,
    required DateTime on,
    EntryKind kind = EntryKind.savings,
    String note = '',
  }) => _record(
    challengeId,
    () => ledger.completeBoxes(
      challengeId: challengeId,
      boardItemIds: boxIds,
      occurredOn: on,
      kind: kind,
      note: note,
    ),
  );

  Future<void> reverse(LedgerEntry e, {String note = ''}) async {
    await ledger.reverse(e.id, note: note);
    await _syncCompletion(e.challengeId);
  }

  Future<void> correct(
    LedgerEntry e,
    Money newAmount, {
    String note = '',
  }) async {
    await ledger.correct(e.id, newAmount: newAmount, note: note);
    await _syncCompletion(e.challengeId);
  }

  Future<RecordOutcome> _record(
    String challengeId,
    Future<List<LedgerEntry>> Function() action,
  ) async {
    final before =
        (await overviews.load(challengeId, _now()))?.streak.currentStreak ?? 0;
    final entries = await action();
    final completed = await _syncCompletion(challengeId);
    final after =
        (await overviews.load(challengeId, _now()))?.streak.currentStreak ?? 0;
    final newlyReached = StreakEngine.reachedMilestones(after)
        .where((m) => m > before)
        .toList();
    return RecordOutcome(
      entries: entries,
      challengeCompleted: completed,
      newStreakMilestone: newlyReached.isEmpty ? null : newlyReached.last,
    );
  }

  /// Marks the challenge completed once saved >= target, and reopens it if a
  /// reversal drops it below the target again. Returns true if it just completed.
  Future<bool> _syncCompletion(String challengeId) async {
    final c = await challenges.getById(challengeId);
    if (c == null || c.target.minor <= 0) return false;
    final saved = await challenges.savedAmount(challengeId);
    if (saved >= c.target && c.status == ChallengeStatus.active) {
      await challenges.setStatus(challengeId, ChallengeStatus.completed);
      return true;
    }
    if (saved < c.target && c.status == ChallengeStatus.completed) {
      await challenges.setStatus(challengeId, ChallengeStatus.active);
    }
    return false;
  }
}
