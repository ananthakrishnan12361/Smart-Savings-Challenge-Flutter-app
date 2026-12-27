import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../database/database_providers.dart';
import '../money/currency.dart';

/// Default currency for new challenges. Stored in the key-value settings table.
class DefaultCurrencyNotifier extends Notifier<Currency> {
  @override
  Currency build() {
    ref
        .read(settingsRepositoryProvider)
        .get<String>('currency')
        .then((code) {
          if (code != null && ref.mounted) state = Currency.fromCode(code);
        })
        .catchError((_) {});
    return Currency.inr;
  }

  Future<void> set(Currency c) async {
    state = c;
    await ref.read(settingsRepositoryProvider).set('currency', c.code);
  }
}

final defaultCurrencyProvider =
    NotifierProvider<DefaultCurrencyNotifier, Currency>(
      DefaultCurrencyNotifier.new,
    );

/// Theme mode persisted in settings.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    ref
        .read(settingsRepositoryProvider)
        .get<String>('theme_mode')
        .then((v) {
          if (v != null && ref.mounted) {
            state = ThemeMode.values.firstWhere(
              (m) => m.name == v,
              orElse: () => ThemeMode.system,
            );
          }
        })
        .catchError((_) {});
    return ThemeMode.system;
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await ref.read(settingsRepositoryProvider).set('theme_mode', mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
