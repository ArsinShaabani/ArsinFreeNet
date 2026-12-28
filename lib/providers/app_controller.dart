import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/formatters.dart';
import '../l10n/app_strings.dart';
import '../models/app_settings.dart';
import '../models/subscription.dart';
import '../models/traffic_stats.dart';
import '../models/vpn_config.dart';
import '../services/catalog/mahsa_catalog_service.dart';
import '../services/parser/vpn_uri_parser.dart';
import '../services/ping/ping_service.dart';
import '../services/ping/speed_test_service.dart';
import '../services/storage/local_storage_service.dart';
import '../services/updater/app_updater_service.dart';
import '../services/vpn/vpn_engine.dart';

class AppController extends ChangeNotifier {
  final LocalStorageService _storage;
  final MahsaCatalogService _catalogService;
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

  // Immutable lifetime baseline during an active session (only folded on disconnect!)
  int _lifetimeUploadBase = 0;
  int _lifetimeDownloadBase = 0;

  int? _activeServerPing;
  bool _isTestingActivePing = false;
  LanShareStats _lanShareStats = LanShareStats.empty;
  String? _externalIp;
  String? _externalCountry;

  // Keep-Alive Watchdog state
  int _consecutiveHealthFailures = 0;
  bool _isAutoReconnecting = false;

  // Catalog State
  List<CatalogSubscriptionItem> _catalogItems = [];
  bool _isLoadingCatalog = false;
  String? _catalogError;
  DateTime? _catalogRepoPushedAt;

  // Subscription Sync & Batch Ping / Speed Test State
  final Set<String> _syncingSubIds = {};
  bool _isBatchPinging = false;
  bool _cancelBatchPing = false;
  int _pingCompleted = 0;
  int _pingTotal = 0;

  bool _isSpeedTesting = false;
  bool _isFindingBest = false;
  bool _cancelSpeedTest = false;
  int _speedCompleted = 0;
  int _speedTotal = 0;
  String? _speedTestStatus;
  String? _speedTestingConfigId;
  bool _isIgnoringBatteryOpt = true;
  DateTime _lastAndroidNotifUpdate = DateTime.fromMillisecondsSinceEpoch(0);

  // UI Mode (Mode Selection -> Simple Mode vs Advanced Mode)
  AppUiMode _activeUiMode = AppUiMode.unselected;

  // Simple Mode Smart Top-10 Operator Engine (MCI / MTN / Custom)
  OperatorCategory? _simpleOperator;
  bool _isSimpleSearching = false;
  bool _cancelSimpleSearchFlag = false;
  double _simpleSearchProgress = 0.0;
  String _simpleSearchStage = '';
  bool _simpleNeedsSubRefresh = false;
  String? _simpleStatusNote;
  bool _isSimpleBgTesting = false;
  bool _cancelSimpleBgFlag = false;
  int _simpleBgTested = 0;
  int _simpleBgTotal = 0;
  OperatorCategory? _simpleBgOperator;
  final Map<OperatorCategory, List<VpnConfig>> _simpleTopPools = {};
  final Map<OperatorCategory, int> _simplePoolIndex = {};

  /// Optional callback invoked before process exit (e.g. destroy Windows Tray icon).
  Future<void> Function()? onBeforeProcessExit;

  // Logs & Platform
  final List<String> _logs = [];
  bool _isAndroidTv = false;
  bool _isInitialized = false;

  // Updater State
  AppUpdateInfo? _updateInfo;
  bool _isCheckingUpdate = false;
  String _installedVersion = AppConstants.appVersion;

  Timer? _durationTimer;
  Timer? _persistTrafficTimer;
  Timer? _lanStatsTimer;
  Timer? _keepAliveTimer;
  StreamSubscription<String>? _logSub;
  StreamSubscription<ExactTrafficSnapshot>? _trafficSub;
  StreamSubscription<String>? _exitSub;

  AppController({
    LocalStorageService? storage,
    MahsaCatalogService? catalogService,
    VpnEngine? vpnEngine,
    AppUpdaterService? updaterService,
  })  : _storage = storage ?? LocalStorageService(),
        _catalogService = catalogService ?? MahsaCatalogService(),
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
  bool get isSpeedTesting => _isSpeedTesting;
  bool get isFindingBest => _isFindingBest;
  bool get isAnyScanRunning => _isBatchPinging || _isSpeedTesting || _isFindingBest;
  int get speedCompleted => _speedCompleted;
  int get speedTotal => _speedTotal;
  String? get speedTestStatus => _speedTestStatus;
  String? get speedTestingConfigId => _speedTestingConfigId;
  bool get isIgnoringBatteryOptimizations => _isIgnoringBatteryOpt;
  AppUiMode get activeUiMode => _activeUiMode;
  OperatorCategory? get simpleOperator => _simpleOperator;
  bool get isSimpleSearching => _isSimpleSearching;
  double get simpleSearchProgress => _simpleSearchProgress;
  String get simpleSearchStage => _simpleSearchStage;
  bool get simpleNeedsSubRefresh => _simpleNeedsSubRefresh;
  String? get simpleStatusNote => _simpleStatusNote;
  bool get isSimpleBgTesting => _isSimpleBgTesting;
  int get simpleBgTested => _simpleBgTested;
  int get simpleBgTotal => _simpleBgTotal;
  OperatorCategory? get simpleBgOperator => _simpleBgOperator;
  List<VpnConfig> simplePoolFor(OperatorCategory op) =>
      List.unmodifiable(_simpleTopPools[op] ?? const []);
  int simpleCurrentIndexFor(OperatorCategory op) => _simplePoolIndex[op] ?? 0;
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

    // Cleanly migrate legacy goida-vpn-configs users to MahsaFreeConfig (MCI & MTN)
    var settingsMigrated = false;
    if (_settings.catalogOwner.toLowerCase() == 'aneek0' ||
        _settings.catalogRepo.toLowerCase() == 'goida-vpn-configs') {
      _settings = _settings.copyWith(
        catalogOwner: AppConstants.defaultCatalogOwner,
        catalogRepo: AppConstants.defaultCatalogRepo,
        catalogBranch: AppConstants.defaultCatalogBranch,
      );
      settingsMigrated = true;
    }
    if (settingsMigrated) {
      await _storage.saveSettings(_settings);
    }

    final legacySubs = _subscriptions
        .where(
          (s) =>
              s.id.startsWith('goida_') ||
              s.url.toLowerCase().contains('goida-vpn-configs'),
        )
        .toList();
    if (legacySubs.isNotEmpty) {
      for (final old in legacySubs) {
        await _storage.deleteConfigsForSubscription(old.id);
      }
      _subscriptions.removeWhere(
        (s) =>
            s.id.startsWith('goida_') ||
            s.url.toLowerCase().contains('goida-vpn-configs'),
      );
      await _storage.saveSubscriptions(_subscriptions);
      if (_selectedSubId != null &&
          !_subscriptions.any((s) => s.id == _selectedSubId)) {
        _selectedSubId =
            _subscriptions.isNotEmpty ? _subscriptions.first.id : null;
        _selectedConfigId = null;
        await _storage.saveSelectedSubId(_selectedSubId);
        await _storage.saveSelectedConfigId(null);
      }
    }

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
      _isIgnoringBatteryOpt = await _vpnEngine.isIgnoringBatteryOptimizations();
      if (_settings.serviceMode == ServiceMode.systemProxy) {
        _settings = _settings.copyWith(serviceMode: ServiceMode.vpn);
      }
    }

    if (!kIsWeb && Platform.isWindows) {
      // Recover cleanly if a previous crash/reboot left proxy or sing-box.exe behind
      await _vpnEngine.forceCleanupWindows();
    }

    if (_settings.rememberModeOnStart &&
        _settings.uiMode != AppUiMode.unselected) {
      _activeUiMode = _settings.uiMode;
    } else {
      _activeUiMode = AppUiMode.unselected;
    }

    _logSub = _vpnEngine.logStream.listen(_appendLog);
    _trafficSub = _vpnEngine.trafficStream.listen(_onTrafficSnapshot);
    _exitSub = _vpnEngine.unexpectedExitStream.listen((reason) {
      _appendLog('Unexpected core exit: $reason — triggering auto-reconnect');
      unawaited(_handleKeepAliveReconnect());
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

  void _onTrafficSnapshot(ExactTrafficSnapshot snap) {
    final downHist = List<int>.from(_traffic.downloadHistory)
      ..add(snap.downloadSpeedBps);
    if (downHist.length > 30) downHist.removeAt(0);

    final upHist = List<int>.from(_traffic.uploadHistory)
      ..add(snap.uploadSpeedBps);
    if (upHist.length > 30) upHist.removeAt(0);

    // Exact, bug-free totals: immutable base + exact session cumulative bytes
    _traffic = _traffic.copyWith(
      uploadSpeed: snap.uploadSpeedBps,
      downloadSpeed: snap.downloadSpeedBps,
      sessionUpload: snap.sessionUploadBytes,
      sessionDownload: snap.sessionDownloadBytes,
      totalUpload: _lifetimeUploadBase + snap.sessionUploadBytes,
      totalDownload: _lifetimeDownloadBase + snap.sessionDownloadBytes,
      downloadHistory: downHist,
      uploadHistory: upHist,
    );
    if (!kIsWeb && Platform.isAndroid && isConnected) {
      final now = DateTime.now();
      if (now.difference(_lastAndroidNotifUpdate) >= const Duration(seconds: 2)) {
        _lastAndroidNotifUpdate = now;
        final text =
            '↓ ${Formatters.formatSpeed(snap.downloadSpeedBps)}  ↑ ${Formatters.formatSpeed(snap.uploadSpeedBps)}';
        unawaited(_vpnEngine.updateAndroidNotificationSpeed(text));
      }
    }
    notifyListeners();
  }

  Future<void> resetTrafficStats() async {
    _lifetimeUploadBase = 0;
    _lifetimeDownloadBase = 0;
    await _storage.saveLifetimeTraffic(upload: 0, download: 0);
    _traffic = _traffic.copyWith(
      totalUpload: _traffic.sessionUpload,
      totalDownload: _traffic.sessionDownload,
    );
    notifyListeners();
  }

  // -------------------- SETTINGS --------------------

  Future<void> updateSettings(AppSettings updated) async {
    final prevLanPort = _settings.lanSharePort;
    final prevLanEnabled = _settings.enableLanShare;
    final prevStartOnLogin = _settings.startOnLogin;
    _settings = updated;
    await _storage.saveSettings(updated);
    if (prevLanPort != updated.lanSharePort) {
      _lanShareStats = _lanShareStats.copyWith(port: updated.lanSharePort);
    }
    if (!kIsWeb &&
        Platform.isWindows &&
        prevStartOnLogin != updated.startOnLogin) {
      await _vpnEngine.setWindowsStartOnLogin(updated.startOnLogin);
    }
    notifyListeners();
    if (isConnected &&
        selectedConfig != null &&
        (prevLanEnabled != updated.enableLanShare ||
            prevLanPort != updated.lanSharePort)) {
      await connect(selectedConfig!);
    }
  }

  Future<void> chooseUiMode(
    AppUiMode mode, {
    bool? remember,
  }) async {
    _activeUiMode = mode;
    final nextRemember = remember ?? _settings.rememberModeOnStart;
    await updateSettings(
      _settings.copyWith(
        uiMode: mode,
        rememberModeOnStart: nextRemember,
      ),
    );
  }

  void openModeSelection() {
    _activeUiMode = AppUiMode.unselected;
    notifyListeners();
  }

  void selectSimpleOperator(OperatorCategory? op) {
    if (_simpleOperator != op) {
      cancelSimpleBgTest();
    }
    _simpleOperator = op;
    _simpleNeedsSubRefresh = false;
    _simpleStatusNote = null;
    notifyListeners();
  }

  void cancelSimpleBgTest() {
    _cancelSimpleBgFlag = true;
    if (_isSimpleBgTesting) {
      _isSimpleBgTesting = false;
      unawaited(_vpnEngine.stopPingTestCore());
      notifyListeners();
    }
  }

  void cancelSimpleSearch() {
    _cancelSimpleSearchFlag = true;
    _cancelSimpleBgFlag = true;
    _cancelBatchPing = true;
    _cancelSpeedTest = true;
  }

  /// Simple Mode Smart Operator Flow (identical full automation for MTN Irancell & MCI Hamrah-e Aval):
  /// 1) Fetches ALL subscriptions under the chosen operator (`mtn` or `mci`).
  /// 2) Pings ALL configs and keeps only reachable ones (`pingMs > 0`), sorted fastest first.
  /// 3) Speed-tests candidates and IMMEDIATELY connects on the VERY FIRST working config!
  /// 4) Once connected & live-verified, seamlessly continues speed-testing the remaining
  ///    pinged configs IN THE BACKGROUND (bound directly to the physical NIC on Windows and
  ///    bypassed via `addDisallowedApplication` on Android so the active VPN NEVER distorts
  ///    the background speed tests!) until up to 10 verified top configs are ready!
  Future<void> startSimpleOperatorFlow(
    OperatorCategory operator, {
    bool forceRefresh = false,
  }) async {
    if (operator == OperatorCategory.custom || _isSimpleSearching) return;

    cancelSimpleBgTest();

    final isFa = _settings.isPersian;
    final opName = operator == OperatorCategory.mtn
        ? (isFa ? 'ایرانسل' : 'Irancell')
        : (isFa ? 'همراه اول' : 'Hamrah-e Aval');

    _simpleOperator = operator;
    _isSimpleSearching = true;
    _cancelSimpleSearchFlag = false;
    _cancelSimpleBgFlag = false;
    _cancelBatchPing = false;
    _cancelSpeedTest = false;
    _simpleNeedsSubRefresh = false;
    _simpleStatusNote = null;
    _lastError = null;
    _simpleSearchProgress = 0.05;
    _simpleSearchStage = isFa
        ? 'در حال دریافت ساب‌های رایگان $opName...'
        : 'Fetching free $opName subscriptions...';
    notifyListeners();

    try {
      // Disconnect any active tunnel before scanning so initial pings/speeds measure direct ISP
      if (isConnected || isConnecting) {
        await disconnect();
      }

      // Capture physical network adapter BEFORE opening VPN tunnel so background tests
      // bypass Windows TUN (`arsin-tun0`) cleanly and never get distorted by the active VPN!
      final physBinding = await _vpnEngine.detectPhysicalNetworkBinding();

      // Phase 1: Fetch all operator subscription files
      final catalog = await _catalogService.fetchCatalog(
        owner: _settings.catalogOwner,
        repo: _settings.catalogRepo,
        branch: _settings.catalogBranch,
      );
      _catalogItems = catalog.items;
      _catalogRepoPushedAt = catalog.latestPushedAt;

      final opCatalogItems = catalog.items
          .where((e) => e.operatorCategory == operator)
          .toList();

      if (opCatalogItems.isEmpty) {
        _simpleNeedsSubRefresh = true;
        _simpleStatusNote = isFa
            ? 'لیست ساب‌های $opName در دسترس نبود. لطفاً دوباره بروزرسانی کنید.'
            : 'Could not load $opName subscriptions. Please refresh.';
        return;
      }

      final allOperatorConfigs = <VpnConfig>[];
      final seenUris = <String>{};
      final subId = 'simple_${operator.name}';

      for (var i = 0; i < opCatalogItems.length; i++) {
        if (_cancelSimpleSearchFlag) return;
        final item = opCatalogItems[i];
        _simpleSearchProgress = 0.06 + (0.14 * ((i + 1) / opCatalogItems.length));
        _simpleSearchStage = isFa
            ? 'دریافت اشتراک ${Formatters.toPersianDigits('${i + 1}')} از ${Formatters.toPersianDigits('${opCatalogItems.length}')} ($opName)...'
            : 'Loading sub ${i + 1}/${opCatalogItems.length} ($opName)...';
        notifyListeners();

        try {
          final body = await _catalogService.fetchSubscriptionContent(item.mirrorUrl);
          final parsed = VpnUriParser.parseSubscriptionBody(
            body,
            subscriptionId: subId,
            maxConfigs: 100,
          );
          for (final cfg in parsed) {
            if (seenUris.add(cfg.rawUri)) {
              allOperatorConfigs.add(cfg);
            }
          }
        } catch (_) {}
      }

      if (_cancelSimpleSearchFlag) return;
      if (allOperatorConfigs.isEmpty) {
        _simpleNeedsSubRefresh = true;
        _simpleStatusNote = isFa
            ? 'کانفیگی برای $opName دریافت نشد. لطفاً ساب‌های $opName را بروزرسانی کنید.'
            : 'No configs found for $opName. Please refresh subscriptions.';
        return;
      }

      // Phase 2: Real sing-box URL-test Ping across ALL operator configs
      _simpleSearchProgress = 0.22;
      _simpleSearchStage = isFa
          ? 'تست پینگ ${Formatters.toPersianDigits('${allOperatorConfigs.length}')} کانفیگ $opName...'
          : 'Pinging ${allOperatorConfigs.length} $opName configs...';
      notifyListeners();

      final pingMap = await PingService.pingAllReal(
        configs: allOperatorConfigs,
        settings: _settings,
        engine: _vpnEngine,
        isCancelled: () => _cancelSimpleSearchFlag,
        onResult: (_, __, completed, total) {
          _simpleSearchProgress = 0.22 + (0.36 * (completed / total));
          if (completed % 4 == 0 || completed == total) {
            _simpleSearchStage = isFa
                ? 'تست پینگ $opName (${Formatters.toPersianDigits('$completed')}/${Formatters.toPersianDigits('$total')})...'
                : 'Pinging $opName ($completed/$total)...';
            notifyListeners();
          }
        },
      );

      if (_cancelSimpleSearchFlag) return;

      // Keep ONLY configs that returned a real valid ping (> 0ms), sorted fastest first!
      final pingedConfigs = <VpnConfig>[];
      for (final cfg in allOperatorConfigs) {
        final ms = pingMap[cfg.id] ?? -1;
        if (ms > 0) {
          pingedConfigs.add(cfg.copyWith(pingMs: ms));
        }
      }
      pingedConfigs.sort((a, b) => (a.pingMs ?? 99999).compareTo(b.pingMs ?? 99999));

      if (pingedConfigs.isEmpty) {
        _simpleTopPools[operator] = const [];
        _simplePoolIndex[operator] = 0;
        _simpleNeedsSubRefresh = true;
        _simpleStatusNote = isFa
            ? 'هیچ کانفیگ پینگ‌دهنده‌ای برای $opName پیدا نشد. لطفاً ساب‌های $opName را بروزرسانی کنید.'
            : 'No responsive $opName configs found. Please refresh $opName subscriptions.';
        return;
      }

      // Phase 3: Instant First-Hit Speed Test!
      // Stop blocking the moment the FIRST good working config is found, connect immediately,
      // and continue testing the remaining configs in the background (up to 10 total)!
      var scanCursor = 0;
      VpnConfig? connectedWinner;

      while (scanCursor < pingedConfigs.length && !_cancelSimpleSearchFlag) {
        final remainingSlice = pingedConfigs.sublist(scanCursor);
        VpnConfig? firstWorking;
        var testedInSlice = 0;

        _simpleSearchProgress =
            0.58 + (0.28 * (scanCursor / pingedConfigs.length));
        _simpleSearchStage = isFa
            ? 'یافتن اولین کانفیگ پرسرعت $opName...'
            : 'Finding first fast working $opName server...';
        notifyListeners();

        await SpeedTestService.testBatch(
          configs: remainingSlice,
          settings: _settings,
          engine: _vpnEngine,
          bindInterface: physBinding?.interfaceName,
          bindIpv4: physBinding?.ipv4,
          isCancelled: () => _cancelSimpleSearchFlag || firstWorking != null,
          onResult: (res, cfg, completed, total) {
            testedInSlice = completed;
            if (res.isWorking && firstWorking == null) {
              firstWorking = cfg.copyWith(
                downloadMbps: res.downloadMbps,
                uploadMbps: res.uploadMbps,
                isVerifiedWorking: true,
              );
            }
            final overallDone = scanCursor + completed;
            _simpleSearchProgress =
                0.58 + (0.28 * (overallDone / pingedConfigs.length));
            _simpleSearchStage = isFa
                ? 'تست سرعت برای اتصال فوری $opName (${Formatters.toPersianDigits('$overallDone')}/${Formatters.toPersianDigits('${pingedConfigs.length}')})...'
                : 'Speed-testing for instant connect ($overallDone/${pingedConfigs.length})...';
            notifyListeners();
          },
        );

        scanCursor += testedInSlice > 0 ? testedInSlice : remainingSlice.length;
        if (_cancelSimpleSearchFlag || firstWorking == null) break;

        // Immediately connect to this 1st good config and verify live health!
        final candidate = firstWorking!;
        _simpleTopPools[operator] = [candidate];
        _simplePoolIndex[operator] = 0;
        _configsBySub[subId] = [candidate];
        _simpleSearchProgress = 0.92;
        _simpleSearchStage = isFa
            ? 'اتصال فوری به اولین سرور سالم $opName...'
            : 'Connecting immediately to first working $opName server...';
        notifyListeners();

        await connect(candidate);
        if (isConnected) {
          final liveMs = await PingService.clashApiUrlTest(
            clashApiPort: _settings.clashApiPort,
            testUrl: _settings.connectionTestUrl,
            timeoutMs: 4500,
            warmSample: false,
          );
          if (liveMs > 0) {
            _activeServerPing = liveMs;
            connectedWinner = candidate.copyWith(pingMs: liveMs);
            _simpleTopPools[operator] = [connectedWinner];
            _configsBySub[subId] = [connectedWinner];
            _simpleNeedsSubRefresh = false;
            _simpleStatusNote = isFa
                ? 'متصل شد! در حال تکمیل ۱۰ سرور برتر $opName در پس‌زمینه...'
                : 'Connected! Completing top 10 $opName servers in background...';
            break;
          }
          // Live check failed -> disconnect and keep scanning remaining pinged configs
          await disconnect();
        }
      }

      if (_cancelSimpleSearchFlag) return;

      if (connectedWinner == null) {
        _simpleTopPools[operator] = const [];
        _simplePoolIndex[operator] = 0;
        _simpleNeedsSubRefresh = true;
        _simpleStatusNote = isFa
            ? 'هیچ کانفیگ سالمی با اینترنت فعال برای $opName پیدا نشد. لطفاً روی «بروزرسانی ساب‌های $opName» کلیک کنید.'
            : 'No working $opName server with real throughput found. Please tap Refresh $opName Subscriptions.';
        return;
      }

      // Phase 4: User is ALREADY CONNECTED! Continue testing remaining configs in background
      // cleanly isolated on the physical NIC (bypassing the active VPN tunnel)!
      final remainingForBg = scanCursor < pingedConfigs.length
          ? pingedConfigs.sublist(scanCursor)
          : const <VpnConfig>[];
      if (remainingForBg.isNotEmpty) {
        unawaited(
          _continueSimpleBgSpeedTest(
            operator: operator,
            subId: subId,
            remainingConfigs: remainingForBg,
            bindInterface: physBinding?.interfaceName,
            bindIpv4: physBinding?.ipv4,
          ),
        );
      } else {
        _simpleStatusNote = isFa
            ? 'متصل به بهترین سرور $opName'
            : 'Connected to best $opName server';
      }
    } catch (e) {
      _simpleNeedsSubRefresh = true;
      _simpleStatusNote = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isSimpleSearching = false;
      notifyListeners();
    }
  }

  /// Runs isolated background Download & Upload speed tests on remaining pinged configs
  /// while the user stays connected to Server #1, stopping as soon as the pool reaches 10!
  /// Uses direct physical NIC binding on Windows (`bind_interface` + `inet4_bind_address`)
  /// and `addDisallowedApplication` on Android so the active VPN tunnel NEVER affects results!
  Future<void> _continueSimpleBgSpeedTest({
    required OperatorCategory operator,
    required String subId,
    required List<VpnConfig> remainingConfigs,
    String? bindInterface,
    String? bindIpv4,
  }) async {
    const targetTopCount = 10;
    final isFa = _settings.isPersian;
    final opName = operator == OperatorCategory.mtn
        ? (isFa ? 'ایرانسل' : 'Irancell')
        : (isFa ? 'همراه اول' : 'Hamrah-e Aval');

    _isSimpleBgTesting = true;
    _cancelSimpleBgFlag = false;
    _simpleBgOperator = operator;
    _simpleBgTested = 0;
    _simpleBgTotal = remainingConfigs.length;
    notifyListeners();

    try {
      await SpeedTestService.testBatch(
        configs: remainingConfigs,
        settings: _settings,
        engine: _vpnEngine,
        bindInterface: bindInterface,
        bindIpv4: bindIpv4,
        isCancelled: () =>
            _cancelSimpleBgFlag ||
            _simpleOperator != operator ||
            (_simpleTopPools[operator]?.length ?? 0) >= targetTopCount,
        onResult: (res, cfg, completed, total) {
          _simpleBgTested = completed;
          _simpleBgTotal = total;

          if (res.isWorking) {
            final currentPool =
                List<VpnConfig>.from(_simpleTopPools[operator] ?? const []);
            final activeIdx = _simplePoolIndex[operator] ?? 0;
            final activeId = (activeIdx >= 0 && activeIdx < currentPool.length)
                ? currentPool[activeIdx].id
                : selectedConfig?.id;

            final enriched = cfg.copyWith(
              downloadMbps: res.downloadMbps,
              uploadMbps: res.uploadMbps,
              isVerifiedWorking: true,
            );
            if (!currentPool.any((e) => e.rawUri == enriched.rawUri)) {
              currentPool.add(enriched);
              // Keep the currently connected server pinned at its current slot, and
              // sort all backup servers after it by highest real throughput!
              if (currentPool.length > 1) {
                final pinned = currentPool.firstWhere(
                  (e) => e.id == activeId,
                  orElse: () => currentPool.first,
                );
                final backups = currentPool
                    .where((e) => e.id != pinned.id)
                    .toList()
                  ..sort((a, b) {
                    final aScore =
                        (a.downloadMbps ?? 0) * 0.75 + (a.uploadMbps ?? 0) * 0.25;
                    final bScore =
                        (b.downloadMbps ?? 0) * 0.75 + (b.uploadMbps ?? 0) * 0.25;
                    final cmp = bScore.compareTo(aScore);
                    if (cmp != 0) return cmp;
                    return (a.pingMs ?? 99999).compareTo(b.pingMs ?? 99999);
                  });
                final updatedPool = [pinned, ...backups].take(targetTopCount).toList();
                _simpleTopPools[operator] = updatedPool;
                _simplePoolIndex[operator] = 0;
                _configsBySub[subId] = updatedPool;
              }
            }
          }
          notifyListeners();
        },
      );

      final finalCount = _simpleTopPools[operator]?.length ?? 0;
      if (!_cancelSimpleBgFlag && _simpleOperator == operator && finalCount > 0) {
        _simpleStatusNote = isFa
            ? '${Formatters.toPersianDigits('$finalCount')} سرور برتر $opName آماده تعویض فوری'
            : '$finalCount verified top $opName servers ready';
      }
    } catch (_) {
      // Never disturb active user VPN session if background scan hits an error
    } finally {
      _isSimpleBgTesting = false;
      _simpleBgOperator = null;
      notifyListeners();
    }
  }

  /// Attempts to connect sequentially from [startIndex] through the end of the
  /// operator's verified Top-10 pool. If a server fails or fails live health check,
  /// automatically moves to the next server; if all fail, prompts sub refresh!
  Future<bool> _connectSimplePoolFromIndex(
    OperatorCategory operator, {
    required int startIndex,
  }) async {
    final pool = _simpleTopPools[operator] ?? const [];
    final isFa = _settings.isPersian;
    final opName = operator == OperatorCategory.mtn
        ? (isFa ? 'ایرانسل' : 'Irancell')
        : (isFa ? 'همراه اول' : 'Hamrah-e Aval');

    if (pool.isEmpty || startIndex >= pool.length) {
      _simpleNeedsSubRefresh = true;
      _simpleStatusNote = isFa
          ? 'هیچ سرور سالمی در لیست باقی نماند. لطفاً روی «بروزرسانی ساب‌های $opName» کلیک کنید.'
          : 'No working servers left in list. Please tap Refresh $opName Subscriptions.';
      notifyListeners();
      return false;
    }

    for (var i = startIndex; i < pool.length; i++) {
      if (_cancelSimpleSearchFlag) return false;

      final candidate = pool[i];
      _simplePoolIndex[operator] = i;
      _simpleSearchProgress = 0.88 + (0.12 * ((i + 1) / pool.length));
      _simpleSearchStage = isFa
          ? 'اتصال و بررسی سلامت سرور ${Formatters.toPersianDigits('${i + 1}')} از ${Formatters.toPersianDigits('${pool.length}')} ($opName)...'
          : 'Connecting & verifying server ${i + 1}/${pool.length} ($opName)...';
      _simpleStatusNote = _simpleSearchStage;
      notifyListeners();

      await connect(candidate);

      if (isConnected) {
        // Verify live tunnel actually answers HTTP through sing-box
        final liveMs = await PingService.clashApiUrlTest(
          clashApiPort: _settings.clashApiPort,
          testUrl: _settings.connectionTestUrl,
          timeoutMs: 4500,
          warmSample: false,
        );
        if (liveMs > 0) {
          _activeServerPing = liveMs;
          _simpleNeedsSubRefresh = false;
          _simpleStatusNote = isFa
              ? 'متصل به سرور برتر ${Formatters.toPersianDigits('${i + 1}')} از ${Formatters.toPersianDigits('${pool.length}')} ($opName)'
              : 'Connected to Top Server #${i + 1}/${pool.length} ($opName)';
          notifyListeners();
          return true;
        }
        _appendLog(
          'SimpleMode: Top #${i + 1} (${candidate.name}) connected but failed live check — trying next',
        );
        await disconnect();
      }
    }

    // Reached end of Top-10 list (or fewer) with zero working servers -> ask user to refresh!
    _simpleNeedsSubRefresh = true;
    _simpleStatusNote = isFa
        ? 'تمامی سرورهای برتر $opName بررسی شدند اما اتصال پایدار برقرار نشد. لطفاً روی «بروزرسانی ساب‌های $opName» کلیک کنید.'
        : 'Checked all top $opName servers with no working connection. Please tap Refresh $opName Subscriptions.';
    notifyListeners();
    return false;
  }

  /// User-initiated "تغییر سرور / Change Server" in Simple Mode:
  /// Automatically switches to the next best verified server in the Top-10 pool
  /// (or next server in Personal Subscription if custom mode is active).
  Future<void> switchSimpleToNextServer() async {
    if (_isSimpleSearching) return;
    final op = _simpleOperator;

    if (op == OperatorCategory.mci || op == OperatorCategory.mtn) {
      final pool = _simpleTopPools[op!] ?? const [];
      if (pool.isEmpty) {
        await startSimpleOperatorFlow(op, forceRefresh: true);
        return;
      }
      final current = _simplePoolIndex[op] ?? 0;
      final nextIdx = current + 1;

      _isSimpleSearching = true;
      _cancelSimpleSearchFlag = false;
      _simpleNeedsSubRefresh = false;
      notifyListeners();
      try {
        if (nextIdx < pool.length) {
          await _connectSimplePoolFromIndex(op, startIndex: nextIdx);
        } else {
          // Wrap once to #1 if user cycled past #10 manually, or prompt refresh if none work
          await _connectSimplePoolFromIndex(op, startIndex: 0);
        }
      } finally {
        _isSimpleSearching = false;
        notifyListeners();
      }
      return;
    }

    // Personal Subscription (Custom) Change Server
    final customSubs = _subscriptions
        .where((s) => s.operatorCategory == OperatorCategory.custom)
        .toList();
    if (customSubs.isEmpty) return;
    final allCustom = <VpnConfig>[];
    for (final s in customSubs) {
      allCustom.addAll(_configsBySub[s.id] ?? const []);
    }
    if (allCustom.isEmpty) return;
    final currId = selectedConfig?.id;
    final idx = allCustom.indexWhere((c) => c.id == currId);
    final next = allCustom[(idx + 1) % allCustom.length];
    await connect(next);
  }

  /// Guaranteed clean teardown before exit or update:
  /// stops scans, disconnects VPN, restores Windows Internet Proxy, kills sing-box.exe!
  Future<void> shutdownCleanly() async {
    cancelSimpleSearch();
    cancelSpeedTest();
    cancelBatchPing();
    _stopTimers();

    if (isConnected || isConnecting) {
      try {
        await disconnect();
      } catch (_) {}
    } else {
      try {
        await _vpnEngine.stop();
      } catch (_) {}
    }

    try {
      await _vpnEngine.stopPingTestCore();
    } catch (_) {}

    if (!kIsWeb && Platform.isWindows) {
      await _vpnEngine.forceCleanupWindows();
    }
  }

  Future<void> requestAndroidBatteryExemption() async {
    if (kIsWeb || !Platform.isAndroid) return;
    await _vpnEngine.requestIgnoreBatteryOptimizations();
    await Future<void>.delayed(const Duration(milliseconds: 600));
    _isIgnoringBatteryOpt = await _vpnEngine.isIgnoringBatteryOptimizations();
    notifyListeners();
  }

  Future<void> moveAndroidToBackground() async {
    if (kIsWeb || !Platform.isAndroid) return;
    await _vpnEngine.moveAndroidToBackground();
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
      _catalogRepoPushedAt = result.latestPushedAt;
      _appendLog(
        'Fetched ${result.mciItems.length} MCI + ${result.mtnItems.length} MTN subscriptions',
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
      final opTag = item.operatorCategory.name;
      final sub = SubscriptionItem(
        id: 'mahsa_${opTag}_${item.index}_${DateTime.now().millisecondsSinceEpoch}',
        name: item.displayConfigTitle(isPersian: _settings.isPersian),
        url: item.mirrorUrl,
        operatorCategory: item.operatorCategory,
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
        githubSource: '',
        remoteLastUpdated: 'Custom URL',
      );
      _subscriptions.add(sub);
      await _storage.saveSubscriptions(_subscriptions);
      notifyListeners();
      await refreshSubscription(subId);
      return subscriptionById(subId);
    } else {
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
        githubSource: '',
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
      String? remoteUpdated = sub.remoteLastUpdated;
      if (_catalogItems.isNotEmpty) {
        for (final c in _catalogItems) {
          if (c.mirrorUrl == sub.url ||
              (c.operatorCategory == sub.operatorCategory &&
                  c.index == sub.catalogIndex)) {
            if (c.lastUpdatedLabel.isNotEmpty) {
              remoteUpdated = c.lastUpdatedLabel;
            }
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
      _selectedSubId =
          _subscriptions.isNotEmpty ? _subscriptions.first.id : null;
      await _storage.saveSelectedSubId(_selectedSubId);
    }
    notifyListeners();
  }

  // -------------------- REAL END-TO-END PING --------------------

  Future<void> selectConfig(VpnConfig config) async {
    _selectedConfigId = config.id;
    _selectedSubId = config.subscriptionId;
    _activeServerPing = config.pingMs;
    await _storage.saveSelectedConfigId(config.id);
    await _storage.saveSelectedSubId(config.subscriptionId);
    notifyListeners();
  }

  Future<int> pingSingleConfig(VpnConfig config) async {
    int ms;
    if (isConnected && selectedConfig?.id == config.id) {
      ms = await PingService.clashApiUrlTest(
        clashApiPort: _settings.clashApiPort,
        testUrl: _settings.connectionTestUrl,
        timeoutMs: _settings.pingTimeoutMs,
        warmSample: true,
      );
    } else {
      final results = await PingService.pingAllReal(
        configs: [config],
        settings: _settings,
        engine: _vpnEngine,
        warmSample: true,
      );
      ms = results[config.id] ?? -1;
    }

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
      final ms = await pingSingleConfig(cfg);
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
      await PingService.pingAllReal(
        configs: list,
        settings: _settings,
        engine: _vpnEngine,
        isCancelled: () => _cancelBatchPing,
        onResult: (configId, pingMs, completed, total) {
          _updateConfigPingInMemory(subId, configId, pingMs);
          _pingCompleted = completed;
          _pingTotal = total;
          if (completed % 3 == 0 || completed == total) {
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

  /// Connects to the fastest server from the active subscription (or across all
  /// subscriptions if none is active). Directly usable from Home & Windows Tray!
  Future<VpnConfig?> connectFastestGlobal() async {
    final activeSub = selectedSubscription;
    if (activeSub != null &&
        (_configsBySub[activeSub.id]?.isNotEmpty ?? false)) {
      return connectFastestInSubscription(activeSub.id);
    }
    for (final sub in _subscriptions) {
      final list = _configsBySub[sub.id];
      if (list != null && list.isNotEmpty) {
        return connectFastestInSubscription(sub.id);
      }
    }
    _lastError = strings.selectFromSubs;
    notifyListeners();
    return null;
  }

  // -------------------- REAL DOWNLOAD & UPLOAD SPEED TEST --------------------

  void cancelSpeedTest() {
    _cancelSpeedTest = true;
    _cancelBatchPing = true;
  }

  Future<ConfigSpeedResult?> speedTestSingleConfig(VpnConfig config) async {
    if (_isSpeedTesting || _isFindingBest) return null;
    _isSpeedTesting = true;
    _cancelSpeedTest = false;
    _speedCompleted = 0;
    _speedTotal = 1;
    _speedTestingConfigId = config.id;
    _speedTestStatus = config.name;
    notifyListeners();

    try {
      ConfigSpeedResult result;
      if (isConnected && selectedConfig?.id == config.id) {
        result = await SpeedTestService.measureThroughProxy(
          configId: config.id,
          proxyPort: _settings.mixedPort,
        );
      } else {
        final batch = await SpeedTestService.testBatch(
          configs: [config],
          settings: _settings,
          engine: _vpnEngine,
          isCancelled: () => _cancelSpeedTest,
        );
        result = batch[config.id] ??
            ConfigSpeedResult(
              configId: config.id,
              downloadMbps: -1,
              uploadMbps: -1,
              isWorking: false,
            );
      }

      _updateConfigSpeedInMemory(
        config.subscriptionId,
        config.id,
        downloadMbps: result.downloadMbps,
        uploadMbps: result.uploadMbps,
        isWorking: result.isWorking,
      );
      await _storage.saveConfigsForSubscription(
        config.subscriptionId,
        _configsBySub[config.subscriptionId] ?? const [],
      );
      _appendLog(
        'SpeedTest "${config.name}": ↓ ${result.downloadMbps} Mbps | ↑ ${result.uploadMbps} Mbps (${result.isWorking ? "OK" : "FAIL"})',
      );
      return result;
    } finally {
      _isSpeedTesting = false;
      _speedTestingConfigId = null;
      _speedTestStatus = null;
      notifyListeners();
    }
  }

  Future<ConfigSpeedResult?> speedTestActiveServer() async {
    final cfg = selectedConfig;
    if (cfg == null) return null;
    return speedTestSingleConfig(cfg);
  }

  /// Runs real Download & Upload speed tests for configs in [subId] matching [filter]:
  /// All configs, Good Ping (<=600ms), or All Pinged (>0ms).
  Future<int> speedTestSubscriptionConfigs(
    String subId,
    SpeedTestFilter filter,
  ) async {
    final list = _configsBySub[subId];
    if (list == null || list.isEmpty || isAnyScanRunning) return 0;

    final targets = SpeedTestService.filterConfigs(list, filter);
    if (targets.isEmpty) return 0;

    _isSpeedTesting = true;
    _cancelSpeedTest = false;
    _speedCompleted = 0;
    _speedTotal = targets.length;
    _speedTestStatus = strings.testingSpeed;
    notifyListeners();

    var workingCount = 0;
    try {
      await SpeedTestService.testBatch(
        configs: targets,
        settings: _settings,
        engine: _vpnEngine,
        isCancelled: () => _cancelSpeedTest,
        onResult: (res, cfg, completed, total) {
          if (res.isWorking) workingCount++;
          _updateConfigSpeedInMemory(
            subId,
            cfg.id,
            downloadMbps: res.downloadMbps,
            uploadMbps: res.uploadMbps,
            isWorking: res.isWorking,
          );
          _speedCompleted = completed;
          _speedTotal = total;
          _speedTestingConfigId = cfg.id;
          _speedTestStatus = res.isWorking
              ? '${cfg.name} • ↓ ${Formatters.formatMbps(res.downloadMbps)} ↑ ${Formatters.formatMbps(res.uploadMbps)}'
              : cfg.name;
          notifyListeners();
        },
      );

      sortConfigsBySpeed(subId);
      await _storage.saveConfigsForSubscription(
        subId,
        _configsBySub[subId] ?? const [],
      );
      _appendLog(
        'Speed test finished: $workingCount/${targets.length} verified working',
      );
      return workingCount;
    } finally {
      _isSpeedTesting = false;
      _speedTestingConfigId = null;
      _speedTestStatus = null;
      notifyListeners();
    }
  }

  void sortConfigsBySpeed(String subId) {
    final list = List<VpnConfig>.from(_configsBySub[subId] ?? const []);
    list.sort((a, b) {
      final aWork = a.isVerifiedWorking == true;
      final bWork = b.isVerifiedWorking == true;
      if (aWork != bWork) return aWork ? -1 : 1;

      final aDown = a.downloadMbps ?? -2;
      final bDown = b.downloadMbps ?? -2;
      if (aDown != bDown) return bDown.compareTo(aDown);

      final pa = (a.pingMs != null && a.pingMs! > 0) ? a.pingMs! : 99999;
      final pb = (b.pingMs != null && b.pingMs! > 0) ? b.pingMs! : 99999;
      return pa.compareTo(pb);
    });
    _configsBySub[subId] = list;
    notifyListeners();
  }

  /// Smart 2-Stage Best Config Finder:
  /// 1) Runs real URL-test ping to shortlist responsive configs.
  /// 2) Runs REAL end-to-end Download & Upload speed tests on the top candidates
  ///    to verify actual internet throughput (never fooled by fake ping!).
  /// 3) Sorts verified configs and optionally auto-connects to the #1 winner!
  Future<VpnConfig?> findBestWorkingConfigs({
    String? subId,
    bool autoConnect = true,
    int maxSpeedCandidates = 8,
  }) async {
    if (isAnyScanRunning) return null;

    final targetSubId = subId ??
        selectedSubscription?.id ??
        (_subscriptions.isNotEmpty ? _subscriptions.first.id : null);
    if (targetSubId == null) {
      _lastError = strings.selectFromSubs;
      notifyListeners();
      return null;
    }

    final initialList = _configsBySub[targetSubId];
    if (initialList == null || initialList.isEmpty) {
      _lastError = strings.noConfigsFound;
      notifyListeners();
      return null;
    }

    _isFindingBest = true;
    _cancelSpeedTest = false;
    _cancelBatchPing = false;
    _speedCompleted = 0;
    _speedTotal = initialList.length;
    _speedTestStatus = strings.testingPing;
    _lastError = null;
    notifyListeners();

    try {
      // Stage 1: Ensure we have fresh valid pings
      var workingPinged =
          initialList.where((c) => c.pingMs != null && c.pingMs! > 0).toList();
      if (workingPinged.length < 3) {
        await PingService.pingAllReal(
          configs: initialList,
          settings: _settings,
          engine: _vpnEngine,
          isCancelled: () => _cancelSpeedTest || _cancelBatchPing,
          onResult: (configId, pingMs, completed, total) {
            _updateConfigPingInMemory(targetSubId, configId, pingMs);
            _speedCompleted = completed;
            _speedTotal = total;
            if (completed % 4 == 0 || completed == total) {
              notifyListeners();
            }
          },
        );
      }

      if (_cancelSpeedTest) return null;

      sortConfigsByPing(targetSubId);
      final sorted = _configsBySub[targetSubId] ?? const [];
      workingPinged =
          sorted.where((c) => c.pingMs != null && c.pingMs! > 0).toList();
      final candidates = (workingPinged.isNotEmpty ? workingPinged : sorted)
          .take(maxSpeedCandidates)
          .toList();

      if (candidates.isEmpty) return null;

      // Stage 2: Real Download & Upload speed verification
      _speedCompleted = 0;
      _speedTotal = candidates.length;
      _speedTestStatus = strings.testingSpeed;
      notifyListeners();

      VpnConfig? winner;
      double bestScore = -1;

      await SpeedTestService.testBatch(
        configs: candidates,
        settings: _settings,
        engine: _vpnEngine,
        isCancelled: () => _cancelSpeedTest,
        onResult: (res, cfg, completed, total) {
          _updateConfigSpeedInMemory(
            targetSubId,
            cfg.id,
            downloadMbps: res.downloadMbps,
            uploadMbps: res.uploadMbps,
            isWorking: res.isWorking,
          );
          _speedCompleted = completed;
          _speedTotal = total;
          _speedTestingConfigId = cfg.id;
          _speedTestStatus = res.isWorking
              ? '✓ ${cfg.name} (↓ ${Formatters.formatMbps(res.downloadMbps)} ↑ ${Formatters.formatMbps(res.uploadMbps)})'
              : '${cfg.name} (${strings.isFa ? "ناموفق" : "Failed"})';

          if (res.isWorking && res.score > bestScore) {
            bestScore = res.score;
            winner = cfg.copyWith(
              downloadMbps: res.downloadMbps,
              uploadMbps: res.uploadMbps,
              isVerifiedWorking: true,
            );
          }
          notifyListeners();
        },
      );

      sortConfigsBySpeed(targetSubId);
      await _storage.saveConfigsForSubscription(
        targetSubId,
        _configsBySub[targetSubId] ?? const [],
      );

      if (winner != null) {
        _appendLog(
          'Best verified config: ${winner!.name} (↓ ${winner!.downloadMbps} Mbps, ↑ ${winner!.uploadMbps} Mbps)',
        );
        if (autoConnect && !_cancelSpeedTest) {
          await connect(winner!);
        }
      } else if (!_cancelSpeedTest) {
        _lastError = strings.isFa
            ? 'هیچ کانفیگ سالمی با اینترنت فعال در این ساب پیدا نشد؛ ساب دیگری امتحان کنید.'
            : 'No working config with real throughput found in this subscription.';
      }
      return winner;
    } finally {
      _isFindingBest = false;
      _speedTestingConfigId = null;
      _speedTestStatus = null;
      notifyListeners();
    }
  }

  void _updateConfigPingInMemory(String subId, String configId, int pingMs) {
    final list = _configsBySub[subId];
    if (list == null) return;
    final idx = list.indexWhere((c) => c.id == configId);
    if (idx >= 0) {
      list[idx] = list[idx].copyWith(pingMs: pingMs);
    }
  }

  void _updateConfigSpeedInMemory(
    String subId,
    String configId, {
    required double downloadMbps,
    required double uploadMbps,
    required bool isWorking,
  }) {
    final list = _configsBySub[subId];
    if (list == null) return;
    final idx = list.indexWhere((c) => c.id == configId);
    if (idx >= 0) {
      list[idx] = list[idx].copyWith(
        downloadMbps: downloadMbps,
        uploadMbps: uploadMbps,
        isVerifiedWorking: isWorking,
      );
    }
  }

  // -------------------- VPN CONNECTION & KEEP-ALIVE --------------------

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
    _consecutiveHealthFailures = 0;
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

      // Immediate real tunnel verification ping & IP check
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
    cancelSimpleBgTest();
    _connectionState = VpnConnectionState.disconnecting;
    notifyListeners();

    _stopTimers();
    // Fold session bytes ONCE into lifetime base on disconnect!
    _lifetimeUploadBase += _traffic.sessionUpload;
    _lifetimeDownloadBase += _traffic.sessionDownload;
    await _storage.saveLifetimeTraffic(
      upload: _lifetimeUploadBase,
      download: _lifetimeDownloadBase,
    );

    await _vpnEngine.stop();

    _connectionState = VpnConnectionState.disconnected;
    _connectedSince = null;
    _sessionDuration = Duration.zero;
    _consecutiveHealthFailures = 0;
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

  Future<void> _handleKeepAliveReconnect() async {
    if (_isAutoReconnecting || _connectionState == VpnConnectionState.disconnected) {
      return;
    }
    final current = selectedConfig;
    if (current == null) return;

    _isAutoReconnecting = true;
    try {
      _appendLog('Keep-Alive: reconnecting ${current.name}...');
      await connect(current);
      final ms = await PingService.clashApiUrlTest(
        clashApiPort: _settings.clashApiPort,
        testUrl: _settings.connectionTestUrl,
        timeoutMs: 4000,
      );
      if (ms > 0) {
        _activeServerPing = ms;
        _consecutiveHealthFailures = 0;
        _appendLog('Keep-Alive: restored (${ms}ms)');
        notifyListeners();
        return;
      }

      // In Simple Mode with an active operator Top-10 pool, advance smoothly to the next best server!
      if (_activeUiMode == AppUiMode.simple &&
          (_simpleOperator == OperatorCategory.mci ||
              _simpleOperator == OperatorCategory.mtn)) {
        final op = _simpleOperator!;
        final nextIdx = (_simplePoolIndex[op] ?? 0) + 1;
        await disconnect();
        await _connectSimplePoolFromIndex(op, startIndex: nextIdx);
        return;
      }

      // Try failover to next lowest-ping server in same subscription
      final siblings = List<VpnConfig>.from(
        _configsBySub[current.subscriptionId] ?? const [],
      )
        ..removeWhere((c) => c.id == current.id)
        ..sort((a, b) {
          final pa = (a.pingMs != null && a.pingMs! > 0) ? a.pingMs! : 99999;
          final pb = (b.pingMs != null && b.pingMs! > 0) ? b.pingMs! : 99999;
          return pa.compareTo(pb);
        });
      if (siblings.isNotEmpty) {
        _appendLog('Keep-Alive: failing over to ${siblings.first.name}');
        await connect(siblings.first);
      }
    } finally {
      _isAutoReconnecting = false;
    }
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

    // Save current lifetime snapshot WITHOUT mutating _lifetimeUploadBase!
    _persistTrafficTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      unawaited(
        _storage.saveLifetimeTraffic(
          upload: _lifetimeUploadBase + _traffic.sessionUpload,
          download: _lifetimeDownloadBase + _traffic.sessionDownload,
        ),
      );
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

    // Keep-Alive Watchdog: keeps tunnel warm & auto-recovers silent drops
    _keepAliveTimer = Timer.periodic(const Duration(seconds: 25), (_) async {
      if (!isConnected || _isAutoReconnecting) return;
      final ms = await PingService.clashApiUrlTest(
        clashApiPort: _settings.clashApiPort,
        testUrl: _settings.connectionTestUrl,
        timeoutMs: 4500,
      );
      if (ms > 0) {
        _consecutiveHealthFailures = 0;
        _activeServerPing = ms;
        final cfg = selectedConfig;
        if (cfg != null) {
          _updateConfigPingInMemory(cfg.subscriptionId, cfg.id, ms);
        }
        notifyListeners();
      } else {
        _consecutiveHealthFailures++;
        _appendLog(
          'Keep-Alive probe missed ($_consecutiveHealthFailures/2)',
        );
        if (_consecutiveHealthFailures >= 2) {
          _consecutiveHealthFailures = 0;
          await _handleKeepAliveReconnect();
        }
      }
    });
  }

  void _stopTimers() {
    _durationTimer?.cancel();
    _durationTimer = null;
    _persistTrafficTimer?.cancel();
    _persistTrafficTimer = null;
    _lanStatsTimer?.cancel();
    _lanStatsTimer = null;
    _keepAliveTimer?.cancel();
    _keepAliveTimer = null;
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
    await shutdownCleanly();
    if (onBeforeProcessExit != null) {
      try {
        await onBeforeProcessExit!();
      } catch (_) {}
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
