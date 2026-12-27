// ignore_for_file: recursive_getters
import 'package:drift/drift.dart';

/// Schema design rules (so the schema rarely needs to change):
///  * Enum-like values are stored as TEXT, so new values need no migration.
///  * Strategy / feature specific settings live in JSON `config` / `extra`.
///  * Calendar dates are `yyyy-MM-dd` text; instants are DateTime columns.
///  * Money is integer minor units (paise/cents).
///  * The ledger is append-only: corrections add rows, never edit them.
///  * Totals are derived (SUM over the ledger), never stored twice.

@DataClassName('ChallengeRow')
class Challenges extends Table {
  TextColumn get id => text()();
  TextColumn get title => text().withLength(min: 1, max: 120)();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get currency => text().withLength(min: 3, max: 3)();
  IntColumn get targetMinor =>
      integer().check(targetMinor.isBiggerOrEqualValue(0))();
  TextColumn get startDate => text()();
  TextColumn get endDate => text().nullable()();
  TextColumn get strategyType => text()();
  TextColumn get frequency => text()();
  TextColumn get category => text().withDefault(const Constant('savings'))();
  TextColumn get status => text().withDefault(const Constant('active'))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  TextColumn get config => text().withDefault(const Constant('{}'))();
  TextColumn get extra => text().withDefault(const Constant('{}'))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  /// Set when the challenge is deleted but its history is kept.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_schedules_challenge', columns: {#challengeId})
@DataClassName('ScheduleRow')
class ContributionSchedules extends Table {
  TextColumn get id => text()();
  TextColumn get challengeId =>
      text().references(Challenges, #id, onDelete: KeyAction.cascade)();
  TextColumn get frequency => text()();

  /// JSON, e.g. {"weekdays":[1,4],"dayOfMonth":5,"times":["20:00"]}
  TextColumn get rule => text().withDefault(const Constant('{}'))();
  IntColumn get amountMinor => integer().nullable()();
  TextColumn get reminderTime => text().nullable()(); // HH:mm
  BoolColumn get isEnabled => boolean().withDefault(const Constant(true))();
  TextColumn get extra => text().withDefault(const Constant('{}'))();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(
  name: 'idx_ledger_challenge_date',
  columns: {#challengeId, #occurredOn},
)
@TableIndex(name: 'idx_ledger_date', columns: {#occurredOn})
@TableIndex(name: 'uq_ledger_reverses', columns: {#reversesId}, unique: true)
@DataClassName('LedgerRow')
class LedgerEntries extends Table {
  TextColumn get id => text()();
  TextColumn get challengeId =>
      text().references(Challenges, #id, onDelete: KeyAction.cascade)();

  /// Positive for contributions, negative for reversals.
  IntColumn get amountMinor => integer()();
  TextColumn get currency => text().withLength(min: 3, max: 3)();
  TextColumn get occurredOn => text()(); // yyyy-MM-dd
  TextColumn get kind => text()(); // savings | investment
  TextColumn get entryType => text()(); // contribution | reversal | correction
  TextColumn get strategyType => text().withDefault(const Constant(''))();

  /// For a reversal: the entry being reversed. UNIQUE => cannot reverse twice.
  TextColumn get reversesId =>
      text().nullable().references(LedgerEntries, #id)();
  TextColumn get note => text().withDefault(const Constant(''))();
  TextColumn get extra => text().withDefault(const Constant('{}'))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_boards_challenge', columns: {#challengeId})
@DataClassName('BoardRow')
class Boards extends Table {
  TextColumn get id => text()();
  TextColumn get challengeId =>
      text().references(Challenges, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  IntColumn get targetMinor => integer()();
  TextColumn get algorithm => text()();
  TextColumn get config => text().withDefault(const Constant('{}'))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(
  name: 'uq_board_item_seq',
  columns: {#boardId, #sequence},
  unique: true,
)
@TableIndex(
  name: 'uq_board_item_entry',
  columns: {#completedEntryId},
  unique: true,
)
@DataClassName('BoardItemRow')
class BoardItems extends Table {
  TextColumn get id => text()();
  TextColumn get boardId =>
      text().references(Boards, #id, onDelete: KeyAction.cascade)();
  IntColumn get amountMinor =>
      integer().check(amountMinor.isBiggerThanValue(0))();
  IntColumn get sequence => integer()();
  TextColumn get status => text().withDefault(const Constant('pending'))();

  /// UNIQUE => one ledger entry can complete at most one box.
  TextColumn get completedEntryId => text().nullable().references(
    LedgerEntries,
    #id,
    onDelete: KeyAction.setNull,
  )();
  DateTimeColumn get completedAt => dateTime().nullable()();
  TextColumn get dueDate => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('StreakRow')
class Streaks extends Table {
  TextColumn get challengeId =>
      text().references(Challenges, #id, onDelete: KeyAction.cascade)();
  IntColumn get currentStreak => integer().withDefault(const Constant(0))();
  IntColumn get longestStreak => integer().withDefault(const Constant(0))();
  TextColumn get lastContributionDate => text().nullable()();
  TextColumn get extra => text().withDefault(const Constant('{}'))();

  @override
  Set<Column> get primaryKey => {challengeId};
}

@DataClassName('AchievementRow')
class Achievements extends Table {
  /// Stable key such as "streak_7"; definitions live in code, not in the DB.
  TextColumn get key => text()();
  IntColumn get progress => integer().withDefault(const Constant(0))();
  DateTimeColumn get unlockedAt => dateTime().nullable()();
  TextColumn get extra => text().withDefault(const Constant('{}'))();

  @override
  Set<Column> get primaryKey => {key};
}

@TableIndex(name: 'uq_notification_dedupe', columns: {#dedupeKey}, unique: true)
@DataClassName('NotificationLogRow')
class NotificationLogs extends Table {
  TextColumn get id => text()();
  TextColumn get challengeId => text().nullable().references(
    Challenges,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get kind => text()(); // reminder | missed | milestone | completed
  TextColumn get title => text()();
  TextColumn get body => text()();

  /// UNIQUE => the same notification (e.g. same missed date) is never sent twice.
  TextColumn get dedupeKey => text()();
  DateTimeColumn get scheduledFor => dateTime().nullable()();
  DateTimeColumn get deliveredAt => dateTime().nullable()();
  BoolColumn get isRead => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Generic key-value store (preferences, notification settings, flags).
/// New settings never need a migration.
@DataClassName('AppSettingRow')
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()(); // JSON
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Premium/ads entitlements cache (source of truth is the store).
@DataClassName('EntitlementRow')
class Entitlements extends Table {
  TextColumn get key => text()(); // e.g. lifetime_premium
  TextColumn get state => text()(); // active | inactive | unknown
  TextColumn get source =>
      text().withDefault(const Constant(''))(); // play | apple | restore
  DateTimeColumn get lastVerifiedAt => dateTime().nullable()();
  TextColumn get extra => text().withDefault(const Constant('{}'))();

  @override
  Set<Column> get primaryKey => {key};
}
