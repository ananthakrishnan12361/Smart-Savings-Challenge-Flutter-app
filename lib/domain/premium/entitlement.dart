import 'package:equatable/equatable.dart';

enum PremiumState { active, inactive, unknown }

class Entitlement extends Equatable {
  const Entitlement({
    this.state = PremiumState.unknown,
    this.source = '',
    this.lastVerifiedAt,
  });
  final PremiumState state;

  /// play | apple | restore
  final String source;
  final DateTime? lastVerifiedAt;
  bool get isPremium => state == PremiumState.active;
  @override
  List<Object?> get props => [state, source, lastVerifiedAt];
}

enum PurchaseOutcome {
  purchased,
  restored,
  nothingToRestore,
  cancelled,
  unavailable,
  failed,
}

/// Bridge to the platform store (Google Play Billing / Apple IAP). The store is
/// the single source of truth. Implementations return null when the store
/// cannot be reached (offline, not installed) so a cached result is kept.
abstract interface class PurchaseGateway {
  /// False when this build has no store connection configured.
  bool get isAvailable;
  Future<Entitlement?> queryLifetimePremium();
  Future<PurchaseOutcome> purchaseLifetimePremium();
  Future<PurchaseOutcome> restorePurchases();
}

/// Used until a store product exists: never grants anything, never fakes a purchase.
class NoStorePurchaseGateway implements PurchaseGateway {
  const NoStorePurchaseGateway();
  @override
  bool get isAvailable => false;
  @override
  Future<Entitlement?> queryLifetimePremium() async => null;
  @override
  Future<PurchaseOutcome> purchaseLifetimePremium() async =>
      PurchaseOutcome.unavailable;
  @override
  Future<PurchaseOutcome> restorePurchases() async =>
      PurchaseOutcome.unavailable;
}

abstract interface class EntitlementRepository {
  Future<Entitlement> get();
  Stream<Entitlement> watch();
  Future<void> save(Entitlement e);
}
