import '../core/utils/date_key.dart';
import 'ads_config.dart';

/// Persisted counters for frequency capping.
class AdState {
  const AdState({
    this.firstSeen,
    this.lastAppOpen,
    this.shownDay,
    this.shownToday = 0,
    this.failures = 0,
    this.lastFailure,
  });

  final DateTime? firstSeen;
  final DateTime? lastAppOpen;
  final String? shownDay;
  final int shownToday;
  final int failures;
  final DateTime? lastFailure;

  AdState copyWith({
    DateTime? firstSeen,
    DateTime? lastAppOpen,
    String? shownDay,
    int? shownToday,
    int? failures,
    DateTime? lastFailure,
    bool clearFailures = false,
  }) => AdState(
    firstSeen: firstSeen ?? this.firstSeen,
    lastAppOpen: lastAppOpen ?? this.lastAppOpen,
    shownDay: shownDay ?? this.shownDay,
    shownToday: shownToday ?? this.shownToday,
    failures: clearFailures ? 0 : failures ?? this.failures,
    lastFailure: clearFailures ? null : lastFailure ?? this.lastFailure,
  );

  Map<String, dynamic> toJson() => {
    'firstSeen': firstSeen?.toIso8601String(),
    'lastAppOpen': lastAppOpen?.toIso8601String(),
    'shownDay': shownDay,
    'shownToday': shownToday,
    'failures': failures,
    'lastFailure': lastFailure?.toIso8601String(),
  };

  factory AdState.fromJson(Map<String, dynamic> j) {
    DateTime? d(Object? v) => v is String ? DateTime.tryParse(v) : null;
    return AdState(
      firstSeen: d(j['firstSeen']),
      lastAppOpen: d(j['lastAppOpen']),
      shownDay: j['shownDay'] as String?,
      shownToday: j['shownToday'] as int? ?? 0,
      failures: j['failures'] as int? ?? 0,
      lastFailure: d(j['lastFailure']),
    );
  }
}

abstract interface class AdStateStore {
  Future<AdState> load();
  Future<void> save(AdState s);
}

enum FrequencyVerdict { ok, tooSoon, dailyCap, backingOff, sessionStopped }

/// Pure frequency rules for app-open ads.
class AdFrequencyController {
  const AdFrequencyController(this.config);
  final AdsConfig config;

  FrequencyVerdict check(
    AdState s,
    DateTime now, {
    required int sessionFailures,
  }) {
    if (sessionFailures >= config.maxFailuresBeforeSessionStop) {
      return FrequencyVerdict.sessionStopped;
    }
    if (s.failures > 0 && s.lastFailure != null) {
      final wait =
          config.failureBackoffBase * (1 << (s.failures - 1).clamp(0, 6));
      if (now.difference(s.lastFailure!) < wait) {
        return FrequencyVerdict.backingOff;
      }
    }
    if (s.lastAppOpen != null &&
        now.difference(s.lastAppOpen!) < config.appOpenMinInterval) {
      return FrequencyVerdict.tooSoon;
    }
    final today = toDateKey(now);
    final count = s.shownDay == today ? s.shownToday : 0;
    if (count >= config.appOpenMaxPerDay) return FrequencyVerdict.dailyCap;
    return FrequencyVerdict.ok;
  }

  AdState recordShown(AdState s, DateTime now) {
    final today = toDateKey(now);
    return s.copyWith(
      lastAppOpen: now,
      shownDay: today,
      shownToday: (s.shownDay == today ? s.shownToday : 0) + 1,
      clearFailures: true,
    );
  }

  AdState recordFailure(AdState s, DateTime now) =>
      s.copyWith(failures: s.failures + 1, lastFailure: now);
}
