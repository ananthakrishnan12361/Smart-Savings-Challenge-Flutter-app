import 'package:uuid/uuid.dart';

import '../../core/money/currency.dart';
import '../../core/money/money.dart';
import '../../core/utils/calendar.dart';
import '../entities/challenge.dart';
import '../entities/enums.dart';
import '../entities/failures.dart';
import '../entities/savings_board.dart';
import '../repositories/board_repository.dart';
import '../repositories/challenge_repository.dart';
import '../services/pause_history.dart';
import '../strategies/strategy.dart';
import '../strategies/strategy_registry.dart';

typedef TransactionRunner = Future<T> Function<T>(Future<T> Function() action);

class NewChallengeInput {
  const NewChallengeInput({
    required this.title,
    required this.currency,
    required this.strategyType,
    required this.params,
    required this.startDate,
    this.endDate,
    this.target,
    this.frequency,
    this.description = '',
    this.notes = '',
    this.category = EntryKind.savings,
    this.reminderTime,
  });

  final String title;
  final String description;
  final String notes;
  final Currency currency;
  final EntryKind category;
  final StrategyType strategyType;
  final Map<String, dynamic> params;
  final DateTime startDate;
  final DateTime? endDate;

  /// Required for number boards; scheduled strategies derive it from the plan.
  final Money? target;

  /// Board streak period (daily/weekly/monthly). Ignored for scheduled strategies.
  final Frequency? frequency;

  /// "HH:mm" local reminder time, or null for no reminders.
  final String? reminderTime;
}

/// Creates and manages challenges. Pure orchestration over repositories.
class ChallengeService {
  ChallengeService({
    required this.challenges,
    required this.boards,
    required this.registry,
    required this.runInTransaction,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final ChallengeRepository challenges;
  final BoardRepository boards;
  final StrategyRegistry registry;
  final TransactionRunner runInTransaction;
  final DateTime Function() _now;

  static Frequency frequencyFor(StrategyType t, Frequency? boardFrequency) =>
      switch (t) {
        StrategyType.fixedDaily ||
        StrategyType.progressiveDaily => Frequency.daily,
        StrategyType.weekly || StrategyType.fiftyTwoWeek => Frequency.weekly,
        StrategyType.monthly => Frequency.monthly,
        StrategyType.custom => Frequency.custom,
        StrategyType.numberBoard => boardFrequency ?? Frequency.weekly,
      };

  /// Generates the plan (throws [StrategyConfigException] with a user-friendly
  /// message if invalid) without saving anything. Used for the live preview.
  StrategyPlan preview(NewChallengeInput i) => registry
      .forType(i.strategyType)
      .generate(
        StrategyRequest(
          currency: i.currency,
          params: i.params,
          startDate: i.startDate,
          endDate: i.endDate,
          target: i.target,
        ),
      );

  Future<Challenge> create(NewChallengeInput i) async {
    if (i.title.trim().isEmpty) {
      throw const InvalidEntryFailure('Give your challenge a name.');
    }
    final plan = preview(i);
    final isBoard = i.strategyType == StrategyType.numberBoard;
    final target = isBoard ? i.target! : plan.total;
    final lastDue = isBoard ? i.endDate : plan.items.last.dueDate;
    final now = _now();
    final config = <String, dynamic>{
      'params': i.params,
      if (i.reminderTime != null) 'reminderTime': i.reminderTime,
      'remindersEnabled': i.reminderTime != null,
    };

    return runInTransaction(() async {
      final c = await challenges.create(
        Challenge(
          id: '',
          title: i.title,
          description: i.description,
          notes: i.notes,
          target: target,
          startDate: dateOnly(i.startDate),
          endDate: lastDue == null ? null : dateOnly(lastDue),
          strategyType: i.strategyType,
          frequency: frequencyFor(i.strategyType, i.frequency),
          category: i.category,
          config: config,
          createdAt: now,
          updatedAt: now,
        ),
      );
      if (isBoard) {
        const uuid = Uuid();
        final boardId = uuid.v4();
        await boards.createBoard(
          SavingsBoard(
            id: boardId,
            challengeId: c.id,
            title: c.title,
            target: target,
            algorithm: (i.params['algorithm'] as String?) ?? 'linear',
            config: i.params,
            createdAt: now,
          ),
          [
            for (final it in plan.items)
              BoardItem(
                id: uuid.v4(),
                boardId: boardId,
                amount: it.amount,
                sequence: it.sequence,
              ),
          ],
        );
      }
      return c;
    });
  }

  Future<void> pause(String id) async {
    final c = await _require(id);
    if (c.status != ChallengeStatus.active) return;
    await challenges.update(
      c.copyWith(
        status: ChallengeStatus.paused,
        config: PauseHistory.pause(c.config, dateOnly(_now())),
      ),
    );
  }

  Future<void> resume(String id) async {
    final c = await _require(id);
    if (c.status != ChallengeStatus.paused) return;
    await challenges.update(
      c.copyWith(
        status: ChallengeStatus.active,
        config: PauseHistory.resume(c.config, dateOnly(_now())),
      ),
    );
  }

  Future<void> cancel(String id) =>
      challenges.setStatus(id, ChallengeStatus.cancelled);

  Future<void> updateDetails(
    String id, {
    String? title,
    String? description,
    String? notes,
  }) async {
    final c = await _require(id);
    if (title != null && title.trim().isEmpty) {
      throw const InvalidEntryFailure('Name cannot be empty.');
    }
    await challenges.update(
      c.copyWith(title: title?.trim(), description: description, notes: notes),
    );
  }

  Future<void> delete(String id, {required bool keepHistory}) =>
      challenges.delete(id, keepHistory: keepHistory);

  Future<Challenge> _require(String id) async {
    final c = await challenges.getById(id);
    if (c == null || c.isDeleted) {
      throw NotFoundFailure('Challenge $id not found.');
    }
    return c;
  }
}
