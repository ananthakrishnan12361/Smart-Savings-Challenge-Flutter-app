import 'entitlement.dart';

/// Single place that answers "is this user premium?". Lifetime premium is
/// ad-free and unlocks cloud backup. The result is cached so it works offline;
/// only the store can change it. A backup file or a settings value cannot.
class EntitlementService {
  EntitlementService({
    required this.repository,
    required this.gateway,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final EntitlementRepository repository;
  final PurchaseGateway gateway;
  final DateTime Function() _clock;

  static const productKey = 'lifetime_premium';

  Future<bool> isPremium() async => (await repository.get()).isPremium;
  Stream<Entitlement> watch() => repository.watch();

  Future<void> _store(Entitlement? fresh, String source) async {
    if (fresh == null) return; // store unreachable: keep the cached answer
    await repository.save(
      Entitlement(
        state: fresh.state,
        source: fresh.source.isEmpty ? source : fresh.source,
        lastVerifiedAt: _clock(),
      ),
    );
  }

  /// Re-checks with the store (app start / resume). Offline keeps the cache.
  Future<void> refresh() async =>
      _store(await gateway.queryLifetimePremium(), 'play');

  Future<PurchaseOutcome> purchase() async {
    final outcome = await gateway.purchaseLifetimePremium();
    if (outcome == PurchaseOutcome.purchased) await refresh();
    return outcome;
  }

  Future<PurchaseOutcome> restore() async {
    final outcome = await gateway.restorePurchases();
    if (outcome == PurchaseOutcome.restored) {
      await _store(await gateway.queryLifetimePremium(), 'restore');
    }
    return outcome;
  }
}
