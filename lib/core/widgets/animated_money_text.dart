import 'package:material_ui/material_ui.dart';

import '../money/money.dart';

/// Counts up to [value] whenever it changes.
class AnimatedMoneyText extends StatelessWidget {
  const AnimatedMoneyText({
    super.key,
    required this.value,
    this.style,
    this.compact = false,
    this.duration = const Duration(milliseconds: 900),
  });

  final Money value;
  final TextStyle? style;
  final bool compact;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.minor.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(
        Money(v.round(), value.currency).format(compact: compact),
        style: style,
      ),
    );
  }
}
