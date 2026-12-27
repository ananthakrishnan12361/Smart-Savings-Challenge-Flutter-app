import '../domain/repositories/settings_repository.dart';
import 'ad_frequency.dart';

class SettingsAdStateStore implements AdStateStore {
  SettingsAdStateStore(this._settings);
  final SettingsRepository _settings;
  static const key = 'ads_state';

  @override
  Future<AdState> load() async {
    final j = await _settings.get<Map<String, dynamic>>(key);
    return j == null ? const AdState() : AdState.fromJson(j);
  }

  @override
  Future<void> save(AdState s) => _settings.set(key, s.toJson());
}
