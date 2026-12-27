import 'package:material_ui/material_ui.dart';

import '../constants/app_spacing.dart';
import '../money/money.dart';

extension WholeMoney on Money {
  /// Rounds to the nearest whole major unit for headline figures
  /// (₹56,635 instead of ₹56,634.78). Exact values stay in lists and detail.
  Money get whole {
    final per = currency.minorPerMajor;
    return Money(((minor / per).round()) * per, currency);
  }
}

/// A single card holding several evenly spaced figures with thin dividers.
class StatStrip extends StatelessWidget {
  const StatStrip({super.key, required this.items});
  final List<StatStripItem> items;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: IntrinsicHeight(
          child: Row(
            children: [
              for (final (i, it) in items.indexed) ...[
                if (i > 0)
                  VerticalDivider(
                    width: 1,
                    thickness: 1,
                    indent: 6,
                    endIndent: 6,
                    color: t.colorScheme.outlineVariant.withValues(alpha: 0.4),
                  ),
                Expanded(child: _Cell(item: it)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class StatStripItem {
  const StatStripItem({
    required this.icon,
    required this.value,
    required this.label,
    this.color,
  });
  final IconData icon;
  final String value;
  final String label;
  final Color? color;
}

class _Cell extends StatelessWidget {
  const _Cell({required this.item});
  final StatStripItem item;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = item.color ?? t.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(item.icon, size: 18, color: c),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              item.value,
              maxLines: 1,
              style: t.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.textTheme.labelSmall?.copyWith(
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Rounded tinted icon used as a leading element in rows.
class IconBadge extends StatelessWidget {
  const IconBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 40,
  });
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(size * 0.32),
    ),
    child: Icon(icon, size: size * 0.52, color: color),
  );
}

/// A card that groups rows and draws hairline dividers between them.
class GroupedCard extends StatelessWidget {
  const GroupedCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (i, c) in children.indexed) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 68,
                color: t.colorScheme.outlineVariant.withValues(alpha: 0.35),
              ),
            c,
          ],
        ],
      ),
    );
  }
}

/// Small tinted pill (icon optional).
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.icon, this.color});
  final String text;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: c),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
