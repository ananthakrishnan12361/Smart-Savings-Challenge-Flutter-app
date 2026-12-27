import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/providers/ad_providers.dart';
import 'ads_config.dart';

/// Place at the bottom of an overview screen. It takes **zero space** unless an
/// eligible banner is actually ready, so with ads disabled nothing changes.
class BannerAdSlot extends ConsumerWidget {
  const BannerAdSlot({super.key, required this.screen});
  final AdScreen screen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final banner = ref.watch(bannerProvider(screen));
    final w = banner.value;
    if (w == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Advertisement', style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 4),
          w,
        ],
      ),
    );
  }
}
