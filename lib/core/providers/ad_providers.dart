import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../ads/ad_manager.dart';
import '../../ads/ad_provider.dart';
import '../../ads/ad_state_store.dart';
import '../../ads/ads_config.dart';
import '../database/database_providers.dart';
import 'app_providers.dart';
import 'backup_providers.dart';

/// All flags false. See `lib/ads/ads_config.dart`.
final adsConfigProvider = Provider<AdsConfig>((_) => const AdsConfig());

final adProviderProvider = Provider<AdProvider>((_) => const NoopAdProvider());

/// Consent is unknown until a consent flow exists; unknown means no ads.
final adsConsentProvider = Provider<AdsConsent>((_) => AdsConsent.unknown);

final adManagerProvider = Provider(
  (ref) => AdManager(
    config: ref.watch(adsConfigProvider),
    provider: ref.watch(adProviderProvider),
    store: SettingsAdStateStore(ref.watch(settingsRepositoryProvider)),
    premium: () async =>
        (await ref.read(entitlementRepositoryProvider).get()).state,
    consent: () async => ref.read(adsConsentProvider),
    clock: ref.watch(clockProvider),
  ),
);

final bannerProvider = FutureProvider.family<Widget?, AdScreen>(
  (ref, screen) => ref.watch(adManagerProvider).bannerFor(screen),
);
