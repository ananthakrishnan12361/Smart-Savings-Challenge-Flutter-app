import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/entities/notification.dart';
import '../../domain/repositories/notification_log_repository.dart';

class DriftNotificationLogRepository implements NotificationLogRepository {
  DriftNotificationLogRepository(this._db);
  final AppDatabase _db;

  NotificationLog _map(NotificationLogRow r) => NotificationLog(
    id: r.id,
    challengeId: r.challengeId,
    kind: notificationKindFrom(r.kind),
    title: r.title,
    body: r.body,
    dedupeKey: r.dedupeKey,
    scheduledFor: r.scheduledFor,
    deliveredAt: r.deliveredAt,
    isRead: r.isRead,
  );

  @override
  Future<bool> insertIfAbsent(NotificationLog log) => _db.transaction(() async {
    final exists = await (_db.select(
      _db.notificationLogs,
    )..where((t) => t.dedupeKey.equals(log.dedupeKey))).getSingleOrNull();
    if (exists != null) return false;
    await _db
        .into(_db.notificationLogs)
        .insert(
          NotificationLogsCompanion.insert(
            id: log.id,
            challengeId: Value(log.challengeId),
            kind: log.kind.name,
            title: log.title,
            body: log.body,
            dedupeKey: log.dedupeKey,
            scheduledFor: Value(log.scheduledFor),
            deliveredAt: Value(log.deliveredAt),
            isRead: Value(log.isRead),
          ),
        );
    return true;
  });

  @override
  Stream<List<NotificationLog>> watchAll({int limit = 200}) =>
      (_db.select(_db.notificationLogs)
            ..orderBy([
              (t) => OrderingTerm.desc(t.deliveredAt),
              (t) => OrderingTerm.desc(t.scheduledFor),
            ])
            ..limit(limit))
          .watch()
          .map((rows) => rows.map(_map).toList());

  @override
  Stream<int> watchUnreadCount() {
    final count = _db.notificationLogs.id.count();
    final q = _db.selectOnly(_db.notificationLogs)
      ..addColumns([count])
      ..where(_db.notificationLogs.isRead.equals(false));
    return q.watchSingle().map((r) => r.read(count) ?? 0);
  }

  @override
  Future<void> markRead(String id) =>
      (_db.update(_db.notificationLogs)..where((t) => t.id.equals(id))).write(
        const NotificationLogsCompanion(isRead: Value(true)),
      );

  @override
  Future<void> markAllRead() =>
      (_db.update(_db.notificationLogs)..where((t) => t.isRead.equals(false)))
          .write(const NotificationLogsCompanion(isRead: Value(true)));

  @override
  Future<void> clear() => _db.delete(_db.notificationLogs).go();
}
