import '../../core/money/money.dart';
import '../entities/enums.dart';
import '../entities/ledger_entry.dart';
import '../entities/savings_board.dart';

abstract interface class LedgerRepository {
  /// Records an explicitly confirmed contribution of a free amount.
  Future<LedgerEntry> confirmContribution({
    required String challengeId,
    required Money amount,
    required DateTime occurredOn,
    EntryKind kind = EntryKind.savings,
    StrategyType? strategy,
    String note = '',
  });

  /// Completes one or more board boxes atomically: one ledger entry per box
  /// (amount = box amount). Rejected entirely if any box is already completed.
  Future<List<LedgerEntry>> completeBoxes({
    required String challengeId,
    required List<String> boardItemIds,
    required DateTime occurredOn,
    EntryKind kind = EntryKind.savings,
    String note = '',
  });

  /// Records money the user took out of this challenge (negative entry).
  /// Rejected if it is more than the current balance.
  Future<LedgerEntry> withdraw({
    required String challengeId,
    required Money amount,
    required DateTime occurredOn,
    String note = '',
  });

  /// Matches the challenge's saved balance to its board: fills pending boxes
  /// in order while the unallocated credit covers them (boxes filled this way
  /// have no entry of their own: the money is already in the ledger) and
  /// reopens the latest boxes if the balance dropped below what they hold.
  Future<BoardFill> rebalanceBoard(
    String challengeId, {
    BoardFillOrder order = BoardFillOrder.smallestFirst,
  });

  /// Appends a negative entry cancelling [entryId] and reopens its boxes.
  Future<LedgerEntry> reverse(String entryId, {String note = ''});

  /// Reverse + new contribution with the corrected amount, atomically.
  Future<LedgerEntry> correct(
    String entryId, {
    required Money newAmount,
    String note = '',
  });

  Stream<List<LedgerEntry>> watchForChallenge(String challengeId);
  Future<List<LedgerEntry>> forChallenge(String challengeId);
  Future<List<LedgerEntry>> recent({int limit = 20});
  Stream<List<LedgerEntry>> watchRecent({int limit = 20});

  /// Entries (including reversals) in [from]..[to] inclusive, oldest first.
  Future<List<LedgerEntry>> between(
    DateTime from,
    DateTime to, {
    String? challengeId,
  });

  /// Entries that have not been reversed (net view for history screens).
  Future<Set<String>> reversedIds(String challengeId);
}
