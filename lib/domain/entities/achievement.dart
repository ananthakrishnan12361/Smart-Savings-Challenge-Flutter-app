import 'package:equatable/equatable.dart';

enum BadgeTier { bronze, silver, gold }

/// A badge definition. Definitions live in code (never in the database), so
/// adding a badge later needs no migration; only unlock state is stored.
class AchievementDef extends Equatable {
  const AchievementDef({
    required this.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.target,
    required this.metric,
    this.tier = BadgeTier.bronze,
  });

  final String key;
  final String title;
  final String description;

  /// UI icon name; mapped to an icon in the presentation layer.
  final String icon;

  /// The metric value at which the badge unlocks.
  final int target;
  final AchievementMetric metric;
  final BadgeTier tier;

  @override
  List<Object?> get props => [key];
}

enum AchievementMetric {
  contributions,
  activeDays,
  bestStreak,
  challengesCreated,
  challengesCompleted,
  bestGoalPercent,
  investments,
}

/// Currency-neutral numbers the badges are measured against.
class AchievementStats extends Equatable {
  const AchievementStats({
    this.contributions = 0,
    this.activeDays = 0,
    this.bestStreak = 0,
    this.challengesCreated = 0,
    this.challengesCompleted = 0,
    this.bestGoalPercent = 0,
    this.investments = 0,
  });

  /// Confirmed contributions that were not reversed.
  final int contributions;

  /// Distinct days with a positive net contribution.
  final int activeDays;
  final int bestStreak;
  final int challengesCreated;
  final int challengesCompleted;

  /// Highest progress (0-100) reached by any challenge.
  final int bestGoalPercent;
  final int investments;

  int valueOf(AchievementMetric m) => switch (m) {
    AchievementMetric.contributions => contributions,
    AchievementMetric.activeDays => activeDays,
    AchievementMetric.bestStreak => bestStreak,
    AchievementMetric.challengesCreated => challengesCreated,
    AchievementMetric.challengesCompleted => challengesCompleted,
    AchievementMetric.bestGoalPercent => bestGoalPercent,
    AchievementMetric.investments => investments,
  };

  @override
  List<Object?> get props => [
    contributions,
    activeDays,
    bestStreak,
    challengesCreated,
    challengesCompleted,
    bestGoalPercent,
    investments,
  ];
}

class AchievementStatus extends Equatable {
  const AchievementStatus({
    required this.def,
    required this.progress,
    this.unlockedAt,
  });
  final AchievementDef def;

  /// Capped at [AchievementDef.target].
  final int progress;
  final DateTime? unlockedAt;

  bool get unlocked => unlockedAt != null;
  double get fraction => def.target == 0 ? 1 : progress / def.target;

  @override
  List<Object?> get props => [def, progress, unlockedAt];
}
