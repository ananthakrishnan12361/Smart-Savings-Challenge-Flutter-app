import 'package:material_ui/material_ui.dart';

import '../money/money.dart';
import 'ui_kit.dart';

/// Counts up to [value] whenever it changes.
class AnimatedMoneyText extends StatelessWidget {
  const AnimatedMoneyText({
    super.key,
    required this.value,
    this.style,
    this.compact = false,
    this.whole = false,
    this.duration = const Duration(milliseconds: 900),
  });

  final Money value;
  final TextStyle? style;
  final bool compact;

  /// Rounds to whole major units (headline figures).
  final bool whole;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.minor.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(
        (whole
                ? Money(v.round(), value.currency).whole
                : Money(v.round(), value.currency))
            .format(compact: compact),
        style: style,
      ),
    );
  }
}
