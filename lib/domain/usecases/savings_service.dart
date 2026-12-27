import '../../core/money/money.dart';
import '../engines/streak_engine.dart';
import '../entities/enums.dart';
import '../entities/failures.dart';
import '../entities/ledger_entry.dart';
import '../entities/savings_board.dart';
import '../repositories/challenge_repository.dart';
import '../repositories/ledger_repository.dart';
import '../repositories/settings_repository.dart';
import 'overview_usecase.dart';

/// What happened when a contribution was recorded. The UI uses it to show
/// celebrations; nothing here is persisted twice.
class RecordOutcome {
  const RecordOutcome({
    required this.entries,
    required this.challengeCompleted,
    this.newStreakMilestone,
    this.fill,
  });

  /// Board boxes filled / progress after this entry (number boards only).
  final BoardFill? fill;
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
    this.settings,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final LedgerRepository ledger;
  final ChallengeRepository challenges;
  final OverviewUseCase overviews;
  final SettingsRepository? settings;
  final DateTime Function() _now;

  Future<RecordOutcome> confirm({
    required String challengeId,
    required Money amount,
    required DateTime on,
    EntryKind kind = EntryKind.savings,
    String note = '',
  }) async {
    final left = await remaining(challengeId);
    if (left != null && amount > left) {
      throw InvalidEntryFailure(
        left.minor <= 0
            ? 'This goal is already fully saved.'
            : 'Only ${left.format()} is left to reach this goal.',
      );
    }
    return _record(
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
      rebalance: true,
    );
  }

  Future<BoardFill> _rebalance(String challengeId) async {
    final name = await settings?.get<String>(boardFillOrderKey);
    final order = enumByName(
      BoardFillOrder.values,
      name ?? '',
      BoardFillOrder.smallestFirst,
    );
    return ledger.rebalanceBoard(challengeId, order: order);
  }

  /// Amount still needed to reach the target (never negative), or null if the
  /// challenge does not exist.
  Future<Money?> remaining(String challengeId) async {
    final c = await challenges.getById(challengeId);
    if (c == null) return null;
    final saved = await challenges.savedAmount(challengeId);
    final left = c.target - saved;
    return left.minor < 0 ? Money.zero(c.target.currency) : left;
  }

  /// Records money the user took out of the challenge ("I used my savings").
  /// Boxes reopen and a completed challenge becomes active again.
  Future<void> withdraw({
    required String challengeId,
    required Money amount,
    required DateTime on,
    String note = '',
  }) async {
    await ledger.withdraw(
      challengeId: challengeId,
      amount: amount,
      occurredOn: on,
      note: note,
    );
    await _rebalance(challengeId);
    await _syncCompletion(challengeId);
  }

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
    await _rebalance(e.challengeId);
    await _syncCompletion(e.challengeId);
  }

  Future<void> correct(
    LedgerEntry e,
    Money newAmount, {
    String note = '',
  }) async {
    await ledger.correct(e.id, newAmount: newAmount, note: note);
    await _rebalance(e.challengeId);
    await _syncCompletion(e.challengeId);
  }

  Future<RecordOutcome> _record(
    String challengeId,
    Future<List<LedgerEntry>> Function() action, {
    bool rebalance = false,
  }) async {
    final before =
        (await overviews.load(challengeId, _now()))?.streak.currentStreak ?? 0;
    final entries = await action();
    final fill = rebalance ? await _rebalance(challengeId) : null;
    final completed = await _syncCompletion(challengeId);
    final after =
        (await overviews.load(challengeId, _now()))?.streak.currentStreak ?? 0;
    final newlyReached = StreakEngine.reachedMilestones(after)
        .where((m) => m > before)
        .toList();
    return RecordOutcome(
      entries: entries,
      challengeCompleted: completed,
      fill: fill,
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
