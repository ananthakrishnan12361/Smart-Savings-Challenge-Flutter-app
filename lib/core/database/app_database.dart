import 'package:drift/drift.dart';

import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Challenges,
    ContributionSchedules,
    LedgerEntries,
    Boards,
    BoardItems,
    Streaks,
    Achievements,
    NotificationLogs,
    AppSettings,
    Entitlements,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// Bump when the schema changes and add a step in [_upgrade]. Export the new
  /// snapshot: `dart run drift_dev schema dump lib/core/database/app_database.dart drift_schemas`.
  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: _upgrade,
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<void> _upgrade(Migrator m, int from, int to) async {
    // Intentionally empty at v1. Add `if (from < 2) { ... }` steps here, one per
    // version, never edit old steps.
  }
}
