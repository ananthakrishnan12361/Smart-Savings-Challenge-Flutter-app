/// Domain enums. They are persisted by [name] as TEXT, and unknown values from
/// a newer app version fall back safely, so adding values never needs a DB migration.
T enumByName<T extends Enum>(List<T> values, String name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

enum ChallengeStatus { active, paused, completed, cancelled }

/// Savings vs investment are tracked separately. Both are manual entries; the
/// app never claims a real bank transfer or investment took place.
enum EntryKind { savings, investment }

enum StrategyType {
  numberBoard,
  progressiveDaily,
  fixedDaily,
  weekly,
  monthly,
  fiftyTwoWeek,
  custom,
}

enum Frequency { daily, weekly, monthly, custom }

enum EntryType { contribution, reversal, correction, withdrawal }

/// Which boxes saved-but-unallocated money fills first.
enum BoardFillOrder { smallestFirst, biggestFirst }

const boardFillOrderKey = 'board_fill_order';

/// Big deposits go to the big boxes first; the leftover that cannot fill the
/// next box shows as partial progress on it.
const defaultBoardFillOrder = BoardFillOrder.biggestFirst;

enum BoardItemStatus { pending, completed }
