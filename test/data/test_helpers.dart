import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:smart_savings_challenge/core/database/app_database.dart';
import 'package:smart_savings_challenge/core/money/money.dart';
import 'package:smart_savings_challenge/data/repositories/board_repository_impl.dart';
import 'package:smart_savings_challenge/data/repositories/challenge_repository_impl.dart';
import 'package:smart_savings_challenge/data/repositories/ledger_repository_impl.dart';
import 'package:smart_savings_challenge/domain/entities/challenge.dart';
import 'package:smart_savings_challenge/domain/entities/enums.dart';
import 'package:smart_savings_challenge/domain/entities/savings_board.dart';

AppDatabase memoryDb() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return AppDatabase(NativeDatabase.memory());
}

class Fixture {
  Fixture() : db = memoryDb() {
    challenges = DriftChallengeRepository(db, clock: () => now, newId: _id);
    ledger = DriftLedgerRepository(db, clock: () => now, newId: _id);
    boards = DriftBoardRepository(db);
  }

  final AppDatabase db;
  late final DriftChallengeRepository challenges;
  late final DriftLedgerRepository ledger;
  late final DriftBoardRepository boards;
  DateTime now = DateTime(2026, 1, 10, 9);
  int _n = 0;
  String _id() => 'id${_n++}';

  Future<Challenge> newChallenge({
    int target = 100000,
    String title = 'Annual',
  }) => challenges.create(
    Challenge(
      id: '',
      title: title,
      target: Money.major(target),
      startDate: DateTime(2026, 1, 1),
      strategyType: StrategyType.numberBoard,
      frequency: Frequency.custom,
      createdAt: now,
      updatedAt: now,
    ),
  );

  /// Board of boxes with the given major amounts; returns item ids by sequence.
  Future<List<BoardItem>> newBoard(Challenge c, List<int> amounts) async {
    final total = amounts.fold<int>(0, (a, b) => a + b);
    final board = SavingsBoard(
      id: 'board-${c.id}',
      challengeId: c.id,
      title: 'Board',
      target: Money.major(total),
      algorithm: 'test',
      createdAt: now,
    );
    final items = [
      for (var i = 0; i < amounts.length; i++)
        BoardItem(
          id: 'item-${c.id}-$i',
          boardId: board.id,
          amount: Money.major(amounts[i]),
          sequence: i + 1,
        ),
    ];
    await boards.createBoard(board, items);
    return items;
  }

  Future<void> close() => db.close();
}
