abstract interface class SettingsRepository {
  Future<T?> get<T>(String key);
  Future<void> set(String key, Object value);
  Future<void> remove(String key);
  Stream<T?> watch<T>(String key);
}
