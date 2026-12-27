import 'package:material_ui/material_ui.dart';

import 'ads_config.dart';

enum AdsConsent {
  /// Not asked / not known yet. Treated as "no ads".
  unknown,
  notRequired,
  granted,
  denied,
}

class AdsException implements Exception {
  const AdsException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// One advertising network behind a stable interface. Swapping AdMob for
/// another provider means writing one class; the app, policy and tests never
/// import a vendor SDK.
abstract interface class AdProvider {
  String get name;
  bool get isInitialized;

  /// Starts the SDK. Called only when ads are enabled, the user is eligible
  /// and consent allows it. May throw [AdsException].
  Future<void> initialize();

  /// A banner widget for [screen], or null if none is ready.
  Widget? banner(AdScreen screen);

  /// Loads and shows an app-open ad. Returns true if one was shown.
  Future<bool> showAppOpen();
}

/// The provider used today: does nothing, initialises nothing.
class NoopAdProvider implements AdProvider {
  const NoopAdProvider();
  @override
  String get name => 'none';
  @override
  bool get isInitialized => false;
  @override
  Future<void> initialize() async {}
  @override
  Widget? banner(AdScreen screen) => null;
  @override
  Future<bool> showAppOpen() async => false;
}
