import '../entities/notification.dart';

abstract interface class NotificationLogRepository {
  /// Stores [log] unless one with the same dedupe key exists. Returns true
  /// only when a new row was written, so callers can show it exactly once.
  Future<bool> insertIfAbsent(NotificationLog log);
  Stream<List<NotificationLog>> watchAll({int limit = 200});
  Stream<int> watchUnreadCount();
  Future<void> markRead(String id);
  Future<void> markAllRead();
  Future<void> clear();
}
