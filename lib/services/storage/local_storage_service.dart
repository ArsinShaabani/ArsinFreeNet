import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/app_settings.dart';
import '../../models/subscription.dart';
import '../../models/vpn_config.dart';

class LocalStorageService {
  static const _kSettings = 'arsin_settings_v1';
  static const _kSettingsSchema = 'arsin_settings_schema_v3';
  static const _kSubscriptions = 'arsin_subscriptions_v1';
  static const _kConfigsPrefix = 'arsin_configs_v1_';
  static const _kSelectedConfigId = 'arsin_selected_config_id_v1';
  static const _kSelectedSubId = 'arsin_selected_sub_id_v1';
  static const _kLifetimeUpload = 'arsin_lifetime_upload_v1';
  static const _kLifetimeDownload = 'arsin_lifetime_download_v1';

  SharedPreferences? _prefs;

  Future<SharedPreferences> _getPrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<AppSettings> loadSettings() async {
    final prefs = await _getPrefs();
    final raw = prefs.getString(_kSettings);
    if (raw == null || raw.isEmpty) {
      await prefs.setInt(_kSettingsSchema, 3);
      return const AppSettings();
    }
    try {
      var loaded = AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      // Seamless v1.0/v1.1 -> v1.2 migration:
      // disable blocking remote rule-sets, fix Android directDns, use Apple captive URL
      final schema = prefs.getInt(_kSettingsSchema) ?? 1;
      if (schema < 3) {
        loaded = loaded.copyWith(
          enableGeoRuleSets: false,
          directDns: (loaded.directDns == 'local' || loaded.directDns == '1.1.1.1')
              ? '8.8.8.8'
              : loaded.directDns,
          connectionTestUrl: 'http://captive.apple.com/hotspot-detect.html',
          pingTimeoutMs: loaded.pingTimeoutMs < 4500 ? 5000 : loaded.pingTimeoutMs,
          maxConfigsPerSub:
              loaded.maxConfigsPerSub == 500 ? 100 : loaded.maxConfigsPerSub,
        );
        await prefs.setInt(_kSettingsSchema, 3);
        await saveSettings(loaded);
      }
      return loaded;
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await _getPrefs();
    await prefs.setString(_kSettings, jsonEncode(settings.toJson()));
  }

  Future<List<SubscriptionItem>> loadSubscriptions() async {
    final prefs = await _getPrefs();
    final raw = prefs.getString(_kSubscriptions);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(SubscriptionItem.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveSubscriptions(List<SubscriptionItem> items) async {
    final prefs = await _getPrefs();
    await prefs.setString(
      _kSubscriptions,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<VpnConfig>> loadConfigsForSubscription(String subId) async {
    final prefs = await _getPrefs();
    final raw = prefs.getString('$_kConfigsPrefix$subId');
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(VpnConfig.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveConfigsForSubscription(
    String subId,
    List<VpnConfig> configs,
  ) async {
    final prefs = await _getPrefs();
    await prefs.setString(
      '$_kConfigsPrefix$subId',
      jsonEncode(configs.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> deleteConfigsForSubscription(String subId) async {
    final prefs = await _getPrefs();
    await prefs.remove('$_kConfigsPrefix$subId');
  }

  Future<String?> loadSelectedConfigId() async {
    final prefs = await _getPrefs();
    return prefs.getString(_kSelectedConfigId);
  }

  Future<void> saveSelectedConfigId(String? id) async {
    final prefs = await _getPrefs();
    if (id == null) {
      await prefs.remove(_kSelectedConfigId);
    } else {
      await prefs.setString(_kSelectedConfigId, id);
    }
  }

  Future<String?> loadSelectedSubId() async {
    final prefs = await _getPrefs();
    return prefs.getString(_kSelectedSubId);
  }

  Future<void> saveSelectedSubId(String? id) async {
    final prefs = await _getPrefs();
    if (id == null) {
      await prefs.remove(_kSelectedSubId);
    } else {
      await prefs.setString(_kSelectedSubId, id);
    }
  }

  Future<({int upload, int download})> loadLifetimeTraffic() async {
    final prefs = await _getPrefs();
    return (
      upload: prefs.getInt(_kLifetimeUpload) ?? 0,
      download: prefs.getInt(_kLifetimeDownload) ?? 0,
    );
  }

  Future<void> saveLifetimeTraffic({
    required int upload,
    required int download,
  }) async {
    final prefs = await _getPrefs();
    await prefs.setInt(_kLifetimeUpload, upload);
    await prefs.setInt(_kLifetimeDownload, download);
  }

  Future<String> exportBackupJson() async {
    final settings = await loadSettings();
    final subs = await loadSubscriptions();
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'ArsinFreeNet',
      'schemaVersion': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': settings.toJson(),
      'subscriptions': subs.map((e) => e.toJson()).toList(),
    });
  }
}
