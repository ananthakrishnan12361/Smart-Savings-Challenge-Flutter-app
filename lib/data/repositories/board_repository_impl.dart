import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../core/database/json_codec.dart';
import '../../core/money/currency.dart';
import '../../core/money/money.dart';
import '../../core/utils/date_key.dart';
import '../../domain/entities/enums.dart';
import '../../domain/entities/failures.dart';
import '../../domain/entities/savings_board.dart';
import '../../domain/repositories/board_repository.dart';

class DriftBoardRepository implements BoardRepository {
  DriftBoardRepository(this._db);
  final AppDatabase _db;

  Future<Currency> _currencyOf(String challengeId) async {
    final c = await (_db.select(
      _db.challenges,
    )..where((t) => t.id.equals(challengeId))).getSingleOrNull();
    return Currency.fromCode(c?.currency ?? Currency.inr.code);
  }

  @override
  Future<SavingsBoard> createBoard(SavingsBoard board, List<BoardItem> items) {
    if (items.isEmpty) {
      throw const InvalidEntryFailure('A board needs at least one box.');
    }
    // Integrity guard: boxes must add up to the board target exactly.
    final sum = items.fold<int>(0, (s, i) => s + i.amount.minor);
    if (sum != board.target.minor) {
      throw InvalidEntryFailure(
        'Boxes total $sum but the board target is ${board.target.minor}.',
      );
    }
    return _db.transaction(() async {
      await _db
          .into(_db.boards)
          .insert(
            BoardsCompanion.insert(
              id: board.id,
              challengeId: board.challengeId,
              title: board.title,
              targetMinor: board.target.minor,
              algorithm: board.algorithm,
              config: Value(encodeJson(board.config)),
              createdAt: board.createdAt,
            ),
          );
      await _db.batch(
        (b) => b.insertAll(_db.boardItems, [
          for (final i in items)
            BoardItemsCompanion.insert(
              id: i.id,
              boardId: board.id,
              amountMinor: i.amount.minor,
              sequence: i.sequence,
              dueDate: Value(i.dueDate == null ? null : toDateKey(i.dueDate!)),
            ),
        ]),
      );
      return board;
    });
  }

  @override
  Future<SavingsBoard?> boardForChallenge(String challengeId) async {
    final r =
        await (_db.select(_db.boards)
              ..where((t) => t.challengeId.equals(challengeId))
              ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
              ..limit(1))
            .getSingleOrNull();
    if (r == null) return null;
    final cur = await _currencyOf(challengeId);
    return SavingsBoard(
      id: r.id,
      challengeId: r.challengeId,
      title: r.title,
      target: Money(r.targetMinor, cur),
      algorithm: r.algorithm,
      config: decodeJsonMap(r.config),
      createdAt: r.createdAt,
    );
  }

  Future<Currency> _boardCurrency(String boardId) async {
    final b = await (_db.select(
      _db.boards,
    )..where((t) => t.id.equals(boardId))).getSingleOrNull();
    return b == null ? Currency.inr : _currencyOf(b.challengeId);
  }

  @override
  Stream<List<BoardItem>> watchItems(String boardId) {
    final q = _db.select(_db.boardItems)
      ..where((t) => t.boardId.equals(boardId))
      ..orderBy([(t) => OrderingTerm.asc(t.sequence)]);
    return q.watch().asyncMap((rows) async {
      final cur = await _boardCurrency(boardId);
      return [
        for (final r in rows)
          BoardItem(
            id: r.id,
            boardId: r.boardId,
            amount: Money(r.amountMinor, cur),
            sequence: r.sequence,
            status: enumByName(
              BoardItemStatus.values,
              r.status,
              BoardItemStatus.pending,
            ),
            completedEntryId: r.completedEntryId,
            completedAt: r.completedAt,
            dueDate: r.dueDate == null ? null : fromDateKey(r.dueDate!),
          ),
      ];
    });
  }

  @override
  Stream<BoardProgress> watchProgress(String boardId) =>
      watchItems(boardId).map((items) {
        final cur = items.isEmpty ? Currency.inr : items.first.amount.currency;
        var total = Money.zero(cur);
        var done = Money.zero(cur);
        var doneCount = 0;
        for (final i in items) {
          total += i.amount;
          if (i.isCompleted) {
            done += i.amount;
            doneCount++;
          }
        }
        return BoardProgress(
          total: total,
          completed: done,
          totalBoxes: items.length,
          completedBoxes: doneCount,
        );
      });
}
