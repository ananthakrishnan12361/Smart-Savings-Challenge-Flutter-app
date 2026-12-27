import 'package:equatable/equatable.dart';

import '../../core/utils/calendar.dart';
import 'slot.dart';

class StreakRun extends Equatable {
  const StreakRun(this.start, this.end, this.length);
  final DateTime start;
  final DateTime end;

  /// Number of consecutive scheduled slots that were met.
  final int length;
  @override
  List<Object?> get props => [start, end, length];
}

class StreakResult extends Equatable {
  const StreakResult({
    required this.currentStreak,
    required this.longestStreak,
    required this.lastContributionDate,
    required this.missedSlots,
    required this.metSlots,
    required this.pendingSlot,
    required this.history,
    required this.weeklyConsistencyPercent,
  });

  /// Consecutive met slots ending at the latest resolved slot. 0 after a miss.
  final int currentStreak;
  final int longestStreak;
  final DateTime? lastContributionDate;
  final List<Slot> missedSlots;
  final int metSlots;

  /// The slot that is open today and not yet satisfied (does not break the streak).
  final Slot? pendingSlot;
  final List<StreakRun> history;

  /// % of fully resolved weeks in which every scheduled slot was met.
  final double weeklyConsistencyPercent;

  int get missedCount => missedSlots.length;
  int get dueSlots => metSlots + missedSlots.length;
  double get adherencePercent => dueSlots == 0 ? 0 : metSlots * 100 / dueSlots;

  @override
  List<Object?> get props => [
    currentStreak,
    longestStreak,
    lastContributionDate,
    missedSlots,
    metSlots,
    pendingSlot,
    history,
    weeklyConsistencyPercent,
  ];
}

/// Computes streaks from the challenge schedule, never from app opens.
///
/// * Only confirmed contributions (days with a positive net amount) count.
/// * Several contributions in one slot count once.
/// * A slot that is still open today and unmet is "pending": neither met nor missed.
/// * Slots entirely inside a paused range are skipped.
/// * Future slots are ignored.
class StreakEngine {
  const StreakEngine();

  static const milestones = [3, 7, 14, 30, 50, 100, 365];

  static List<int> reachedMilestones(int streak) => [
    for (final m in milestones)
      if (streak >= m) m,
  ];

  static int? nextMilestone(int streak) {
    for (final m in milestones) {
      if (m > streak) return m;
    }
    return null;
  }

  StreakResult compute({
    required List<Slot> slots,
    required Iterable<DateTime> contributionDates,
    required DateTime today,
    List<DateRange> pausedRanges = const [],
  }) {
    final t = dateOnly(today);
    final days = contributionDates.map(dateOnly).toSet().toList()..sort();
    final ordered = [...slots]..sort((a, b) => a.start.compareTo(b.start));

    bool paused(Slot s) => pausedRanges.any(
      (r) => !s.start.isBefore(r.from) && !s.end.isAfter(r.to),
    );
    bool met(Slot s) => days.any(s.contains);

    var run = 0, longest = 0, metCount = 0;
    DateTime? runStart, runEnd;
    final missed = <Slot>[];
    final history = <StreakRun>[];
    Slot? pending;
    final weekOutcome = <DateTime, _Week>{};

    void closeRun() {
      if (run > 0) history.add(StreakRun(runStart!, runEnd!, run));
      run = 0;
      runStart = null;
    }

    for (final s in ordered) {
      if (paused(s)) continue;
      final wk = weekOutcome.putIfAbsent(weekStart(s.start), _Week.new);
      if (s.start.isAfter(t)) {
        wk.pending++; // a future slot keeps its week unresolved
        continue;
      }
      if (met(s)) {
        metCount++;
        run++;
        runStart ??= s.start;
        runEnd = s.end.isAfter(t) ? t : s.end;
        if (run > longest) longest = run;
        wk.met++;
      } else if (s.end.isBefore(t)) {
        missed.add(s);
        closeRun();
        wk.missed++;
      } else {
        pending = s; // open today, not yet met
        wk.pending++;
      }
    }
    final current = run; // streak that is still alive at the end
    closeRun();

    final resolvedWeeks = weekOutcome.values
        .where((w) => w.pending == 0 && (w.met + w.missed) > 0)
        .toList();
    final fullWeeks = resolvedWeeks.where((w) => w.missed == 0).length;

    return StreakResult(
      currentStreak: current,
      longestStreak: longest,
      lastContributionDate: days.isEmpty ? null : days.last,
      missedSlots: missed,
      metSlots: metCount,
      pendingSlot: pending,
      history: history,
      weeklyConsistencyPercent: resolvedWeeks.isEmpty
          ? 0
          : fullWeeks * 100 / resolvedWeeks.length,
    );
  }
}

class _Week {
  int met = 0, missed = 0, pending = 0;
}
