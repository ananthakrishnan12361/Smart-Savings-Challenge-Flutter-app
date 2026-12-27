/// Master switchboard for advertising. **Everything is off.** Turning ads on
/// later is a deliberate code change in this file (plus an ad provider, ad
/// unit ids and user consent), never an accident.
///
/// No ad SDK is linked, no SDK is initialised, no ad unit ids or credentials
/// live in this repository.
class AdsConfig {
  const AdsConfig({
    this.adsEnabled = false,
    this.bannerEnabled = false,
    this.appOpenEnabled = false,
    this.appOpenMinInterval = const Duration(hours: 4),
    this.appOpenMaxPerDay = 3,
    this.gracePeriod = const Duration(days: 3),
    this.failureBackoffBase = const Duration(minutes: 15),
    this.maxFailuresBeforeSessionStop = 3,
  });

  /// Master flag. When false nothing below matters and nothing is initialised.
  final bool adsEnabled;
  final bool bannerEnabled;
  final bool appOpenEnabled;

  /// Minimum time between two app-open ads.
  final Duration appOpenMinInterval;
  final int appOpenMaxPerDay;

  /// No ads at all for this long after first launch (let people get value first).
  final Duration gracePeriod;

  /// After a failed load/show, wait base * 2^(failures-1) before trying again.
  final Duration failureBackoffBase;

  /// After this many failures in a row, stop trying until the next app start.
  final int maxFailuresBeforeSessionStop;

  bool isPlacementEnabled(AdPlacement p) =>
      adsEnabled &&
      switch (p) {
        AdPlacement.banner => bannerEnabled,
        AdPlacement.appOpen => appOpenEnabled,
      };
}

enum AdPlacement { banner, appOpen }

/// Screens that may be asked about. Only a few ever allow ads; the rest are
/// listed so the rule "never on the board or on any confirm/entry screen" is
/// explicit and tested rather than implied.
enum AdScreen {
  dashboard,
  analytics,
  history,
  board,
  confirmSavings,
  addSavings,
  createChallenge,
  challengeDetail,
  notifications,
  achievements,
  settings,
  backup,
  premium,
}

abstract final class AdPolicy {
  /// Banners are allowed only on read-only overview screens, and never where
  /// the user is moving money around, entering data or deciding on a purchase.
  static const bannerScreens = {
    AdScreen.dashboard,
    AdScreen.analytics,
    AdScreen.history,
  };

  static bool screenAllowsBanner(AdScreen s) => bannerScreens.contains(s);
}
