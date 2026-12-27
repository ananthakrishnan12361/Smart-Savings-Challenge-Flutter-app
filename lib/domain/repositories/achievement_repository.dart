abstract interface class AchievementRepository {
  /// key -> unlock time, for badges unlocked so far.
  Future<Map<String, DateTime>> unlocked();
  Stream<Map<String, DateTime>> watchUnlocked();

  /// Stores an unlock once; later calls for the same key change nothing.
  Future<void> unlock(String key, DateTime at);
}
