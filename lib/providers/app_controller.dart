import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../l10n/app_strings.dart';
import '../models/app_settings.dart';
import '../models/subscription.dart';
import '../models/traffic_stats.dart';
import '../models/vpn_config.dart';
import '../services/catalog/goida_catalog_service.dart';
import '../services/parser/vpn_uri_parser.dart';
import '../services/ping/ping_service.dart';
import '../services/storage/local_storage_service.dart';
import '../services/updater/app_updater_service.dart';
import '../services/vpn/vpn_engine.dart';

class AppController extends ChangeNotifier {
  final LocalStorageService _storage;
  final GoidaCatalogService _catalogService;
  final VpnEngine _vpnEngine;
  final AppUpdaterService _updaterService;

  AppSettings _settings = const AppSettings();
  List<SubscriptionItem> _subscriptions = [];
  final Map<String, List<VpnConfig>> _configsBySub = {};

  String? _selectedSubId;
  String? _selectedConfigId;

  // Connection & Telemetry
  VpnConnectionState _connectionState = VpnConnectionState.disconnected;
  String? _lastError;
  DateTime? _connectedSince;
  Duration _sessionDuration = Duration.zero;
  TrafficStats _traffic = TrafficStats.zero;
  int _lifetimeUploadBase = 0;
  int _lifetimeDownloadBase = 0;
  int? _activeServerPing;
  bool _isTestingActivePing = false;
  LanShareStats _lanShareStats = LanShareStats.empty;
  String? _externalIp;
  String? _externalCountry;

  // Catalog State
  List<CatalogSubscriptionItem> _catalogItems = [];
  bool _isLoadingCatalog = false;
  String? _catalogError;
  DateTime? _catalogRepoPushedAt;

  // Subscription Sync & Batch Ping State
  final Set<String> _syncingSubIds = {};
  bool _isBatchPinging = false;
  bool _cancelBatchPing = false;
  int _pingCompleted = 0;
  int _pingTotal = 0;

  // Logs & Platform
  final List<String> _logs = [];
  bool _isAndroidTv = false;
  bool _isInitialized = false;

  // Updater State
  AppUpdateInfo? _updateInfo;
  bool _isCheckingUpdate = false;
  String _installedVersion = '1.0.0';

  Timer? _durationTimer;
  Timer? _persistTrafficTimer;
  Timer? _lanStatsTimer;
  StreamSubscription<String>? _logSub;
  StreamSubscription<TrafficSample>? _trafficSub;
  StreamSubscription<String>? _exitSub;

  AppController({
    LocalStorageService? storage,
    GoidaCatalogService? catalogService,
    VpnEngine? vpnEngine,
    AppUpdaterService? updaterService,
  })  : _storage = storage ?? LocalStorageService(),
        _catalogService = catalogService ?? GoidaCatalogService(),
        _vpnEngine = vpnEngine ?? VpnEngine(),
        _updaterService = updaterService ?? AppUpdaterService();

  // Getters
  AppSettings get settings => _settings;
  AppStrings get strings => AppStrings(_settings.isPersian);
  bool get isInitialized => _isInitialized;
  bool get isTvMode => _isAndroidTv || _settings.tvModeOverride;
  List<SubscriptionItem> get subscriptions => List.unmodifiable(_subscriptions);
  VpnConnectionState get connectionState => _connectionState;
  bool get isConnected => _connectionState == VpnConnectionState.connected;
  bool get isConnecting => _connectionState == VpnConnectionState.connecting;
  String? get lastError => _lastError;
  Duration get sessionDuration => _sessionDuration;
  TrafficStats get traffic => _traffic;
  int? get activeServerPing => _activeServerPing;
  bool get isTestingActivePing => _isTestingActivePing;
  LanShareStats get lanShareStats => _lanShareStats;
  String? get externalIp => _externalIp;
  String? get externalCountry => _externalCountry;
  List<CatalogSubscriptionItem> get catalogItems =>
      List.unmodifiable(_catalogItems);
  bool get isLoadingCatalog => _isLoadingCatalog;
  String? get catalogError => _catalogError;
  DateTime? get catalogRepoPushedAt => _catalogRepoPushedAt;
  bool get isBatchPinging => _isBatchPinging;
  int get pingCompleted => _pingCompleted;
  int get pingTotal => _pingTotal;
  List<String> get logs => List.unmodifiable(_logs);
  AppUpdateInfo? get updateInfo => _updateInfo;
  bool get isCheckingUpdate => _isCheckingUpdate;
  String get installedVersion => _installedVersion;

  bool isSyncingSub(String subId) => _syncingSubIds.contains(subId);

  List<VpnConfig> configsForSubscription(String subId) =>
      List.unmodifiable(_configsBySub[subId] ?? const []);

  SubscriptionItem? subscriptionById(String id) {
    for (final s in _subscriptions) {
      if (s.id == id) return s;
    }
    return null;
  }

  VpnConfig? get selectedConfig {
    if (_selectedConfigId == null) return _firstAvailableConfig();
    for (final list in _configsBySub.values) {
      for (final c in list) {
        if (c.id == _selectedConfigId) return c;
      }
    }
    return _firstAvailableConfig();
  }

  SubscriptionItem? get selectedSubscription {
    final cfg = selectedConfig;
    if (cfg != null) {
      final sub = subscriptionById(cfg.subscriptionId);
      if (sub != null) return sub;
    }
    if (_selectedSubId != null) return subscriptionById(_selectedSubId!);
    return _subscriptions.isNotEmpty ? _subscriptions.first : null;
  }

  VpnConfig? _firstAvailableConfig() {
    if (_selectedSubId != null) {
      final list = _configsBySub[_selectedSubId!];
      if (list != null && list.isNotEmpty) return list.first;
    }
    for (final sub in _subscriptions) {
      final list = _configsBySub[sub.id];
      if (list != null && list.isNotEmpty) return list.first;
    }
    return null;
  }

  Future<void> initialize() async {
    _settings = await _storage.loadSettings();
    _subscriptions = await _storage.loadSubscriptions();
    _selectedSubId = await _storage.loadSelectedSubId();
    _selectedConfigId = await _storage.loadSelectedConfigId();

    final lifetime = await _storage.loadLifetimeTraffic();
    _lifetimeUploadBase = lifetime.upload;
    _lifetimeDownloadBase = lifetime.download;
    _traffic = TrafficStats(
      totalUpload: _lifetimeUploadBase,
      totalDownload: _lifetimeDownloadBase,
    );

    for (final sub in _subscriptions) {
      _configsBySub[sub.id] = await _storage.loadConfigsForSubscription(sub.id);
    }

    if (!kIsWeb && Platform.isAndroid) {
      _isAndroidTv = await _vpnEngine.isAndroidTvDevice();
      if (_settings.serviceMode == ServiceMode.systemProxy) {
        _settings = _settings.copyWith(serviceMode: ServiceMode.vpn);
      }
    }

    _logSub = _vpnEngine.logStream.listen(_appendLog);
    _trafficSub = _vpnEngine.trafficStream.listen(_onTrafficSample);
    _exitSub = _vpnEngine.unexpectedExitStream.listen((reason) {
      _connectionState = VpnConnectionState.error;
      _lastError = reason;
      _stopTimers();
      notifyListeners();
    });

    _installedVersion = await _updaterService.getInstalledVersion();
    final localIp = await _vpnEngine.detectLocalLanIp();
    _lanShareStats = LanShareStats(
      localIp: localIp,
      port: _settings.lanSharePort,
    );
    _appendLog(
      'ArsinFreeNet v$_installedVersion initialized (${Platform.operatingSystem}, TV: $_isAndroidTv, LAN: $localIp)',
    );
    _isInitialized = true;
    notifyListeners();

    if (_settings.autoConnectOnStart && selectedConfig != null) {
      unawaited(connect(selectedConfig!));
    }
  }

  void _appendLog(String line) {
    _logs.add(line);
    if (_logs.length > 500) {
      _logs.removeRange(0, _logs.length - 500);
    }
    notifyListeners();
  }

  void clearLogs() {
    _logs.clear();
    notifyListeners();
  }

  void _onTrafficSample(TrafficSample sample) {
    final nextSessionUp = sample.totalUploadOverride ??
        (_traffic.sessionUpload + sample.uploadSpeed);
    final nextSessionDown = sample.totalDownloadOverride ??
        (_traffic.sessionDownload + sample.downloadSpeed);

    final downHist = List<int>.from(_traffic.downloadHistory)
      ..add(sample.downloadSpeed);
    if (downHist.length > 30) downHist.removeAt(0);

    final upHist = List<int>.from(_traffic.uploadHistory)
      ..add(sample.uploadSpeed);
    if (upHist.length > 30) upHist.removeAt(0);

    _traffic = _traffic.copyWith(
      uploadSpeed: sample.uploadSpeed,
      downloadSpeed: sample.downloadSpeed,
      sessionUpload: nextSessionUp,
      sessionDownload: nextSessionDown,
      totalUpload: _lifetimeUploadBase + nextSessionUp,
      totalDownload: _lifetimeDownloadBase + nextSessionDown,
      downloadHistory: downHist,
      uploadHistory: upHist,
    );
    notifyListeners();
  }

  // -------------------- SETTINGS --------------------

  Future<void> updateSettings(AppSettings updated) async {
    final prevLanPort = _settings.lanSharePort;
    final prevLanEnabled = _settings.enableLanShare;
    _settings = updated;
    await _storage.saveSettings(updated);
    if (prevLanPort != updated.lanSharePort) {
      _lanShareStats = _lanShareStats.copyWith(port: updated.lanSharePort);
    }
    notifyListeners();
    // If LAN Share toggled while connected, seamlessly reload tunnel
    if (isConnected &&
        selectedConfig != null &&
        (prevLanEnabled != updated.enableLanShare ||
            prevLanPort != updated.lanSharePort)) {
      await connect(selectedConfig!);
    }
  }

  Future<void> toggleLanShare(bool enabled) async {
    final localIp = await _vpnEngine.detectLocalLanIp();
    _lanShareStats = _lanShareStats.copyWith(
      localIp: localIp,
      port: _settings.lanSharePort,
    );
    await updateSettings(_settings.copyWith(enableLanShare: enabled));
  }

  Future<void> toggleLanguage() async {
    final nextLang = _settings.isPersian ? 'en' : 'fa';
    await updateSettings(_settings.copyWith(languageCode: nextLang));
  }

  Future<void> resetSettings() async {
    final keepLang = _settings.languageCode;
    await updateSettings(AppSettings(languageCode: keepLang));
  }

  Future<String> exportBackupJson() => _storage.exportBackupJson();

  // -------------------- LIVE GITHUB CATALOG --------------------

  Future<void> fetchLiveCatalog() async {
    _isLoadingCatalog = true;
    _catalogError = null;
    notifyListeners();

    try {
      final result = await _catalogService.fetchCatalog(
        owner: _settings.catalogOwner,
        repo: _settings.catalogRepo,
        branch: _settings.catalogBranch,
      );
      _catalogItems = result.items;
      _catalogRepoPushedAt = result.repoLastPushedAt;
      _appendLog(
        'Fetched ${result.items.length} live subscriptions from ${result.repoFullName}',
      );
    } catch (e) {
      _catalogError = e.toString();
      _appendLog('Catalog fetch error: $e');
    } finally {
      _isLoadingCatalog = false;
      notifyListeners();
    }
  }

  bool isCatalogItemAdded(CatalogSubscriptionItem item) {
    return _subscriptions.any((s) => s.url == item.mirrorUrl);
  }

  Future<int> addCatalogSubscriptions(
    List<CatalogSubscriptionItem> selectedItems,
  ) async {
    var addedCount = 0;
    final newlyAdded = <SubscriptionItem>[];

    for (final item in selectedItems) {
      if (isCatalogItemAdded(item)) continue;
      final sub = SubscriptionItem(
        id: 'goida_${item.index}_${DateTime.now().millisecondsSinceEpoch}',
        name: item.isSpecialWhitelistBypass
            ? 'Config #${item.index} • SNI/CIDR Bypass'
            : 'Config #${item.index} (${item.fileName})',
        url: item.mirrorUrl,
        githubSource: '',
        sourcePageUrl: item.sourceUrl,
        remoteLastUpdated: item.lastUpdatedLabel,
        catalogIndex: item.index,
        fileName: item.fileName,
      );
      _subscriptions.add(sub);
      newlyAdded.add(sub);
      addedCount++;
    }

    if (addedCount > 0) {
      await _storage.saveSubscriptions(_subscriptions);
      notifyListeners();
      // Sync newly added subscriptions concurrently (up to 3 at a time)
      for (final sub in newlyAdded) {
        await refreshSubscription(sub.id);
      }
    }
    return addedCount;
  }

  Future<SubscriptionItem?> addManualSubscription({
    required String name,
    required String input,
  }) async {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    final subId = 'custom_${DateTime.now().millisecondsSinceEpoch}';
    final isHttpUrl =
        trimmed.startsWith('http://') || trimmed.startsWith('https://');

    if (isHttpUrl) {
      final host = Uri.tryParse(trimmed)?.host ?? 'Custom URL';
      final sub = SubscriptionItem(
        id: subId,
        name: name.trim().isNotEmpty ? name.trim() : host,
        url: trimmed,
        githubSource: host,
        remoteLastUpdated: 'Custom URL',
      );
      _subscriptions.add(sub);
      await _storage.saveSubscriptions(_subscriptions);
      notifyListeners();
      await refreshSubscription(subId);
      return subscriptionById(subId);
    } else {
      // Direct pasted proxy URI(s) or Base64 config bundle
      final configs = VpnUriParser.parseSubscriptionBody(
        trimmed,
        subscriptionId: subId,
        maxConfigs: _settings.maxConfigsPerSub,
      );
      if (configs.isEmpty) {
        throw Exception('No valid VPN configs found in pasted text.');
      }
      final sub = SubscriptionItem(
        id: subId,
        name: name.trim().isNotEmpty
            ? name.trim()
            : (configs.length == 1 ? configs.first.name : 'Imported Configs'),
        url: 'local://$subId',
        githubSource: 'Local Import',
        remoteLastUpdated: 'Local',
        lastSyncedAt: DateTime.now(),
        configCount: configs.length,
        autoUpdate: false,
      );
      _subscriptions.add(sub);
      _configsBySub[subId] = configs;
      await _storage.saveSubscriptions(_subscriptions);
      await _storage.saveConfigsForSubscription(subId, configs);
      if (_selectedConfigId == null && configs.isNotEmpty) {
        await selectConfig(configs.first);
      }
      notifyListeners();
      return sub;
    }
  }

  Future<void> refreshSubscription(String subId) async {
    final idx = _subscriptions.indexWhere((s) => s.id == subId);
    if (idx < 0) return;
    final sub = _subscriptions[idx];
    if (sub.url.startsWith('local://')) return;

    _syncingSubIds.add(subId);
    notifyListeners();

    try {
      // Refresh remote timestamp if catalog item exists
      String? remoteUpdated = sub.remoteLastUpdated;
      if (sub.catalogIndex != null && _catalogItems.isNotEmpty) {
        for (final c in _catalogItems) {
          if (c.index == sub.catalogIndex) {
            remoteUpdated = c.lastUpdatedLabel;
            break;
          }
        }
      }

      final body = await _catalogService.fetchSubscriptionContent(sub.url);
      final parsed = VpnUriParser.parseSubscriptionBody(
        body,
        subscriptionId: subId,
        maxConfigs: _settings.maxConfigsPerSub,
      );

      _configsBySub[subId] = parsed;
      _subscriptions[idx] = sub.copyWith(
        configCount: parsed.length,
        lastSyncedAt: DateTime.now(),
        remoteLastUpdated: remoteUpdated,
      );

      await _storage.saveSubscriptions(_subscriptions);
      await _storage.saveConfigsForSubscription(subId, parsed);

      if (_selectedConfigId == null && parsed.isNotEmpty) {
        await selectConfig(parsed.first);
      }

      _appendLog('Synced "${sub.name}": ${parsed.length} configs loaded');
    } catch (e) {
      _appendLog('Failed to sync "${sub.name}": $e');
    } finally {
      _syncingSubIds.remove(subId);
      notifyListeners();
    }
  }

  Future<void> refreshAllSubscriptions() async {
    if (_subscriptions.any((s) => s.catalogIndex != null)) {
      await fetchLiveCatalog();
    }
    for (final sub in List<SubscriptionItem>.from(_subscriptions)) {
      await refreshSubscription(sub.id);
    }
  }

  Future<void> deleteSubscription(String subId) async {
    if (selectedConfig?.subscriptionId == subId && isConnected) {
      await disconnect();
    }
    _subscriptions.removeWhere((s) => s.id == subId);
    _configsBySub.remove(subId);
    await _storage.saveSubscriptions(_subscriptions);
    await _storage.deleteConfigsForSubscription(subId);
    if (_selectedSubId == subId) {
      _selectedSubId = _subscriptions.isNotEmpty ? _subscriptions.first.id : null;
      await _storage.saveSelectedSubId(_selectedSubId);
    }
    notifyListeners();
  }

  // -------------------- CONFIG SELECTION & PING --------------------

  Future<void> selectConfig(VpnConfig config) async {
    _selectedConfigId = config.id;
    _selectedSubId = config.subscriptionId;
    _activeServerPing = config.pingMs;
    await _storage.saveSelectedConfigId(config.id);
    await _storage.saveSelectedSubId(config.subscriptionId);
    notifyListeners();
  }

  Future<int> pingSingleConfig(VpnConfig config) async {
    final ms = await PingService.tcpPing(
      config.server,
      config.port,
      timeoutMs: _settings.pingTimeoutMs,
    );
    _updateConfigPingInMemory(config.subscriptionId, config.id, ms);
    if (_selectedConfigId == config.id) {
      _activeServerPing = ms;
    }
    notifyListeners();
    return ms;
  }

  Future<int> pingActiveServer() async {
    final cfg = selectedConfig;
    if (cfg == null) return -1;
    _isTestingActivePing = true;
    notifyListeners();

    try {
      int ms;
      if (isConnected) {
        ms = await PingService.clashApiUrlTest(
          clashApiPort: _settings.clashApiPort,
          testUrl: _settings.connectionTestUrl,
          timeoutMs: _settings.pingTimeoutMs,
        );
        if (ms < 0) {
          ms = await PingService.tcpPing(
            cfg.server,
            cfg.port,
            timeoutMs: _settings.pingTimeoutMs,
          );
        }
      } else {
        ms = await PingService.tcpPing(
          cfg.server,
          cfg.port,
          timeoutMs: _settings.pingTimeoutMs,
        );
      }
      _activeServerPing = ms;
      _updateConfigPingInMemory(cfg.subscriptionId, cfg.id, ms);
      return ms;
    } finally {
      _isTestingActivePing = false;
      notifyListeners();
    }
  }

  Future<void> pingSubscriptionConfigs(String subId) async {
    final list = _configsBySub[subId];
    if (list == null || list.isEmpty || _isBatchPinging) return;

    _isBatchPinging = true;
    _cancelBatchPing = false;
    _pingCompleted = 0;
    _pingTotal = list.length;
    notifyListeners();

    try {
      await PingService.pingAll(
        list,
        timeoutMs: _settings.pingTimeoutMs,
        concurrency: _settings.pingConcurrency,
        isCancelled: () => _cancelBatchPing,
        onResult: (configId, pingMs, completed, total) {
          _updateConfigPingInMemory(subId, configId, pingMs);
          _pingCompleted = completed;
          _pingTotal = total;
          if (completed % 5 == 0 || completed == total) {
            notifyListeners();
          }
        },
      );

      if (_settings.autoSortByPing) {
        sortConfigsByPing(subId);
      }
      await _storage.saveConfigsForSubscription(
        subId,
        _configsBySub[subId] ?? const [],
      );
    } finally {
      _isBatchPinging = false;
      notifyListeners();
    }
  }

  void cancelBatchPing() {
    _cancelBatchPing = true;
  }

  void sortConfigsByPing(String subId) {
    final list = List<VpnConfig>.from(_configsBySub[subId] ?? const []);
    list.sort((a, b) {
      final pa = a.pingMs;
      final pb = b.pingMs;
      final aValid = pa != null && pa > 0;
      final bValid = pb != null && pb > 0;
      if (aValid && bValid) return pa.compareTo(pb);
      if (aValid) return -1;
      if (bValid) return 1;
      if (pa == null && pb != null) return -1;
      if (pa != null && pb == null) return 1;
      return a.name.compareTo(b.name);
    });
    _configsBySub[subId] = list;
    notifyListeners();
  }

  Future<VpnConfig?> connectFastestInSubscription(String subId) async {
    final list = _configsBySub[subId];
    if (list == null || list.isEmpty) return null;

    final hasValidPing = list.any((c) => c.pingMs != null && c.pingMs! > 0);
    if (!hasValidPing) {
      await pingSubscriptionConfigs(subId);
    }
    sortConfigsByPing(subId);
    final refreshed = _configsBySub[subId] ?? const [];
    if (refreshed.isEmpty) return null;
    final best = refreshed.first;
    await connect(best);
    return best;
  }

  void _updateConfigPingInMemory(String subId, String configId, int pingMs) {
    final list = _configsBySub[subId];
    if (list == null) return;
    final idx = list.indexWhere((c) => c.id == configId);
    if (idx >= 0) {
      list[idx] = list[idx].copyWith(pingMs: pingMs);
    }
  }

  // -------------------- VPN CONNECTION --------------------

  Future<void> toggleConnection() async {
    if (isConnected || isConnecting) {
      await disconnect();
    } else {
      final cfg = selectedConfig;
      if (cfg == null) {
        _lastError = strings.selectFromSubs;
        notifyListeners();
        return;
      }
      await connect(cfg);
    }
  }

  Future<void> connect(VpnConfig config) async {
    await selectConfig(config);
    _lastError = null;
    _connectionState = VpnConnectionState.connecting;
    notifyListeners();

    try {
      await _vpnEngine.start(config: config, settings: _settings);
      _connectionState = VpnConnectionState.connected;
      _connectedSince = DateTime.now();
      _sessionDuration = Duration.zero;
      _traffic = TrafficStats(
        totalUpload: _lifetimeUploadBase,
        totalDownload: _lifetimeDownloadBase,
      );
      _startTimers();
      notifyListeners();
      // Auto-measure active tunnel ping & external IP right after connect
      unawaited(pingActiveServer());
      if (_settings.autoCheckIp) {
        unawaited(_refreshExternalIp());
      }
    } catch (e) {
      _connectionState = VpnConnectionState.error;
      _lastError = e.toString().replaceFirst('Exception: ', '');
      _appendLog('Connect failed: $_lastError');
      notifyListeners();
    }
  }

  Future<void> disconnect() async {
    _connectionState = VpnConnectionState.disconnecting;
    notifyListeners();

    _stopTimers();
    await _persistTrafficTotals();
    await _vpnEngine.stop();

    _connectionState = VpnConnectionState.disconnected;
    _connectedSince = null;
    _sessionDuration = Duration.zero;
    _externalIp = null;
    _externalCountry = null;
    _lanShareStats = LanShareStats(
      localIp: _lanShareStats.localIp,
      port: _settings.lanSharePort,
    );
    _traffic = TrafficStats(
      totalUpload: _lifetimeUploadBase,
      totalDownload: _lifetimeDownloadBase,
    );
    notifyListeners();
  }

  Future<void> _refreshExternalIp() async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!isConnected) return;
    final res = await _vpnEngine.checkExternalIp(mixedPort: _settings.mixedPort);
    if (res != null && isConnected) {
      _externalIp = res.ip;
      _externalCountry = res.country;
      notifyListeners();
    }
  }

  void _startTimers() {
    _stopTimers();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_connectedSince != null && isConnected) {
        _sessionDuration = DateTime.now().difference(_connectedSince!);
        notifyListeners();
      }
    });
    _persistTrafficTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      unawaited(_persistTrafficTotals());
    });
    _lanStatsTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (!isConnected || !_settings.enableLanShare) return;
      final localIp = _lanShareStats.localIp.isNotEmpty
          ? _lanShareStats.localIp
          : await _vpnEngine.detectLocalLanIp();
      final stats = await _vpnEngine.fetchLanShareStats(
        clashApiPort: _settings.clashApiPort,
        localIp: localIp,
        lanSharePort: _settings.lanSharePort,
      );
      _lanShareStats = stats;
      notifyListeners();
    });
  }

  void _stopTimers() {
    _durationTimer?.cancel();
    _durationTimer = null;
    _persistTrafficTimer?.cancel();
    _persistTrafficTimer = null;
    _lanStatsTimer?.cancel();
    _lanStatsTimer = null;
  }

  Future<void> _persistTrafficTotals() async {
    _lifetimeUploadBase = _traffic.totalUpload;
    _lifetimeDownloadBase = _traffic.totalDownload;
    await _storage.saveLifetimeTraffic(
      upload: _lifetimeUploadBase,
      download: _lifetimeDownloadBase,
    );
  }

  // -------------------- SELF-UPGRADE CHECKER --------------------

  Future<AppUpdateInfo?> checkForUpdates() async {
    _isCheckingUpdate = true;
    notifyListeners();
    try {
      _updateInfo = await _updaterService.checkForUpdate();
      _appendLog(
        'Update check: current=${_updateInfo!.currentVersion}, latest=${_updateInfo!.latestVersion}',
      );
      return _updateInfo;
    } catch (e) {
      _appendLog('Update check error: $e');
      return null;
    } finally {
      _isCheckingUpdate = false;
      notifyListeners();
    }
  }

  Future<File> downloadUpdate(
    AppUpdateInfo info, {
    required void Function(int receivedBytes, int totalBytes) onProgress,
    required bool Function() isCancelled,
  }) {
    return _updaterService.downloadUpdate(
      info,
      onProgress: onProgress,
      isCancelled: isCancelled,
    );
  }

  Future<InstallOutcome> installDownloadedUpdate(File file) async {
    if (isConnected) {
      await disconnect();
    }
    return _updaterService.installDownloadedUpdate(file);
  }

  @override
  void dispose() {
    _stopTimers();
    _logSub?.cancel();
    _trafficSub?.cancel();
    _exitSub?.cancel();
    unawaited(_vpnEngine.dispose());
    super.dispose();
  }
}
