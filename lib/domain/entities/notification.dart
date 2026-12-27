import 'package:equatable/equatable.dart';

enum NotificationKind { reminder, missed, milestone, completed }

NotificationKind notificationKindFrom(String s) => NotificationKind.values
    .firstWhere((k) => k.name == s, orElse: () => NotificationKind.reminder);

/// User-controlled notification settings, stored as one JSON value in the
/// key-value settings table (new options never need a migration).
class NotificationPrefs extends Equatable {
  const NotificationPrefs({
    this.enabled = true,
    this.reminderMinutes = 20 * 60,
    this.weekdays = const {1, 2, 3, 4, 5, 6, 7},
    this.missedEnabled = true,
    this.missedMinutes = 9 * 60,
    this.milestoneEnabled = true,
    this.completionEnabled = true,
  });

  final bool enabled;

  /// Minutes after local midnight for the reminder (default 20:00).
  final int reminderMinutes;

  /// ISO weekdays (1 = Monday ... 7 = Sunday) on which reminders may fire.
  final Set<int> weekdays;
  final bool missedEnabled;

  /// Minutes after midnight on the day *after* a missed slot (default 09:00).
  final int missedMinutes;
  final bool milestoneEnabled;
  final bool completionEnabled;

  NotificationPrefs copyWith({
    bool? enabled,
    int? reminderMinutes,
    Set<int>? weekdays,
    bool? missedEnabled,
    int? missedMinutes,
    bool? milestoneEnabled,
    bool? completionEnabled,
  }) => NotificationPrefs(
    enabled: enabled ?? this.enabled,
    reminderMinutes: reminderMinutes ?? this.reminderMinutes,
    weekdays: weekdays ?? this.weekdays,
    missedEnabled: missedEnabled ?? this.missedEnabled,
    missedMinutes: missedMinutes ?? this.missedMinutes,
    milestoneEnabled: milestoneEnabled ?? this.milestoneEnabled,
    completionEnabled: completionEnabled ?? this.completionEnabled,
  );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'reminderMinutes': reminderMinutes,
    'weekdays': (weekdays.toList()..sort()),
    'missedEnabled': missedEnabled,
    'missedMinutes': missedMinutes,
    'milestoneEnabled': milestoneEnabled,
    'completionEnabled': completionEnabled,
  };

  factory NotificationPrefs.fromJson(Map<String, dynamic> j) {
    const d = NotificationPrefs();
    final days = <int>{
      for (final v in (j['weekdays'] as List? ?? const []))
        if (v is int && v >= 1 && v <= 7) v,
    };
    int minutes(Object? v, int fallback) =>
        v is int && v >= 0 && v < 1440 ? v : fallback;
    return NotificationPrefs(
      enabled: j['enabled'] as bool? ?? d.enabled,
      reminderMinutes: minutes(j['reminderMinutes'], d.reminderMinutes),
      weekdays: days.isEmpty ? d.weekdays : days,
      missedEnabled: j['missedEnabled'] as bool? ?? d.missedEnabled,
      missedMinutes: minutes(j['missedMinutes'], d.missedMinutes),
      milestoneEnabled: j['milestoneEnabled'] as bool? ?? d.milestoneEnabled,
      completionEnabled: j['completionEnabled'] as bool? ?? d.completionEnabled,
    );
  }

  @override
  List<Object?> get props => [
    enabled,
    reminderMinutes,
    weekdays,
    missedEnabled,
    missedMinutes,
    milestoneEnabled,
    completionEnabled,
  ];
}

/// A notification the planner wants to exist. [dedupeKey] is the identity:
/// the same key is never logged or shown twice.
class PlannedNotification extends Equatable {
  const PlannedNotification({
    required this.dedupeKey,
    required this.kind,
    required this.title,
    required this.body,
    required this.when,
    this.challengeId,
  });

  final String dedupeKey;
  final NotificationKind kind;
  final String title;
  final String body;
  final DateTime when;
  final String? challengeId;

  /// Stable positive 31-bit id derived from the key (FNV-1a), so rescheduling
  /// the same notification replaces it instead of duplicating it.
  int get platformId {
    var h = 0x811c9dc5;
    for (final u in dedupeKey.codeUnits) {
      h = ((h ^ u) * 0x01000193) & 0xffffffff;
    }
    return h & 0x7fffffff;
  }

  @override
  List<Object?> get props => [dedupeKey, kind, title, body, when, challengeId];
}

/// One row of the in-app notification history.
class NotificationLog extends Equatable {
  const NotificationLog({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.dedupeKey,
    this.challengeId,
    this.scheduledFor,
    this.deliveredAt,
    this.isRead = false,
  });

  final String id;
  final String? challengeId;
  final NotificationKind kind;
  final String title;
  final String body;
  final String dedupeKey;
  final DateTime? scheduledFor;
  final DateTime? deliveredAt;
  final bool isRead;

  DateTime? get shownAt => deliveredAt ?? scheduledFor;

  @override
  List<Object?> get props => [
    id,
    challengeId,
    kind,
    title,
    body,
    dedupeKey,
    scheduledFor,
    deliveredAt,
    isRead,
  ];
}
