import 'dart:convert';

import '../../core/database/app_database.dart';
import '../../domain/repositories/settings_repository.dart';

class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(this._db, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;
  final AppDatabase _db;
  final DateTime Function() _now;

  T? _decode<T>(AppSettingRow? r) {
    if (r == null) return null;
    final v = jsonDecode(r.value);
    return v is T ? v : null;
  }

  @override
  Future<T?> get<T>(String key) async => _decode<T>(
    await (_db.select(
      _db.appSettings,
    )..where((t) => t.key.equals(key))).getSingleOrNull(),
  );

  @override
  Future<void> set(String key, Object value) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(
          key: key,
          value: jsonEncode(value),
          updatedAt: _now(),
        ),
      );

  @override
  Future<void> remove(String key) =>
      (_db.delete(_db.appSettings)..where((t) => t.key.equals(key))).go();

  @override
  Stream<T?> watch<T>(String key) => (_db.select(
    _db.appSettings,
  )..where((t) => t.key.equals(key))).watchSingleOrNull().map(_decode<T>);
}
