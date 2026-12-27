import 'package:material_ui/material_ui.dart';

import '../domain/premium/entitlement.dart';
import 'ad_eligibility.dart';
import 'ad_frequency.dart';
import 'ad_provider.dart';
import 'ads_config.dart';

/// The only thing the UI talks to. It guarantees:
///  * with ads disabled (today), the provider is never touched or initialised;
///  * Premium (or unknown entitlement) never reaches the provider;
///  * the provider is initialised lazily, once, only for an eligible request;
///  * any ad failure is swallowed, counted and backed off; it can never crash
///    the app or block the user.
class AdManager {
  AdManager({
    required this.config,
    required this.provider,
    required this.store,
    required this.premium,
    required this.consent,
    required this.clock,
  }) : eligibility = AdEligibilityService(config),
       frequency = AdFrequencyController(config);

  final AdsConfig config;
  final AdProvider provider;
  final AdStateStore store;
  final Future<PremiumState> Function() premium;
  final Future<AdsConsent> Function() consent;
  final DateTime Function() clock;
  final AdEligibilityService eligibility;
  final AdFrequencyController frequency;

  bool _initFailed = false;
  int _sessionFailures = 0;
  AdState? _state;

  Future<AdState> _load() async {
    var s = _state ?? await store.load();
    if (s.firstSeen == null) {
      s = s.copyWith(firstSeen: clock());
      await store.save(s);
    }
    return _state = s;
  }

  Future<void> _save(AdState s) async {
    _state = s;
    await store.save(s);
  }

  Future<AdContext> _context() async => AdContext(
    premium: await premium(),
    consent: await consent(),
    now: clock(),
    firstSeen: (await _load()).firstSeen!,
  );

  Future<bool> _ensureInitialised() async {
    if (_initFailed) return false;
    if (provider.isInitialized) return true;
    try {
      await provider.initialize();
      return provider.isInitialized;
    } catch (e) {
      _initFailed = true; // do not retry this session
      debugPrint('Ads unavailable: $e');
      return false;
    }
  }

  /// Fast, synchronous-friendly check for the banner slot.
  Future<AdDecision> bannerDecision(AdScreen screen) async {
    if (!config.adsEnabled) return const AdDecision(AdReason.disabledByConfig);
    return eligibility.evaluate(
      AdPlacement.banner,
      await _context(),
      screen: screen,
    );
  }

  /// Returns the banner to display, or null (the common case today).
  Future<Widget?> bannerFor(AdScreen screen) async {
    try {
      if (!(await bannerDecision(screen)).allowed) return null;
      if (!await _ensureInitialised()) return null;
      return provider.banner(screen);
    } catch (e) {
      debugPrint('Banner failed: $e');
      return null;
    }
  }

  /// Called when the app returns to the foreground. True if an ad was shown.
  Future<bool> maybeShowAppOpen() async {
    try {
      if (!config.adsEnabled || !config.appOpenEnabled) return false;
      final ctx = await _context();
      if (!eligibility.evaluate(AdPlacement.appOpen, ctx).allowed) return false;
      final state = await _load();
      final verdict = frequency.check(
        state,
        ctx.now,
        sessionFailures: _sessionFailures,
      );
      if (verdict != FrequencyVerdict.ok) return false;
      if (!await _ensureInitialised()) return false;
      final shown = await provider.showAppOpen();
      if (shown) {
        await _save(frequency.recordShown(state, ctx.now));
        _sessionFailures = 0;
      }
      return shown;
    } catch (e) {
      debugPrint('App-open ad failed: $e');
      _sessionFailures++;
      final s = await _load();
      await _save(frequency.recordFailure(s, clock()));
      return false;
    }
  }
}
