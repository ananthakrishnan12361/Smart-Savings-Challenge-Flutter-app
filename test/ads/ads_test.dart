import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_savings_challenge/ads/ad_eligibility.dart';
import 'package:smart_savings_challenge/ads/ad_frequency.dart';
import 'package:smart_savings_challenge/ads/ad_manager.dart';
import 'package:smart_savings_challenge/ads/ad_provider.dart';
import 'package:smart_savings_challenge/ads/ad_providers_stub.dart';
import 'package:smart_savings_challenge/ads/ads_config.dart';
import 'package:smart_savings_challenge/domain/premium/entitlement.dart';

class SpyProvider implements AdProvider {
  int initCalls = 0, bannerCalls = 0, openCalls = 0;
  bool failInit = false, failShow = false, showResult = true, _ready = false;
  @override
  String get name => 'spy';
  @override
  bool get isInitialized => _ready;
  @override
  Future<void> initialize() async {
    initCalls++;
    if (failInit) throw const AdsException('init failed');
    _ready = true;
  }

  @override
  Widget? banner(AdScreen screen) {
    bannerCalls++;
    return const SizedBox(height: 50);
  }

  @override
  Future<bool> showAppOpen() async {
    openCalls++;
    if (failShow) throw const AdsException('show failed');
    return showResult;
  }
}

class MemoryStore implements AdStateStore {
  AdState state = const AdState();
  @override
  Future<AdState> load() async => state;
  @override
  Future<void> save(AdState s) async => state = s;
}

const on = AdsConfig(
  adsEnabled: true,
  bannerEnabled: true,
  appOpenEnabled: true,
);

void main() {
  final install = DateTime(2026, 3, 1, 9);
  final later = DateTime(2026, 3, 10, 9); // well past the grace period

  AdContext ctx({
    PremiumState premium = PremiumState.inactive,
    AdsConsent consent = AdsConsent.granted,
    DateTime? now,
  }) => AdContext(
    premium: premium,
    consent: consent,
    now: now ?? later,
    firstSeen: install,
  );

  group('shipped defaults', () {
    test('every flag is off', () {
      const c = AdsConfig();
      expect(c.adsEnabled, isFalse);
      expect(c.bannerEnabled, isFalse);
      expect(c.appOpenEnabled, isFalse);
      for (final p in AdPlacement.values) {
        expect(c.isPlacementEnabled(p), isFalse);
      }
    });

    test('placement flags do nothing while the master switch is off', () {
      const c = AdsConfig(bannerEnabled: true, appOpenEnabled: true);
      expect(c.isPlacementEnabled(AdPlacement.banner), isFalse);
      expect(c.isPlacementEnabled(AdPlacement.appOpen), isFalse);
    });

    test('placeholder providers never initialise and show nothing', () async {
      for (final p in <AdProvider>[
        const NoopAdProvider(),
        const AdMobAdProvider(),
        const AlternativeAdProvider(),
      ]) {
        expect(p.isInitialized, isFalse);
        expect(p.banner(AdScreen.dashboard), isNull);
        expect(await p.showAppOpen(), isFalse);
      }
      await const NoopAdProvider().initialize();
      await expectLater(
        const AdMobAdProvider().initialize(),
        throwsA(isA<AdsException>()),
      );
    });
  });

  group('AdEligibilityService', () {
    const svc = AdEligibilityService(on);

    test('an ordinary consented user past the grace period is allowed', () {
      expect(
        svc
            .evaluate(AdPlacement.banner, ctx(), screen: AdScreen.dashboard)
            .reason,
        AdReason.allowed,
      );
      expect(svc.evaluate(AdPlacement.appOpen, ctx()).allowed, isTrue);
    });

    test('Premium never sees ads, on any placement or screen', () {
      final premium = ctx(premium: PremiumState.active);
      for (final s in AdScreen.values) {
        expect(
          svc.evaluate(AdPlacement.banner, premium, screen: s).allowed,
          isFalse,
        );
      }
      expect(
        svc.evaluate(AdPlacement.appOpen, premium).reason,
        AdReason.premium,
      );
    });

    test('unknown entitlement is treated as "do not show"', () {
      expect(
        svc
            .evaluate(
              AdPlacement.banner,
              ctx(premium: PremiumState.unknown),
              screen: AdScreen.dashboard,
            )
            .reason,
        AdReason.entitlementUnknown,
      );
    });

    test(
      'banners are refused on board, confirm, entry and purchase screens',
      () {
        final allowed = <AdScreen>{
          for (final s in AdScreen.values)
            if (svc.evaluate(AdPlacement.banner, ctx(), screen: s).allowed) s,
        };
        expect(allowed, {
          AdScreen.dashboard,
          AdScreen.analytics,
          AdScreen.history,
        });
        for (final blocked in [
          AdScreen.board,
          AdScreen.confirmSavings,
          AdScreen.addSavings,
          AdScreen.createChallenge,
          AdScreen.premium,
          AdScreen.backup,
          AdScreen.settings,
        ]) {
          expect(
            svc.evaluate(AdPlacement.banner, ctx(), screen: blocked).reason,
            AdReason.screenNotAllowed,
          );
        }
        expect(
          svc.evaluate(AdPlacement.banner, ctx()).reason,
          AdReason.screenNotAllowed,
          reason: 'a banner request without a screen is refused',
        );
      },
    );

    test(
      'consent: unknown and denied block; granted and not-required allow',
      () {
        for (final c in [AdsConsent.unknown, AdsConsent.denied]) {
          expect(
            svc.evaluate(AdPlacement.appOpen, ctx(consent: c)).reason,
            AdReason.consentMissing,
          );
        }
        for (final c in [AdsConsent.granted, AdsConsent.notRequired]) {
          expect(
            svc.evaluate(AdPlacement.appOpen, ctx(consent: c)).allowed,
            isTrue,
          );
        }
      },
    );

    test('no ads during the grace period after install', () {
      expect(
        svc
            .evaluate(
              AdPlacement.appOpen,
              ctx(now: install.add(const Duration(days: 1))),
            )
            .reason,
        AdReason.gracePeriod,
      );
    });

    test(
      'a disabled placement is refused even when the master switch is on',
      () {
        const only = AdEligibilityService(
          AdsConfig(adsEnabled: true, bannerEnabled: true),
        );
        expect(
          only.evaluate(AdPlacement.appOpen, ctx()).reason,
          AdReason.placementDisabled,
        );
      },
    );
  });

  group('AdFrequencyController', () {
    const f = AdFrequencyController(on);
    final t0 = DateTime(2026, 3, 10, 9);

    test('minimum interval between app-open ads', () {
      final s = f.recordShown(const AdState(), t0);
      expect(
        f.check(s, t0.add(const Duration(hours: 1)), sessionFailures: 0),
        FrequencyVerdict.tooSoon,
      );
      expect(
        f.check(
          s,
          t0.add(const Duration(hours: 4, minutes: 1)),
          sessionFailures: 0,
        ),
        FrequencyVerdict.ok,
      );
    });

    test('daily cap, reset the next day', () {
      var s = const AdState();
      for (var i = 0; i < on.appOpenMaxPerDay; i++) {
        s = f.recordShown(s, DateTime(2026, 3, 10, 1 + i));
      }
      expect(s.shownToday, on.appOpenMaxPerDay);
      expect(
        f.check(s, DateTime(2026, 3, 10, 23), sessionFailures: 0),
        FrequencyVerdict.dailyCap,
      );
      expect(
        f.check(s, DateTime(2026, 3, 11, 9), sessionFailures: 0),
        FrequencyVerdict.ok,
      );
    });

    test('failures back off exponentially and a success clears them', () {
      var s = f.recordFailure(const AdState(), t0);
      expect(
        f.check(s, t0.add(const Duration(minutes: 5)), sessionFailures: 1),
        FrequencyVerdict.backingOff,
      );
      expect(
        f.check(s, t0.add(const Duration(minutes: 16)), sessionFailures: 1),
        FrequencyVerdict.ok,
      );
      s = f.recordFailure(s, t0);
      expect(
        f.check(s, t0.add(const Duration(minutes: 20)), sessionFailures: 2),
        FrequencyVerdict.backingOff,
      );
      expect(
        f.check(s, t0.add(const Duration(minutes: 31)), sessionFailures: 2),
        FrequencyVerdict.ok,
      );
      s = f.recordShown(s, t0.add(const Duration(hours: 1)));
      expect(s.failures, 0);
    });

    test('too many failures in a row stop ads for the session', () {
      expect(
        f.check(
          const AdState(),
          t0,
          sessionFailures: on.maxFailuresBeforeSessionStop,
        ),
        FrequencyVerdict.sessionStopped,
      );
    });

    test('state survives JSON', () {
      final s = f.recordShown(f.recordFailure(AdState(firstSeen: t0), t0), t0);
      expect(AdState.fromJson(s.toJson()).toJson(), s.toJson());
    });
  });

  group('AdManager', () {
    late SpyProvider spy;
    late MemoryStore store;
    late DateTime now;
    var premium = PremiumState.inactive;
    var consent = AdsConsent.granted;

    AdManager manager({AdsConfig config = on}) => AdManager(
      config: config,
      provider: spy,
      store: store,
      premium: () async => premium,
      consent: () async => consent,
      clock: () => now,
    );

    setUp(() {
      spy = SpyProvider();
      store = MemoryStore()..state = AdState(firstSeen: install);
      now = later;
      premium = PremiumState.inactive;
      consent = AdsConsent.granted;
    });

    test('DISABLED: the provider is never initialised or called', () async {
      final m = manager(config: const AdsConfig());
      expect(await m.bannerFor(AdScreen.dashboard), isNull);
      expect(await m.maybeShowAppOpen(), isFalse);
      expect(spy.initCalls + spy.bannerCalls + spy.openCalls, 0);
    });

    test(
      'PREMIUM: ads fully enabled, yet the provider is never touched',
      () async {
        premium = PremiumState.active;
        final m = manager();
        expect(await m.bannerFor(AdScreen.dashboard), isNull);
        expect(await m.maybeShowAppOpen(), isFalse);
        expect(spy.initCalls + spy.bannerCalls + spy.openCalls, 0);
      },
    );

    test('no consent: the SDK is not initialised', () async {
      consent = AdsConsent.unknown;
      final m = manager();
      expect(await m.bannerFor(AdScreen.dashboard), isNull);
      expect(await m.maybeShowAppOpen(), isFalse);
      expect(spy.initCalls, 0);
    });

    test('blocked screens never reach the provider', () async {
      final m = manager();
      expect(await m.bannerFor(AdScreen.board), isNull);
      expect(await m.bannerFor(AdScreen.confirmSavings), isNull);
      expect(spy.initCalls + spy.bannerCalls, 0);
    });

    test(
      'an eligible user gets a banner; the SDK initialises once, lazily',
      () async {
        final m = manager();
        expect(await m.bannerFor(AdScreen.analytics), isNotNull);
        expect(await m.bannerFor(AdScreen.dashboard), isNotNull);
        expect(spy.initCalls, 1);
      },
    );

    test('app-open obeys the interval and the daily cap', () async {
      final m = manager(); // 09:00
      expect(await m.maybeShowAppOpen(), isTrue);
      now = DateTime(2026, 3, 10, 10);
      expect(await m.maybeShowAppOpen(), isFalse, reason: 'too soon');
      expect(spy.openCalls, 1);
      now = DateTime(2026, 3, 10, 13, 30);
      expect(await m.maybeShowAppOpen(), isTrue);
      now = DateTime(2026, 3, 10, 18);
      expect(await m.maybeShowAppOpen(), isTrue);
      now = DateTime(2026, 3, 10, 23, 30);
      expect(await m.maybeShowAppOpen(), isFalse, reason: '4th of the day');
      now = DateTime(2026, 3, 11, 9);
      expect(await m.maybeShowAppOpen(), isTrue, reason: 'new day');
    });

    test('no ads in the first days after install', () async {
      now = install.add(const Duration(hours: 5));
      final m = manager();
      expect(await m.maybeShowAppOpen(), isFalse);
      expect(await m.bannerFor(AdScreen.dashboard), isNull);
      expect(spy.initCalls, 0);
    });

    test(
      'an SDK init failure is swallowed and not retried this session',
      () async {
        spy.failInit = true;
        final m = manager();
        expect(await m.bannerFor(AdScreen.dashboard), isNull);
        expect(await m.maybeShowAppOpen(), isFalse);
        expect(await m.bannerFor(AdScreen.dashboard), isNull);
        expect(spy.initCalls, 1);
      },
    );

    test('a failing show never throws, is counted, and backs off', () async {
      spy.failShow = true;
      final m = manager();
      expect(await m.maybeShowAppOpen(), isFalse);
      expect(store.state.failures, 1);
      now = now.add(const Duration(minutes: 5));
      expect(await m.maybeShowAppOpen(), isFalse);
      expect(spy.openCalls, 1, reason: 'still backing off, not retried');
    });

    test('a provider with no ad ready is not counted as shown', () async {
      spy.showResult = false;
      final m = manager();
      expect(await m.maybeShowAppOpen(), isFalse);
      expect(store.state.shownToday, 0);
    });

    test('first-seen is recorded on first use', () async {
      store.state = const AdState();
      await manager().maybeShowAppOpen();
      expect(store.state.firstSeen, later);
    });
  });
}
