import 'package:material_ui/material_ui.dart';

import 'ad_provider.dart';
import 'ads_config.dart';

/// AdMob placeholder. It links NO SDK, holds NO ad unit ids and never
/// initialises anything. To implement later: add `google_mobile_ads`, put the
/// app id in the Android manifest, supply unit ids at build time (not in git),
/// request UMP consent before [initialize], and fill in the methods below.
class AdMobAdProvider implements AdProvider {
  const AdMobAdProvider();
  @override
  String get name => 'admob';
  @override
  bool get isInitialized => false;
  @override
  Future<void> initialize() async =>
      throw const AdsException('AdMob is not integrated in this build.');
  @override
  Widget? banner(AdScreen screen) => null;
  @override
  Future<bool> showAppOpen() async => false;
}

/// Second placeholder, proving the interface is network-agnostic (e.g. a
/// mediation partner or a privacy-first network). Same rules: no SDK, no keys.
class AlternativeAdProvider implements AdProvider {
  const AlternativeAdProvider();
  @override
  String get name => 'alternative';
  @override
  bool get isInitialized => false;
  @override
  Future<void> initialize() async => throw const AdsException(
    'The alternative ad provider is not integrated in this build.',
  );
  @override
  Widget? banner(AdScreen screen) => null;
  @override
  Future<bool> showAppOpen() async => false;
}
