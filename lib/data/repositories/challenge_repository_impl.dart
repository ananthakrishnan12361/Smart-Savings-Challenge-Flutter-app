import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';
import '../../core/database/json_codec.dart';
import '../../core/money/currency.dart';
import '../../core/money/money.dart';
import '../../core/utils/date_key.dart';
import '../../domain/entities/challenge.dart';
import '../../domain/entities/enums.dart';
import '../../domain/entities/failures.dart';
import '../../domain/repositories/challenge_repository.dart';

class DriftChallengeRepository implements ChallengeRepository {
  DriftChallengeRepository(
    this._db, {
    DateTime Function()? clock,
    String Function()? newId,
  }) : _now = clock ?? DateTime.now,
       _newId = newId ?? (() => const Uuid().v4());

  final AppDatabase _db;
  final DateTime Function() _now;
  final String Function() _newId;

  static Challenge toEntity(ChallengeRow r) => Challenge(
    id: r.id,
    title: r.title,
    description: r.description,
    target: Money(r.targetMinor, Currency.fromCode(r.currency)),
    startDate: fromDateKey(r.startDate),
    endDate: r.endDate == null ? null : fromDateKey(r.endDate!),
    strategyType: enumByName(
      StrategyType.values,
      r.strategyType,
      StrategyType.custom,
    ),
    frequency: enumByName(Frequency.values, r.frequency, Frequency.custom),
    category: enumByName(EntryKind.values, r.category, EntryKind.savings),
    status: enumByName(
      ChallengeStatus.values,
      r.status,
      ChallengeStatus.active,
    ),
    notes: r.notes,
    config: decodeJsonMap(r.config),
    createdAt: r.createdAt,
    updatedAt: r.updatedAt,
    deletedAt: r.deletedAt,
  );

  ChallengesCompanion _companion(Challenge c) => ChallengesCompanion(
    id: Value(c.id),
    title: Value(c.title),
    description: Value(c.description),
    currency: Value(c.target.currency.code),
    targetMinor: Value(c.target.minor),
    startDate: Value(toDateKey(c.startDate)),
    endDate: Value(c.endDate == null ? null : toDateKey(c.endDate!)),
    strategyType: Value(c.strategyType.name),
    frequency: Value(c.frequency.name),
    category: Value(c.category.name),
    status: Value(c.status.name),
    notes: Value(c.notes),
    config: Value(encodeJson(c.config)),
    createdAt: Value(c.createdAt),
    updatedAt: Value(c.updatedAt),
    deletedAt: Value(c.deletedAt),
  );

  @override
  Stream<List<Challenge>> watchAll({ChallengeStatus? status}) {
    final q = _db.select(_db.challenges)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    if (status != null) q.where((t) => t.status.equals(status.name));
    return q.watch().map((rows) => rows.map(toEntity).toList());
  }

  @override
  Future<Challenge?> getById(String id) async {
    final r = await (_db.select(
      _db.challenges,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return r == null ? null : toEntity(r);
  }

  @override
  Future<Challenge> create(Challenge draft) async {
    if (draft.title.trim().isEmpty) {
      throw const InvalidEntryFailure('Title is required.');
    }
    if (draft.target.minor < 0) {
      throw const InvalidEntryFailure('Target cannot be negative.');
    }
    final now = _now();
    final c = Challenge(
      id: draft.id.isEmpty ? _newId() : draft.id,
      title: draft.title.trim(),
      description: draft.description,
      target: draft.target,
      startDate: draft.startDate,
      endDate: draft.endDate,
      strategyType: draft.strategyType,
      frequency: draft.frequency,
      category: draft.category,
      status: draft.status,
      notes: draft.notes,
      config: draft.config,
      createdAt: now,
      updatedAt: now,
    );
    await _db.into(_db.challenges).insert(_companion(c));
    return c;
  }

  @override
  Future<void> update(Challenge challenge) async {
    final n =
        await (_db.update(_db.challenges)
              ..where((t) => t.id.equals(challenge.id)))
            .write(_companion(challenge.copyWith(updatedAt: _now())));
    if (n == 0) throw NotFoundFailure('Challenge ${challenge.id} not found.');
  }

  @override
  Future<void> setStatus(String id, ChallengeStatus status) async {
    final n = await (_db.update(_db.challenges)..where((t) => t.id.equals(id)))
        .write(
          ChallengesCompanion(
            status: Value(status.name),
            updatedAt: Value(_now()),
          ),
        );
    if (n == 0) throw NotFoundFailure('Challenge $id not found.');
  }

  @override
  Future<void> delete(String id, {required bool keepHistory}) {
    return _db.transaction(() async {
      if (keepHistory) {
        await (_db.update(_db.challenges)..where((t) => t.id.equals(id))).write(
          ChallengesCompanion(
            deletedAt: Value(_now()),
            updatedAt: Value(_now()),
          ),
        );
        await (_db.update(
          _db.contributionSchedules,
        )..where((t) => t.challengeId.equals(id))).write(
          const ContributionSchedulesCompanion(isEnabled: Value(false)),
        );
      } else {
        // Cascades to schedules, ledger, boards, items and streaks.
        await (_db.delete(_db.challenges)..where((t) => t.id.equals(id))).go();
      }
    });
  }

  @override
  Future<Money> savedAmount(String challengeId) =>
      watchSavedAmount(challengeId).first;

  @override
  Stream<Money> watchSavedAmount(String challengeId) {
    final sum = _db.ledgerEntries.amountMinor.sum();
    final q = _db.selectOnly(_db.ledgerEntries)
      ..addColumns([sum])
      ..where(_db.ledgerEntries.challengeId.equals(challengeId));
    return q.watchSingle().asyncMap((row) async {
      final cur =
          await (_db.selectOnly(_db.challenges)
                ..addColumns([_db.challenges.currency])
                ..where(_db.challenges.id.equals(challengeId)))
              .getSingleOrNull();
      final code = cur?.read(_db.challenges.currency) ?? Currency.inr.code;
      return Money(row.read(sum) ?? 0, Currency.fromCode(code));
    });
  }
}
