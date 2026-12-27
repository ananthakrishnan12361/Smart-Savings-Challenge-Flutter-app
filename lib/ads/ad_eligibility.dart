import '../domain/premium/entitlement.dart';
import 'ad_provider.dart';
import 'ads_config.dart';

enum AdReason {
  allowed,
  disabledByConfig,
  placementDisabled,
  screenNotAllowed,
  premium,
  entitlementUnknown,
  consentMissing,
  gracePeriod,
}

class AdDecision {
  const AdDecision(this.reason);
  final AdReason reason;
  bool get allowed => reason == AdReason.allowed;
}

class AdContext {
  const AdContext({
    required this.premium,
    required this.consent,
    required this.now,
    required this.firstSeen,
  });
  final PremiumState premium;
  final AdsConsent consent;
  final DateTime now;

  /// When the app was first launched on this device.
  final DateTime firstSeen;
}

/// The single yes/no rule for "may this user see an ad here?". Pure: no I/O,
/// so every rule is unit tested. Order matters: the cheapest and most
/// important refusals come first, and **Premium can never see ads**.
class AdEligibilityService {
  const AdEligibilityService(this.config);
  final AdsConfig config;

  AdDecision evaluate(AdPlacement placement, AdContext c, {AdScreen? screen}) {
    if (!config.adsEnabled) return const AdDecision(AdReason.disabledByConfig);
    if (!config.isPlacementEnabled(placement)) {
      return const AdDecision(AdReason.placementDisabled);
    }
    if (placement == AdPlacement.banner &&
        (screen == null || !AdPolicy.screenAllowsBanner(screen))) {
      return const AdDecision(AdReason.screenNotAllowed);
    }
    // Premium, and also "we cannot tell yet": never risk showing a paying
    // customer an ad. Unknown is treated like premium until the store answers.
    if (c.premium == PremiumState.active) {
      return const AdDecision(AdReason.premium);
    }
    if (c.premium == PremiumState.unknown) {
      return const AdDecision(AdReason.entitlementUnknown);
    }
    if (c.consent != AdsConsent.granted &&
        c.consent != AdsConsent.notRequired) {
      return const AdDecision(AdReason.consentMissing);
    }
    if (c.now.difference(c.firstSeen) < config.gracePeriod) {
      return const AdDecision(AdReason.gracePeriod);
    }
    return const AdDecision(AdReason.allowed);
  }
}
