import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/premium_pricing.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../core/providers/backup_providers.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/responsive_body.dart';
import '../../../domain/premium/entitlement.dart';

class PremiumScreen extends ConsumerWidget {
  const PremiumScreen({super.key});

  String _message(PurchaseOutcome o) => switch (o) {
    PurchaseOutcome.purchased => 'Thank you! Premium is active.',
    PurchaseOutcome.restored => 'Premium restored.',
    PurchaseOutcome.nothingToRestore =>
      'No earlier purchase was found for this store account.',
    PurchaseOutcome.cancelled => 'Purchase cancelled.',
    PurchaseOutcome.unavailable =>
      'The store is not connected in this build yet.',
    PurchaseOutcome.failed =>
      'Something went wrong. You were not charged by this app.',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final premium = ref.watch(isPremiumProvider);
    final store = ref.watch(purchaseGatewayProvider);
    final service = ref.watch(entitlementServiceProvider);
    const perks = [
      (
        Icons.block_rounded,
        'No ads, ever',
        'Premium never sees an advertisement.',
      ),
      (
        Icons.cloud_upload_rounded,
        'Encrypted cloud backup',
        'To your own Google Drive, only after you connect and consent.',
      ),
      (
        Icons.all_inclusive_rounded,
        'Lifetime',
        'One purchase. No subscription.',
      ),
    ];
    Future<void> run(Future<PurchaseOutcome> Function() f) async {
      final o = await f();
      if (context.mounted) showMessage(context, _message(o));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Premium')),
      body: SafeArea(
        child: ResponsiveBody(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.xl),
                decoration: BoxDecoration(
                  gradient: AppColors.heroGradient,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.workspace_premium_rounded,
                      color: AppColors.gold,
                      size: 36,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      premium
                          ? 'You have Lifetime Premium'
                          : 'Lifetime Premium',
                      style: t.textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (!premium) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            PremiumPricing.lifetimePrice,
                            style: t.textTheme.displaySmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                PremiumPricing.lifetimeCaption,
                                style: t.textTheme.bodyMedium?.copyWith(
                                  color: Colors.white70,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Everything that matters stays free: challenges, boards, streaks, reminders, analytics, and local backup and transfer. Premium adds convenience.',
                style: t.textTheme.bodyMedium?.copyWith(
                  color: t.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              GroupedCard(
                children: [
                  for (final p in perks)
                    ListTile(
                      leading: IconBadge(icon: p.$1, color: AppColors.primary),
                      title: Text(p.$2),
                      subtitle: Text(p.$3),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              if (!premium)
                FilledButton(
                  onPressed: store.isAvailable
                      ? () => run(service.purchase)
                      : null,
                  child: Text(
                    store.isAvailable
                        ? 'Get Lifetime Premium • ${PremiumPricing.lifetimePrice}'
                        : 'Not available in this build yet',
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: () => run(service.restore),
                child: const Text('Restore purchases'),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Purchases are handled by Google Play and tied to your store account. The final price is confirmed by Google Play at checkout. Premium status is never read from a backup file.',
                style: t.textTheme.bodySmall?.copyWith(
                  color: t.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
