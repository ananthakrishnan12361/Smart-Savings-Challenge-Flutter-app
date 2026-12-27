import '../entities/achievement.dart';

/// The badge catalogue and the pure rule that turns stats into progress.
abstract final class AchievementCatalog {
  static const all = <AchievementDef>[
    AchievementDef(
      key: 'first_step',
      title: 'First step',
      description: 'Confirm your first contribution.',
      icon: 'flag',
      target: 1,
      metric: AchievementMetric.contributions,
    ),
    AchievementDef(
      key: 'contributions_10',
      title: 'Getting going',
      description: 'Confirm 10 contributions.',
      icon: 'savings',
      target: 10,
      metric: AchievementMetric.contributions,
    ),
    AchievementDef(
      key: 'contributions_50',
      title: 'Steady saver',
      description: 'Confirm 50 contributions.',
      icon: 'savings',
      target: 50,
      metric: AchievementMetric.contributions,
      tier: BadgeTier.silver,
    ),
    AchievementDef(
      key: 'contributions_100',
      title: 'Century',
      description: 'Confirm 100 contributions.',
      icon: 'savings',
      target: 100,
      metric: AchievementMetric.contributions,
      tier: BadgeTier.gold,
    ),
    AchievementDef(
      key: 'days_30',
      title: 'A month of saving',
      description: 'Save on 30 different days.',
      icon: 'calendar',
      target: 30,
      metric: AchievementMetric.activeDays,
      tier: BadgeTier.silver,
    ),
    AchievementDef(
      key: 'streak_3',
      title: 'On a roll',
      description: 'Keep your schedule 3 times in a row.',
      icon: 'fire',
      target: 3,
      metric: AchievementMetric.bestStreak,
    ),
    AchievementDef(
      key: 'streak_7',
      title: 'Week warrior',
      description: 'Keep your schedule 7 times in a row.',
      icon: 'fire',
      target: 7,
      metric: AchievementMetric.bestStreak,
    ),
    AchievementDef(
      key: 'streak_14',
      title: 'Fortnight focus',
      description: 'Keep your schedule 14 times in a row.',
      icon: 'fire',
      target: 14,
      metric: AchievementMetric.bestStreak,
      tier: BadgeTier.silver,
    ),
    AchievementDef(
      key: 'streak_30',
      title: 'Habit formed',
      description: 'Keep your schedule 30 times in a row.',
      icon: 'fire',
      target: 30,
      metric: AchievementMetric.bestStreak,
      tier: BadgeTier.silver,
    ),
    AchievementDef(
      key: 'streak_50',
      title: 'Unstoppable',
      description: 'Keep your schedule 50 times in a row.',
      icon: 'fire',
      target: 50,
      metric: AchievementMetric.bestStreak,
      tier: BadgeTier.gold,
    ),
    AchievementDef(
      key: 'streak_100',
      title: 'Centurion streak',
      description: 'Keep your schedule 100 times in a row.',
      icon: 'fire',
      target: 100,
      metric: AchievementMetric.bestStreak,
      tier: BadgeTier.gold,
    ),
    AchievementDef(
      key: 'streak_365',
      title: 'A full year',
      description: 'Keep your schedule 365 times in a row.',
      icon: 'fire',
      target: 365,
      metric: AchievementMetric.bestStreak,
      tier: BadgeTier.gold,
    ),
    AchievementDef(
      key: 'planner',
      title: 'Planner',
      description: 'Create 3 challenges.',
      icon: 'plan',
      target: 3,
      metric: AchievementMetric.challengesCreated,
    ),
    AchievementDef(
      key: 'halfway',
      title: 'Halfway there',
      description: 'Reach 50% of any challenge.',
      icon: 'half',
      target: 50,
      metric: AchievementMetric.bestGoalPercent,
      tier: BadgeTier.silver,
    ),
    AchievementDef(
      key: 'goal_1',
      title: 'Goal reached',
      description: 'Complete a challenge.',
      icon: 'trophy',
      target: 1,
      metric: AchievementMetric.challengesCompleted,
      tier: BadgeTier.gold,
    ),
    AchievementDef(
      key: 'goal_3',
      title: 'Serial finisher',
      description: 'Complete 3 challenges.',
      icon: 'trophy',
      target: 3,
      metric: AchievementMetric.challengesCompleted,
      tier: BadgeTier.gold,
    ),
    AchievementDef(
      key: 'investor',
      title: 'Investor',
      description: 'Record your first investment contribution.',
      icon: 'chart',
      target: 1,
      metric: AchievementMetric.investments,
    ),
  ];
}

class AchievementEngine {
  const AchievementEngine({this.catalog = AchievementCatalog.all});
  final List<AchievementDef> catalog;

  /// Progress for every badge. [unlocked] holds previously stored unlock times:
  /// an unlocked badge stays unlocked even if a later reversal lowers a metric.
  List<AchievementStatus> evaluate(
    AchievementStats stats,
    Map<String, DateTime> unlocked,
    DateTime now,
  ) => [
    for (final d in catalog)
      () {
        final value = stats.valueOf(d.metric);
        final stored = unlocked[d.key];
        final unlockedAt = stored ?? (value >= d.target ? now : null);
        return AchievementStatus(
          def: d,
          progress: unlockedAt != null
              ? d.target
              : (value < 0 ? 0 : (value > d.target ? d.target : value)),
          unlockedAt: unlockedAt,
        );
      }(),
  ];
}
