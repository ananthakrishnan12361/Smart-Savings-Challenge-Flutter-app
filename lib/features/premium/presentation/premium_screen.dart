import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_spacing.dart';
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
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Text(
                premium ? 'You have Lifetime Premium' : 'Lifetime Premium',
                style: t.textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Everything that matters stays free: challenges, boards, streaks, reminders, analytics, and local backup and transfer. Premium adds convenience.',
                style: t.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.lg),
              for (final p in perks)
                Card(
                  child: ListTile(
                    leading: Icon(p.$1, color: t.colorScheme.primary),
                    title: Text(p.$2),
                    subtitle: Text(p.$3),
                  ),
                ),
              const SizedBox(height: AppSpacing.lg),
              if (!premium)
                FilledButton(
                  onPressed: store.isAvailable
                      ? () => run(service.purchase)
                      : null,
                  child: Text(
                    store.isAvailable
                        ? 'Get Lifetime Premium'
                        : 'Not available in this build yet',
                  ),
                ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => run(service.restore),
                child: const Text('Restore purchases'),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Purchases are handled by Google Play and tied to your store account. Premium status is never read from a backup file.',
                style: t.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
