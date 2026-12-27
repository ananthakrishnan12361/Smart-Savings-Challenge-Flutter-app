import 'dart:math' as math;

import '../../core/money/money.dart';
import '../entities/enums.dart';
import 'strategy.dart';

enum BoardAlgorithm {
  /// min, min+inc, min+2inc ... up to max (or boxCount), then fitted to target.
  linear,

  /// boxCount equal boxes (remainder spread over the last boxes).
  equalSplit,

  /// boxCount boxes growing by a computed increment so the sum lands on target.
  ascendingFit,
}

/// Number-based savings board.
///
/// Params (money in minor units): `algorithm`, `minMinor`, `maxMinor`,
/// `incrementMinor`, `boxCount`, `roundToMinor` (default 1 major unit),
/// `shuffleSeed` (optional, shuffles box order deterministically).
///
/// Guarantee: the returned boxes always add up to the target *exactly*, or the
/// call throws. Example: 20, 40 ... 2000 sums to 1,01,000, so for a target of
/// 1,00,000 the last box becomes 1,000.
class NumberBoardStrategy implements SavingsStrategy {
  const NumberBoardStrategy();

  @override
  StrategyType get type => StrategyType.numberBoard;
  @override
  String get displayName => 'Number savings board';
  @override
  String get description =>
      'Tap boxes of different amounts until you reach your target.';

  @override
  StrategyPlan generate(StrategyRequest r) {
    final target = r.target;
    if (target == null || target.minor <= 0) {
      throw const StrategyConfigException('Target amount is required.');
    }
    final p = Params(r.params);
    final algo = BoardAlgorithm.values.firstWhere(
      (a) => a.name == (p.optString('algorithm') ?? 'linear'),
      orElse: () =>
          throw const StrategyConfigException('Unknown board algorithm.'),
    );
    final unit = p.optInt('roundToMinor') ?? r.currency.minorPerMajor;
    if (unit <= 0) {
      throw const StrategyConfigException('Rounding unit must be positive.');
    }

    final warnings = <String>[];
    final boxes = switch (algo) {
      BoardAlgorithm.linear => _linear(p, target.minor, unit, warnings),
      BoardAlgorithm.equalSplit => _equalSplit(p, target.minor, unit),
      BoardAlgorithm.ascendingFit => _ascendingFit(
        p,
        target.minor,
        unit,
        warnings,
      ),
    };

    final seed = p.optInt('shuffleSeed');
    if (seed != null) boxes.shuffle(math.Random(seed));

    final sum = boxes.fold<int>(0, (a, b) => a + b);
    if (sum != target.minor || boxes.any((b) => b <= 0)) {
      // Defensive: never hand back a board that does not match the target.
      throw StateError(
        'Board total $sum does not match target ${target.minor}.',
      );
    }
    if (boxes.length > kMaxPlanItems) {
      throw const StrategyConfigException(
        'Too many boxes. Increase the step or reduce the range.',
      );
    }
    return StrategyPlan(
      type: type,
      currency: r.currency,
      items: [
        for (var i = 0; i < boxes.length; i++)
          PlanItem(sequence: i + 1, amount: Money(boxes[i], r.currency)),
      ],
      warnings: warnings,
    );
  }

  List<int> _linear(Params p, int target, int unit, List<String> warnings) {
    final min = p.reqInt('minMinor', min: 1, label: 'Minimum amount');
    final inc = p.reqInt('incrementMinor', min: 1, label: 'Increment');
    final max = p.optInt('maxMinor');
    final count = p.optInt('boxCount');
    if (max == null && count == null) {
      throw const StrategyConfigException(
        'Set a maximum amount or a number of boxes.',
      );
    }
    if (max != null && max < min) {
      throw const StrategyConfigException(
        'Maximum must be at least the minimum.',
      );
    }

    final boxes = <int>[];
    for (
      var v = min;
      (max == null || v <= max) &&
          (count == null || boxes.length < count) &&
          boxes.length <= kMaxPlanItems;
      v += inc
    ) {
      boxes.add(v);
    }
    final base = boxes.fold<int>(0, (a, b) => a + b);
    if (base != target) {
      _fit(boxes, target, min, max);
      warnings.add('Boxes were adjusted so the total is exactly the target.');
    }
    return boxes;
  }

  /// Adjusts [boxes] in place so they sum to [target]. Prefers changing only
  /// the final box; falls back to dropping/adding boxes at the end.
  void _fit(List<int> boxes, int target, int min, int? max) {
    var sum = boxes.fold<int>(0, (a, b) => a + b);
    if (sum < target) {
      var diff = target - sum;
      final cap = max ?? (1 << 52);
      if (boxes.last + diff <= cap) {
        boxes[boxes.length - 1] += diff;
        return;
      }
      // Top up the last box to the cap, then add extra boxes for the rest.
      diff -= cap - boxes.last;
      boxes[boxes.length - 1] = cap;
      while (diff > 0) {
        var b = math.min(diff, cap);
        final rest = diff - b;
        if (rest > 0 && rest < min) {
          b = diff - min; // keep the final remainder >= min
        }
        if (b < min) {
          boxes[boxes.length - 1] +=
              diff; // tiny remainder: merge into last box
          break;
        }
        boxes.add(b);
        diff -= b;
      }
      return;
    }
    var excess = sum - target;
    while (boxes.isNotEmpty && excess > 0) {
      final last = boxes.last;
      if (last - excess >= min) {
        boxes[boxes.length - 1] = last - excess;
        excess = 0;
      } else if (last <= excess) {
        boxes.removeLast();
        excess -= last;
      } else {
        // 0 < last - excess < min: drop this box, give its leftover to the previous one.
        final leftover = last - excess;
        boxes.removeLast();
        excess = 0;
        if (boxes.isEmpty) {
          boxes.add(leftover);
        } else {
          boxes[boxes.length - 1] += leftover;
        }
      }
    }
    if (boxes.isEmpty) {
      throw const StrategyConfigException(
        'Target is too small for this minimum amount.',
      );
    }
  }

  List<int> _equalSplit(Params p, int target, int unit) {
    final n = p.reqInt(
      'boxCount',
      min: 1,
      max: kMaxPlanItems,
      label: 'Number of boxes',
    );
    final base = (target ~/ n) ~/ unit * unit;
    if (base <= 0) {
      throw const StrategyConfigException(
        'Target is too small for that many boxes.',
      );
    }
    final boxes = List<int>.filled(n, base);
    var left = target - base * n;
    for (var i = n - 1; left >= unit; i = i == 0 ? n - 1 : i - 1) {
      boxes[i] += unit;
      left -= unit;
    }
    boxes[n - 1] += left;
    return boxes;
  }

  List<int> _ascendingFit(
    Params p,
    int target,
    int unit,
    List<String> warnings,
  ) {
    final n = p.reqInt(
      'boxCount',
      min: 2,
      max: kMaxPlanItems,
      label: 'Number of boxes',
    );
    final min = p.optInt('minMinor') ?? unit;
    if (min < 1) {
      throw const StrategyConfigException('Minimum must be positive.');
    }
    if (target < n * min) {
      throw const StrategyConfigException(
        'Target is too small for that many boxes.',
      );
    }
    final steps = n * (n - 1) ~/ 2;
    final inc = ((target - n * min) ~/ steps) ~/ unit * unit;
    final boxes = [for (var i = 0; i < n; i++) min + i * inc];
    var left = target - boxes.fold<int>(0, (a, b) => a + b);
    // Add leftover one unit at a time from the largest box downward: order stays ascending.
    for (var i = n - 1; left >= unit; i = i == 0 ? n - 1 : i - 1) {
      boxes[i] += unit;
      left -= unit;
    }
    boxes[n - 1] += left;
    if (inc == 0) {
      warnings.add(
        'Target is close to the minimum, so boxes are nearly equal.',
      );
    }
    return boxes;
  }
}
