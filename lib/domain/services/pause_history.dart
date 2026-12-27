import '../../core/utils/calendar.dart';
import '../../core/utils/date_key.dart';
import '../engines/slot.dart';

/// Pause periods are kept in `Challenge.config['pauses']` as
/// `[{"from": "yyyy-MM-dd", "to": "yyyy-MM-dd" | null}]` (null = still paused),
/// so no schema change is needed. Slots inside a pause never count as missed.
abstract final class PauseHistory {
  static List<Map<String, dynamic>> _list(Map<String, dynamic> config) => [
    for (final e in (config['pauses'] as List? ?? const []))
      Map<String, dynamic>.from(e as Map),
  ];

  static List<DateRange> ranges(Map<String, dynamic> config, DateTime today) =>
      [
        for (final p in _list(config))
          DateRange(
            fromDateKey(p['from'] as String),
            p['to'] == null ? dateOnly(today) : fromDateKey(p['to'] as String),
          ),
      ];

  static Map<String, dynamic> pause(
    Map<String, dynamic> config,
    DateTime today,
  ) {
    final l = _list(config);
    if (l.isNotEmpty && l.last['to'] == null) return config; // already paused
    return {
      ...config,
      'pauses': [
        ...l,
        {'from': toDateKey(today), 'to': null},
      ],
    };
  }

  static Map<String, dynamic> resume(
    Map<String, dynamic> config,
    DateTime today,
  ) {
    final l = _list(config);
    if (l.isEmpty || l.last['to'] != null) return config;
    final from = fromDateKey(l.last['from'] as String);
    final to = addDays(dateOnly(today), -1);
    if (to.isBefore(from)) {
      l.removeLast(); // paused and resumed on the same day: nothing was skipped
    } else {
      l.last['to'] = toDateKey(to);
    }
    return {...config, 'pauses': l};
  }
}
