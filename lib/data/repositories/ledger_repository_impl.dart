import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';
import '../../core/database/json_codec.dart';
import '../../core/money/currency.dart';
import '../../core/money/money.dart';
import '../../core/utils/date_key.dart';
import '../../domain/entities/enums.dart';
import '../../domain/entities/failures.dart';
import '../../domain/entities/ledger_entry.dart';
import '../../domain/entities/savings_board.dart';
import '../../domain/repositories/ledger_repository.dart';

class DriftLedgerRepository implements LedgerRepository {
  DriftLedgerRepository(
    this._db, {
    DateTime Function()? clock,
    String Function()? newId,
  }) : _now = clock ?? DateTime.now,
       _newId = newId ?? (() => const Uuid().v4());

  final AppDatabase _db;
  final DateTime Function() _now;
  final String Function() _newId;

  static LedgerEntry toEntity(LedgerRow r) => LedgerEntry(
    id: r.id,
    challengeId: r.challengeId,
    amount: Money(r.amountMinor, Currency.fromCode(r.currency)),
    occurredOn: fromDateKey(r.occurredOn),
    kind: enumByName(EntryKind.values, r.kind, EntryKind.savings),
    entryType: enumByName(
      EntryType.values,
      r.entryType,
      EntryType.contribution,
    ),
    strategyType: r.strategyType.isEmpty
        ? null
        : enumByName(StrategyType.values, r.strategyType, StrategyType.custom),
    reversesId: r.reversesId,
    note: r.note,
    createdAt: r.createdAt,
  );

  @override
  Future<LedgerEntry> confirmContribution({
    required String challengeId,
    required Money amount,
    required DateTime occurredOn,
    EntryKind kind = EntryKind.savings,
    StrategyType? strategy,
    String note = '',
  }) {
    if (amount.minor <= 0) {
      throw const InvalidEntryFailure('Amount must be greater than zero.');
    }
    return _db.transaction(() async {
      final ch = await _requireChallenge(challengeId, amount.currency);
      final entry = await _insert(
        challengeId: challengeId,
        amount: amount,
        occurredOn: occurredOn,
        kind: kind,
        strategy: strategy,
        note: note,
        entryType: EntryType.contribution,
      );
      await _touch(ch.id);
      return entry;
    });
  }

  @override
  Future<List<LedgerEntry>> completeBoxes({
    required String challengeId,
    required List<String> boardItemIds,
    required DateTime occurredOn,
    EntryKind kind = EntryKind.savings,
    String note = '',
  }) {
    final ids = boardItemIds.toSet().toList();
    if (ids.isEmpty) {
      throw const InvalidEntryFailure('Select at least one box.');
    }
    return _db.transaction(() async {
      final items = await (_db.select(
        _db.boardItems,
      )..where((t) => t.id.isIn(ids))).get();
      if (items.length != ids.length) {
        throw const NotFoundFailure('Board box not found.');
      }
      if (items.any((i) => i.status == BoardItemStatus.completed.name)) {
        throw const DuplicateCompletionFailure();
      }
      final boardIds = items.map((i) => i.boardId).toSet();
      final boards = await (_db.select(
        _db.boards,
      )..where((t) => t.id.isIn(boardIds))).get();
      if (boards.any((b) => b.challengeId != challengeId)) {
        throw const InvalidEntryFailure(
          'Box does not belong to this challenge.',
        );
      }
      final ch = await _requireChallenge(challengeId, null);
      final currency = Currency.fromCode(ch.currency);
      items.sort((a, b) => a.sequence.compareTo(b.sequence));
      final out = <LedgerEntry>[];
      for (final item in items) {
        final entry = await _insert(
          challengeId: challengeId,
          amount: Money(item.amountMinor, currency),
          occurredOn: occurredOn,
          kind: kind,
          strategy: StrategyType.numberBoard,
          note: note,
          entryType: EntryType.contribution,
        );
        await (_db.update(
          _db.boardItems,
        )..where((t) => t.id.equals(item.id))).write(
          BoardItemsCompanion(
            status: Value(BoardItemStatus.completed.name),
            completedEntryId: Value(entry.id),
            completedAt: Value(_now()),
          ),
        );
        out.add(entry);
      }
      await _touch(challengeId);
      return out;
    });
  }

  Future<ChallengeRow> _requireChallenge(String id, Currency? mustMatch) async {
    final ch = await (_db.select(
      _db.challenges,
    )..where((t) => t.id.equals(id) & t.deletedAt.isNull())).getSingleOrNull();
    if (ch == null) throw NotFoundFailure('Challenge $id not found.');
    if (mustMatch != null && ch.currency != mustMatch.code) {
      throw const InvalidEntryFailure('Currency does not match the challenge.');
    }
    return ch;
  }

  Future<void> _touch(String challengeId) =>
      (_db.update(_db.challenges)..where((t) => t.id.equals(challengeId)))
          .write(ChallengesCompanion(updatedAt: Value(_now())));

  Future<LedgerEntry> _insert({
    required String challengeId,
    required Money amount,
    required DateTime occurredOn,
    required EntryKind kind,
    required StrategyType? strategy,
    required String note,
    required EntryType entryType,
    Map<String, dynamic> extra = const {},
  }) async {
    final id = _newId();
    await _db
        .into(_db.ledgerEntries)
        .insert(
          LedgerEntriesCompanion.insert(
            id: id,
            challengeId: challengeId,
            amountMinor: amount.minor,
            currency: amount.currency.code,
            occurredOn: toDateKey(occurredOn),
            kind: kind.name,
            entryType: entryType.name,
            strategyType: Value(strategy?.name ?? ''),
            note: Value(note),
            extra: Value(encodeJson(extra)),
            createdAt: _now(),
          ),
        );
    final row = await (_db.select(
      _db.ledgerEntries,
    )..where((t) => t.id.equals(id))).getSingle();
    return toEntity(row);
  }

  @override
  Future<LedgerEntry> withdraw({
    required String challengeId,
    required Money amount,
    required DateTime occurredOn,
    String note = '',
  }) {
    if (amount.minor <= 0) {
      throw const InvalidEntryFailure('Amount must be greater than zero.');
    }
    return _db.transaction(() async {
      await _requireChallenge(challengeId, amount.currency);
      final sum = _db.ledgerEntries.amountMinor.sum();
      final row =
          await (_db.selectOnly(_db.ledgerEntries)
                ..addColumns([sum])
                ..where(_db.ledgerEntries.challengeId.equals(challengeId)))
              .getSingle();
      final saved = row.read(sum) ?? 0;
      if (amount.minor > saved) {
        throw const InvalidEntryFailure(
          'You cannot use more than the saved balance.',
        );
      }
      final entry = await _insert(
        challengeId: challengeId,
        amount: Money(-amount.minor, amount.currency),
        occurredOn: occurredOn,
        kind: EntryKind.savings,
        strategy: null,
        note: note,
        entryType: EntryType.withdrawal,
      );
      await _touch(challengeId);
      return entry;
    });
  }

  @override
  Future<BoardFill> rebalanceBoard(String challengeId) =>
      _db.transaction(() async {
        final ch = await _requireChallenge(challengeId, null);
        final cur = Currency.fromCode(ch.currency);
        final board =
            await (_db.select(_db.boards)
                  ..where((t) => t.challengeId.equals(challengeId))
                  ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
                  ..limit(1))
                .getSingleOrNull();
        if (board == null) return BoardFill(credit: Money.zero(cur));
        final sum = _db.ledgerEntries.amountMinor.sum();
        final srow =
            await (_db.selectOnly(_db.ledgerEntries)
                  ..addColumns([sum])
                  ..where(_db.ledgerEntries.challengeId.equals(challengeId)))
                .getSingle();
        final saved = srow.read(sum) ?? 0;
        final rows =
            await (_db.select(_db.boardItems)
                  ..where((t) => t.boardId.equals(board.id))
                  ..orderBy([(t) => OrderingTerm.asc(t.sequence)]))
                .get();
        BoardItem toItem(BoardItemRow r) => BoardItem(
          id: r.id,
          boardId: r.boardId,
          amount: Money(r.amountMinor, cur),
          sequence: r.sequence,
        );
        var done = 0;
        for (final r in rows) {
          if (r.status == BoardItemStatus.completed.name) done += r.amountMinor;
        }
        var credit = saved - done;
        final filled = <BoardItem>[];
        final unfilled = <BoardItem>[];
        if (credit < 0) {
          // Balance dropped: reopen the latest boxes first until it matches.
          for (final r in rows.reversed) {
            if (credit >= 0) break;
            if (r.status != BoardItemStatus.completed.name) continue;
            await (_db.update(
              _db.boardItems,
            )..where((t) => t.id.equals(r.id))).write(
              const BoardItemsCompanion(
                status: Value('pending'),
                completedEntryId: Value(null),
                completedAt: Value(null),
              ),
            );
            credit += r.amountMinor;
            unfilled.add(toItem(r));
          }
        }
        BoardItemRow? next;
        final unfilledIds = unfilled.map((u) => u.id).toSet();
        for (final r in rows) {
          final isPending =
              r.status != BoardItemStatus.completed.name ||
              unfilledIds.contains(r.id);
          if (!isPending) continue;
          if (credit >= r.amountMinor && credit > 0) {
            await (_db.update(
              _db.boardItems,
            )..where((t) => t.id.equals(r.id))).write(
              BoardItemsCompanion(
                status: Value(BoardItemStatus.completed.name),
                completedEntryId: const Value(null),
                completedAt: Value(_now()),
              ),
            );
            credit -= r.amountMinor;
            filled.add(toItem(r));
            unfilledIds.remove(r.id);
            unfilled.removeWhere((u) => u.id == r.id);
          } else {
            next = r;
            break;
          }
        }
        return BoardFill(
          filled: filled,
          unfilled: unfilled,
          credit: Money(credit < 0 ? 0 : credit, cur),
          next: next == null ? null : toItem(next),
        );
      });

  @override
  Future<LedgerEntry> reverse(String entryId, {String note = ''}) =>
      _db.transaction(() => _reverse(entryId, note));

  Future<LedgerEntry> _reverse(String entryId, String note) async {
    final orig = await (_db.select(
      _db.ledgerEntries,
    )..where((t) => t.id.equals(entryId))).getSingleOrNull();
    if (orig == null) throw NotFoundFailure('Entry $entryId not found.');
    if (orig.entryType == EntryType.reversal.name) {
      throw const InvalidEntryFailure('A reversal cannot be reversed.');
    }
    final already = await (_db.select(
      _db.ledgerEntries,
    )..where((t) => t.reversesId.equals(entryId))).getSingleOrNull();
    if (already != null) throw const AlreadyReversedFailure();

    final id = _newId();
    await _db
        .into(_db.ledgerEntries)
        .insert(
          LedgerEntriesCompanion.insert(
            id: id,
            challengeId: orig.challengeId,
            amountMinor: -orig.amountMinor,
            currency: orig.currency,
            occurredOn: orig.occurredOn,
            kind: orig.kind,
            entryType: EntryType.reversal.name,
            strategyType: Value(orig.strategyType),
            reversesId: Value(entryId),
            note: Value(note),
            createdAt: _now(),
          ),
        );
    // Reopen any board boxes this entry had completed.
    await (_db.update(
      _db.boardItems,
    )..where((t) => t.completedEntryId.equals(entryId))).write(
      const BoardItemsCompanion(
        status: Value('pending'),
        completedEntryId: Value(null),
        completedAt: Value(null),
      ),
    );
    final row = await (_db.select(
      _db.ledgerEntries,
    )..where((t) => t.id.equals(id))).getSingle();
    return toEntity(row);
  }

  @override
  Future<LedgerEntry> correct(
    String entryId, {
    required Money newAmount,
    String note = '',
  }) {
    if (newAmount.minor <= 0) {
      throw const InvalidEntryFailure('Amount must be greater than zero.');
    }
    return _db.transaction(() async {
      final orig = await (_db.select(
        _db.ledgerEntries,
      )..where((t) => t.id.equals(entryId))).getSingleOrNull();
      if (orig == null) throw NotFoundFailure('Entry $entryId not found.');
      await _reverse(entryId, 'Corrected');
      final entry = await _insert(
        challengeId: orig.challengeId,
        amount: Money(newAmount.minor, Currency.fromCode(orig.currency)),
        occurredOn: fromDateKey(orig.occurredOn),
        kind: enumByName(EntryKind.values, orig.kind, EntryKind.savings),
        strategy: orig.strategyType.isEmpty
            ? null
            : enumByName(
                StrategyType.values,
                orig.strategyType,
                StrategyType.custom,
              ),
        note: note,
        entryType: EntryType.correction,
        extra: {'corrects': entryId},
      );
      await _touch(orig.challengeId);
      return entry;
    });
  }

  @override
  Stream<List<LedgerEntry>> watchForChallenge(String challengeId) {
    final q = _db.select(_db.ledgerEntries)
      ..where((t) => t.challengeId.equals(challengeId))
      ..orderBy([
        (t) => OrderingTerm.desc(t.occurredOn),
        (t) => OrderingTerm.desc(t.createdAt),
      ]);
    return q.watch().map((r) => r.map(toEntity).toList());
  }

  @override
  Future<List<LedgerEntry>> forChallenge(String challengeId) =>
      watchForChallenge(challengeId).first;

  @override
  Future<List<LedgerEntry>> recent({int limit = 20}) =>
      watchRecent(limit: limit).first;

  @override
  Stream<List<LedgerEntry>> watchRecent({int limit = 20}) {
    final q = _db.select(_db.ledgerEntries)
      ..where((t) => t.entryType.equals(EntryType.reversal.name).not())
      ..orderBy([
        (t) => OrderingTerm.desc(t.occurredOn),
        (t) => OrderingTerm.desc(t.createdAt),
      ])
      ..limit(limit);
    return q.watch().map((r) => r.map(toEntity).toList());
  }

  @override
  Future<List<LedgerEntry>> between(
    DateTime from,
    DateTime to, {
    String? challengeId,
  }) async {
    final q = _db.select(_db.ledgerEntries)
      ..where(
        (t) =>
            t.occurredOn.isBiggerOrEqualValue(toDateKey(from)) &
            t.occurredOn.isSmallerOrEqualValue(toDateKey(to)),
      )
      ..orderBy([
        (t) => OrderingTerm.asc(t.occurredOn),
        (t) => OrderingTerm.asc(t.createdAt),
      ]);
    if (challengeId != null) q.where((t) => t.challengeId.equals(challengeId));
    return (await q.get()).map(toEntity).toList();
  }

  @override
  Future<Set<String>> reversedIds(String challengeId) async {
    final rows =
        await (_db.select(_db.ledgerEntries)..where(
              (t) =>
                  t.challengeId.equals(challengeId) & t.reversesId.isNotNull(),
            ))
            .get();
    return rows.map((r) => r.reversesId!).toSet();
  }
}
