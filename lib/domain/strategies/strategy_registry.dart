import '../entities/enums.dart';
import 'number_board_strategy.dart';
import 'scheduled_strategies.dart';
import 'strategy.dart';

/// Maps a [StrategyType] to its implementation. Add a new strategy by
/// implementing [SavingsStrategy] and registering it; nothing else changes.
class StrategyRegistry {
  StrategyRegistry(Iterable<SavingsStrategy> strategies)
      : _byType = {for (final s in strategies) s.type: s};

  factory StrategyRegistry.defaults() => StrategyRegistry(const [
        NumberBoardStrategy(),
        FixedDailyStrategy(),
        ProgressiveDailyStrategy(),
        WeeklyStrategy(),
        MonthlyStrategy(),
        FiftyTwoWeekStrategy(),
        CustomStrategy(),
      ]);

  final Map<StrategyType, SavingsStrategy> _byType;

  SavingsStrategy forType(StrategyType t) {
    final s = _byType[t];
    if (s == null) throw StrategyConfigException('Strategy "${t.name}" is not available.');
    return s;
  }

  Iterable<SavingsStrategy> get all => _byType.values;
}
