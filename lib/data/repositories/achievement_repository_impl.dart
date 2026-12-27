import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/repositories/achievement_repository.dart';

class DriftAchievementRepository implements AchievementRepository {
  DriftAchievementRepository(this._db);
  final AppDatabase _db;

  Map<String, DateTime> _map(List<AchievementRow> rows) => {
    for (final r in rows)
      if (r.unlockedAt != null) r.key: r.unlockedAt!,
  };

  @override
  Future<Map<String, DateTime>> unlocked() async =>
      _map(await _db.select(_db.achievements).get());

  @override
  Stream<Map<String, DateTime>> watchUnlocked() =>
      _db.select(_db.achievements).watch().map(_map);

  @override
  Future<void> unlock(String key, DateTime at) => _db
      .into(_db.achievements)
      .insert(
        AchievementsCompanion.insert(key: key, unlockedAt: Value(at)),
        mode: InsertMode.insertOrIgnore,
      );
}
