import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';

class BackupFormatException implements Exception {
  const BackupFormatException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Plain (unencrypted) snapshot of the user's data as JSON, and the reverse.
///
/// Deliberately excluded: `entitlements`. Premium status comes from the store,
/// never from a file, so a backup can neither grant nor remove it.
class BackupRepository {
  BackupRepository(this._db);
  final AppDatabase _db;

  static const format = 'smart-savings-backup';
  static const version = 1;

  late final List<_AnySpec> _specs = [
    _Spec<$ChallengesTable, ChallengeRow>(
      'challenges',
      _db.challenges,
      ChallengeRow.fromJson,
    ),
    _Spec<$ContributionSchedulesTable, ScheduleRow>(
      'contribution_schedules',
      _db.contributionSchedules,
      ScheduleRow.fromJson,
    ),
    _Spec<$LedgerEntriesTable, LedgerRow>(
      'ledger_entries',
      _db.ledgerEntries,
      LedgerRow.fromJson,
    ),
    _Spec<$BoardsTable, BoardRow>('boards', _db.boards, BoardRow.fromJson),
    _Spec<$BoardItemsTable, BoardItemRow>(
      'board_items',
      _db.boardItems,
      BoardItemRow.fromJson,
    ),
    _Spec<$StreaksTable, StreakRow>('streaks', _db.streaks, StreakRow.fromJson),
    _Spec<$AchievementsTable, AchievementRow>(
      'achievements',
      _db.achievements,
      AchievementRow.fromJson,
    ),
    _Spec<$NotificationLogsTable, NotificationLogRow>(
      'notification_logs',
      _db.notificationLogs,
      NotificationLogRow.fromJson,
    ),
    _Spec<$AppSettingsTable, AppSettingRow>(
      'app_settings',
      _db.appSettings,
      AppSettingRow.fromJson,
    ),
  ];

  Future<Uint8List> export({DateTime? now}) async {
    final tables = <String, Object?>{};
    for (final s in _specs) {
      tables[s.name] = await s.dump(_db);
    }
    return Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'format': format,
          'version': version,
          'schemaVersion': _db.schemaVersion,
          'createdAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
          'tables': tables,
        }),
      ),
    );
  }

  /// Quick look without changing anything: counts per table.
  Map<String, int> inspect(Uint8List bytes) {
    final tables = _parse(bytes);
    return {for (final e in tables.entries) e.key: (e.value as List).length};
  }

  Map<String, dynamic> _parse(Uint8List bytes) {
    final Map<String, dynamic> j;
    try {
      j = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    } catch (_) {
      throw const BackupFormatException('This is not a valid backup file.');
    }
    if (j['format'] != format) {
      throw const BackupFormatException('This is not a Smart Savings backup.');
    }
    if (j['version'] != version) {
      throw const BackupFormatException(
        'This backup was made by a newer version of the app. Update the app and try again.',
      );
    }
    final schema = j['schemaVersion'];
    if (schema is! int || schema > _db.schemaVersion) {
      throw const BackupFormatException(
        'This backup uses a newer data format. Update the app and try again.',
      );
    }
    final tables = j['tables'];
    if (tables is! Map<String, dynamic>) {
      throw const BackupFormatException('This backup file is damaged.');
    }
    return tables;
  }

  /// Replaces ALL current data with the backup, atomically: if anything is
  /// wrong, the existing data is left exactly as it was.
  Future<void> restore(Uint8List bytes) async {
    final tables = _parse(bytes);
    try {
      await _db.transaction(() async {
        await _db.customStatement('PRAGMA defer_foreign_keys = ON');
        for (final s in _specs.reversed) {
          await s.clear(_db);
        }
        for (final s in _specs) {
          final rows = tables[s.name];
          if (rows == null) continue;
          await s.load(_db, (rows as List).cast<Map<String, dynamic>>());
        }
      });
    } on BackupFormatException {
      rethrow;
    } catch (e) {
      throw BackupFormatException(
        'The backup could not be restored; your current data was not changed. ($e)',
      );
    }
  }
}

class _Spec<T extends Table, R extends DataClass> implements _AnySpec {
  _Spec(this.name, this.table, this.fromJson);
  @override
  final String name;
  final TableInfo<T, R> table;
  final R Function(Map<String, dynamic>) fromJson;

  @override
  Future<List<Map<String, dynamic>>> dump(AppDatabase db) async => [
    for (final r in await db.select(table).get()) r.toJson(),
  ];

  @override
  Future<void> clear(AppDatabase db) => db.delete(table).go();

  @override
  Future<void> load(AppDatabase db, List<Map<String, dynamic>> rows) async {
    for (final r in rows) {
      await db
          .into(table)
          .insert(
            fromJson(r) as Insertable<R>,
            mode: InsertMode.insertOrReplace,
          );
    }
  }
}

abstract interface class _AnySpec {
  String get name;
  Future<List<Map<String, dynamic>>> dump(AppDatabase db);
  Future<void> clear(AppDatabase db);
  Future<void> load(AppDatabase db, List<Map<String, dynamic>> rows);
}
