import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../core/constants/app_constants.dart';
import '../../models/app_settings.dart';
import '../../models/traffic_stats.dart';
import '../../models/vpn_config.dart';
import '../singbox/singbox_config_builder.dart';

class ExactTrafficSnapshot {
  final int sessionUploadBytes;
  final int sessionDownloadBytes;
  final int uploadSpeedBps;
  final int downloadSpeedBps;

  const ExactTrafficSnapshot({
    required this.sessionUploadBytes,
    required this.sessionDownloadBytes,
    required this.uploadSpeedBps,
    required this.downloadSpeedBps,
  });
}

/// Real cross-platform VPN engine powered by sing-box 1.14.
/// - Windows: launches bundled `sing-box.exe`, supports full VPN (TUN) + System Proxy fallback,
///   LAN VPN sharing, ephemeral real URL-test ping core, and exact byte-level traffic telemetry.
/// - Android (Phone & Android TV): manages native `ArsinVpnService` (VpnService + `libsingbox.so`
///   + `libhev-socks5-tunnel.so`), verifies readiness before declaring Connected, streams real core
///   logs, and runs ephemeral native `libsingbox.so` test cores for accurate URL-test pinging.
class VpnEngine {
  static const MethodChannel _channel = MethodChannel(AppConstants.channelName);

  Process? _windowsCoreProcess;
  Process? _windowsPingProcess;
  Timer? _trafficPollTimer;
  Timer? _androidLogTimer;
  bool _windowsProxyWasModified = false;
  bool _isRunning = false;

  int _lastSessionUp = 0;
  int _lastSessionDown = 0;
  DateTime? _lastPollAt;

  final _logController = StreamController<String>.broadcast();
  final _trafficController = StreamController<ExactTrafficSnapshot>.broadcast();
  final _exitController = StreamController<String>.broadcast();

  Stream<String> get logStream => _logController.stream;
  Stream<ExactTrafficSnapshot> get trafficStream => _trafficController.stream;
  Stream<String> get unexpectedExitStream => _exitController.stream;
  bool get isRunning => _isRunning;

  void _emitLog(String message) {
    final now = DateTime.now();
    final ts =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
    if (!_logController.isClosed) {
      _logController.add('[$ts] $message');
    }
  }

  /// Checks if the current Android device is an Android TV (Leanback).
  Future<bool> isAndroidTvDevice() async {
    if (!Platform.isAndroid) return false;
    try {
      final result = await _channel.invokeMethod<bool>('isAndroidTv');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isIgnoringBatteryOptimizations() async {
    if (!Platform.isAndroid) return true;
    try {
      final result = await _channel.invokeMethod<bool>(
        'isIgnoringBatteryOptimizations',
      );
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestIgnoreBatteryOptimizations() async {
    if (!Platform.isAndroid) return true;
    try {
      final result = await _channel.invokeMethod<bool>(
        'requestIgnoreBatteryOptimizations',
      );
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> moveAndroidToBackground() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('moveToBackground');
    } catch (_) {}
  }

  Future<void> exitAndroidApp() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('exitApp');
    } catch (_) {}
  }

  /// Guarantees Windows System Proxy is restored if it points to our local loopback
  /// proxy AND terminates any orphaned `sing-box.exe` process so Windows networking
  /// and other VPN apps are NEVER left broken after exit or crash.
  Future<void> forceCleanupWindows({int? mixedPort}) async {
    if (!Platform.isWindows) return;
    await _restoreWindowsSystemProxy(forceCheckRegistry: true);
    await _killAllWindowsSingBoxProcesses();
  }

  Future<void> _killAllWindowsSingBoxProcesses() async {
    if (!Platform.isWindows) return;
    try {
      await Process.run(
        'taskkill.exe',
        const ['/F', '/IM', 'sing-box.exe', '/T'],
        runInShell: false,
      );
    } catch (_) {}
  }

  Future<void> updateAndroidNotificationSpeed(String text) async {
    if (!Platform.isAndroid || !_isRunning) return;
    try {
      await _channel.invokeMethod<void>('updateNotificationSpeed', {
        'text': text,
      });
    } catch (_) {}
  }

  /// Registers or removes ArsinFreeNet from Windows auto-start (HKCU Run).
  Future<void> setWindowsStartOnLogin(bool enabled) async {
    if (!Platform.isWindows) return;
    const regKey = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';
    try {
      if (enabled) {
        final exePath = Platform.resolvedExecutable;
        await Process.run('reg', [
          'add',
          regKey,
          '/v',
          'ArsinFreeNet',
          '/t',
          'REG_SZ',
          '/d',
          '"$exePath"',
          '/f',
        ]);
      } else {
        await Process.run('reg', [
          'delete',
          regKey,
          '/v',
          'ArsinFreeNet',
          '/f',
        ]);
      }
    } catch (_) {}
  }

  /// Detects the primary physical non-VPN network interface name & IPv4 address
  /// on Windows so background speed tests bind directly to the physical NIC
  /// (bypassing `arsin-tun0` or any active VPN tunnel cleanly!).
  Future<({String interfaceName, String ipv4})?>
      detectPhysicalNetworkBinding() async {
    if (!Platform.isWindows) return null;
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );

      final candidates = <({String interfaceName, String ipv4})>[];
      for (final iface in interfaces) {
        final lower = iface.name.toLowerCase();
        if (lower.contains('tun') ||
            lower.contains('arsin') ||
            lower.contains('wintun') ||
            lower.contains('wireguard') ||
            lower.contains('tailscale') ||
            lower.contains('docker') ||
            lower.contains('vethernet') ||
            lower.contains('vmware') ||
            lower.contains('virtualbox') ||
            lower.contains('hyper-v') ||
            lower.contains('loopback') ||
            lower.contains('teredo')) {
          continue;
        }
        for (final addr in iface.addresses) {
          final ip = addr.address;
          if (ip.startsWith('169.254.') ||
              ip.startsWith('172.19.0.') ||
              ip.startsWith('198.18.') ||
              ip.startsWith('10.10.14.')) {
            continue;
          }
          candidates.add((interfaceName: iface.name, ipv4: ip));
          break;
        }
      }

      if (candidates.isEmpty) return null;
      if (candidates.length == 1) return candidates.first;

      // Disambiguate using Windows active default route metric
      try {
        final res = await Process.run(
          'powershell.exe',
          const [
            '-NoProfile',
            '-NonInteractive',
            '-WindowStyle',
            'Hidden',
            '-Command',
            r"Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -ExpandProperty InterfaceAlias",
          ],
          runInShell: false,
        ).timeout(const Duration(seconds: 3));
        final lines = res.stdout
            .toString()
            .split(RegExp(r'\r?\n'))
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty);
        for (final alias in lines) {
          for (final c in candidates) {
            if (c.interfaceName.toLowerCase() == alias.toLowerCase()) {
              return c;
            }
          }
        }
      } catch (_) {}

      return candidates.first;
    } catch (_) {
      return null;
    }
  }

  /// Detects the primary private LAN IPv4 address for LAN VPN Sharing display.
  Future<String> detectLocalLanIp() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      String? fallback;
      for (final iface in interfaces) {
        final lowerName = iface.name.toLowerCase();
        if (lowerName.contains('tun') ||
            lowerName.contains('docker') ||
            lowerName.contains('vethernet') ||
            lowerName.contains('vmware')) {
          continue;
        }
        for (final addr in iface.addresses) {
          final ip = addr.address;
          if (ip.startsWith('169.254.') ||
              ip.startsWith('172.19.0.') ||
              ip.startsWith('10.10.14.')) {
            continue;
          }
          if (ip.startsWith('192.168.')) return ip;
          fallback ??= ip;
        }
      }
      return fallback ?? '127.0.0.1';
    } catch (_) {
      return '127.0.0.1';
    }
  }

  /// Starts an ephemeral sing-box instance dedicated solely to real URL-test pinging.
  Future<bool> startPingTestCore({
    required String configJson,
    required int apiPort,
  }) async {
    await stopPingTestCore();

    if (Platform.isAndroid) {
      try {
        final ok = await _channel.invokeMethod<bool>('startTestCore', {
          'configJson': configJson,
          'apiPort': apiPort,
        });
        return ok == true;
      } catch (_) {
        return false;
      }
    }

    if (Platform.isWindows) {
      final coreFile = await findWindowsCoreBinary();
      if (coreFile == null) return false;
      try {
        final tempDir = await getTemporaryDirectory();
        final pingDir = Directory(p.join(tempDir.path, 'arsin_ping'));
        if (!await pingDir.exists()) await pingDir.create(recursive: true);
        final cfgFile = File(p.join(pingDir.path, 'ping_config.json'));
        await cfgFile.writeAsString(configJson, flush: true);

        final proc = await Process.start(
          coreFile.path,
          ['run', '-c', cfgFile.path],
          workingDirectory: pingDir.path,
          environment: {'GOMEMLIMIT': '96MiB'},
          runInShell: false,
        );
        _windowsPingProcess = proc;
        // Drain streams so test core never blocks
        proc.stdout.drain<void>();
        proc.stderr.drain<void>();

        final deadline = DateTime.now().add(const Duration(seconds: 4));
        while (DateTime.now().isBefore(deadline)) {
          try {
            final sock = await Socket.connect(
              '127.0.0.1',
              apiPort,
              timeout: const Duration(milliseconds: 200),
            );
            sock.destroy();
            return true;
          } catch (_) {
            await Future<void>.delayed(const Duration(milliseconds: 100));
          }
        }
        await stopPingTestCore();
        return false;
      } catch (_) {
        await stopPingTestCore();
        return false;
      }
    }

    return false;
  }

  Future<void> stopPingTestCore() async {
    if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod<void>('stopTestCore');
      } catch (_) {}
      return;
    }

    final proc = _windowsPingProcess;
    _windowsPingProcess = null;
    if (proc != null) {
      try {
        proc.kill(ProcessSignal.sigterm);
      } catch (_) {}
    }
  }

  /// Polls live LAN VPN Sharing stats from sing-box Clash API `/connections`.
  Future<LanShareStats> fetchLanShareStats({
    required int clashApiPort,
    required String localIp,
    required int lanSharePort,
  }) async {
    try {
      final res = await http
          .get(Uri.parse('http://127.0.0.1:$clashApiPort/connections'))
          .timeout(const Duration(seconds: 2));
      if (res.statusCode != 200) {
        return LanShareStats(localIp: localIp, port: lanSharePort);
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final conns = (data['connections'] as List<dynamic>? ?? []);
      final clients = <String>{};
      var activeCount = 0;
      var upBytes = 0;
      var downBytes = 0;

      for (final raw in conns.whereType<Map<String, dynamic>>()) {
        final meta = raw['metadata'] as Map<String, dynamic>? ?? const {};
        final srcIp = (meta['sourceIP'] ?? '').toString();
        final inboundName =
            (meta['inboundName'] ?? meta['inbound'] ?? '').toString();
        final isLanClient = inboundName.contains('lan-share') ||
            (srcIp.isNotEmpty &&
                srcIp != '127.0.0.1' &&
                srcIp != '::1' &&
                !srcIp.startsWith('172.19.0.') &&
                !srcIp.startsWith('10.10.14.'));
        if (isLanClient) {
          activeCount++;
          if (srcIp.isNotEmpty) clients.add(srcIp);
          upBytes += (raw['upload'] as num?)?.toInt() ?? 0;
          downBytes += (raw['download'] as num?)?.toInt() ?? 0;
        }
      }

      return LanShareStats(
        localIp: localIp,
        port: lanSharePort,
        connectedClients: clients.length,
        activeConnections: activeCount,
        uploadBytes: upBytes,
        downloadBytes: downBytes,
      );
    } catch (_) {
      return LanShareStats(localIp: localIp, port: lanSharePort);
    }
  }

  /// Checks external IP & Country through the active proxy when `autoCheckIp` is enabled.
  Future<({String ip, String country})?> checkExternalIp({
    required int mixedPort,
  }) async {
    HttpClient? client;
    try {
      client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 6)
        ..findProxy = (_) => 'PROXY 127.0.0.1:$mixedPort';
      final req = await client.getUrl(Uri.parse('https://api.country.is'));
      final res = await req.close().timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final body = await res.transform(utf8.decoder).join();
        final map = jsonDecode(body) as Map<String, dynamic>;
        final ip = (map['ip'] ?? '').toString();
        final country = (map['country'] ?? '').toString();
        if (ip.isNotEmpty) return (ip: ip, country: country);
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      client?.close(force: true);
    }
  }

  /// Locates sing-box.exe on Windows.
  Future<File?> findWindowsCoreBinary() async {
    if (!Platform.isWindows) return null;
    final exeDir = p.dirname(Platform.resolvedExecutable);
    final supportDir = await getApplicationSupportDirectory();
    final candidates = [
      File(p.join(exeDir, 'data', 'core', 'sing-box.exe')),
      File(p.join(exeDir, 'core', 'sing-box.exe')),
      File(p.join(exeDir, 'sing-box.exe')),
      File(p.join(supportDir.path, 'core', 'sing-box.exe')),
    ];
    for (final file in candidates) {
      if (await file.exists()) return file;
    }
    return null;
  }

  Future<void> start({
    required VpnConfig config,
    required AppSettings settings,
  }) async {
    await stop();
    _lastSessionUp = 0;
    _lastSessionDown = 0;
    _lastPollAt = DateTime.now();

    if (Platform.isAndroid) {
      await _startAndroid(config: config, settings: settings);
    } else if (Platform.isWindows) {
      await _startWindows(config: config, settings: settings);
    } else {
      throw UnsupportedError('Unsupported platform: ${Platform.operatingSystem}');
    }
  }

  Future<void> _startWindows({
    required VpnConfig config,
    required AppSettings settings,
  }) async {
    final coreFile = await findWindowsCoreBinary();
    if (coreFile == null) {
      throw Exception(
        'sing-box.exe not found. Please download the official Windows release '
        'or place sing-box.exe in data/core/.',
      );
    }

    final supportDir = await getApplicationSupportDirectory();
    final workDir = Directory(p.join(supportDir.path, 'runtime'));
    if (!await workDir.exists()) {
      await workDir.create(recursive: true);
    }

    // Stop only any prior active VPN core process (never kill an active background test core)
    if (_windowsCoreProcess != null) {
      try {
        _windowsCoreProcess!.kill(ProcessSignal.sigkill);
      } catch (_) {}
      _windowsCoreProcess = null;
    }

    var useTun = settings.serviceMode == ServiceMode.vpn;
    var startedOk = await _spawnWindowsSingBox(
      coreFile: coreFile,
      workDir: workDir,
      config: config,
      settings: settings,
      useTun: useTun,
    );

    if (!startedOk && useTun) {
      _emitLog(
        'TUN mode requires Administrator rights on Windows; falling back to System Proxy mode.',
      );
      useTun = false;
      startedOk = await _spawnWindowsSingBox(
        coreFile: coreFile,
        workDir: workDir,
        config: config,
        settings: settings,
        useTun: false,
      );
      if (startedOk) {
        await _enableWindowsSystemProxy(settings.mixedPort, settings.region);
      }
    }

    if (!startedOk) {
      throw Exception('sing-box failed to start. Check Logs for details.');
    }

    if (settings.serviceMode == ServiceMode.systemProxy) {
      await _enableWindowsSystemProxy(settings.mixedPort, settings.region);
    }

    if (settings.enableLanShare) {
      final lanIp = await detectLocalLanIp();
      _emitLog('LAN VPN Sharing active at $lanIp:${settings.lanSharePort}');
    }

    _startExactTrafficPoller(settings.clashApiPort);
  }

  Future<bool> _spawnWindowsSingBox({
    required File coreFile,
    required Directory workDir,
    required VpnConfig config,
    required AppSettings settings,
    required bool useTun,
  }) async {
    final configJson = SingBoxConfigBuilder.buildJsonConfig(
      config: config,
      settings: settings,
      enableTunInbound: useTun,
    );
    final configFile = File(p.join(workDir.path, 'config.json'));
    await configFile.writeAsString(configJson, flush: true);

    _emitLog(
      'Starting sing-box (${config.protocol.displayName} -> ${config.server}:${config.port}, TUN: $useTun)',
    );
    final env = <String, String>{};
    if (settings.memoryLimit) {
      env['GOMEMLIMIT'] = '128MiB';
    }

    final process = await Process.start(
      coreFile.path,
      ['run', '-c', configFile.path],
      workingDirectory: workDir.path,
      environment: env.isEmpty ? null : env,
      runInShell: false,
    );
    _windowsCoreProcess = process;
    _isRunning = true;

    process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) => _emitLog('CORE: $line'));

    process.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) => _emitLog('CORE: $line'));

    var exitedEarly = false;
    process.exitCode.then((code) {
      exitedEarly = true;
      if (_isRunning && _windowsCoreProcess == process) {
        _isRunning = false;
        _restoreWindowsSystemProxy();
        _emitLog('sing-box exited (code $code)');
        if (!_exitController.isClosed) {
          _exitController.add('Core exited with code $code');
        }
      }
    });

    // Wait up to 3.5s for Clash API port to prove sing-box initialized cleanly
    final deadline = DateTime.now().add(const Duration(milliseconds: 3500));
    while (DateTime.now().isBefore(deadline)) {
      if (exitedEarly || !_isRunning) return false;
      try {
        final s = await Socket.connect(
          '127.0.0.1',
          settings.clashApiPort,
          timeout: const Duration(milliseconds: 200),
        );
        s.destroy();
        return true;
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
      }
    }
    return _isRunning && !exitedEarly;
  }

  Future<void> _startAndroid({
    required VpnConfig config,
    required AppSettings settings,
  }) async {
    final configJson = SingBoxConfigBuilder.buildJsonConfig(
      config: config,
      settings: settings,
      enableTunInbound: false,
    );

    _emitLog('Starting Android VpnService (${config.protocol.displayName} -> ${config.server}:${config.port})');
    final started = await _channel.invokeMethod<bool>('startVpn', {
      'configJson': configJson,
      'mixedPort': settings.mixedPort,
      'clashApiPort': settings.clashApiPort,
      'tunMtu': settings.tunMtu.clamp(1280, 8500),
      'ipv6': settings.ipv6Mode != Ipv6Mode.disable,
      'serverName': config.name,
      'proxyOnly': settings.serviceMode == ServiceMode.proxyOnly,
      'proxyUser': settings.localProxyAuth ? settings.lanShareUsername : '',
      'proxyPass': settings.localProxyAuth ? settings.lanSharePassword : '',
      'memoryLimit': settings.memoryLimit,
    });

    if (started != true) {
      throw Exception('Android VPN permission denied.');
    }

    // Verify native ArsinVpnService + libsingbox.so actually became active (no false green!)
    final deadline = DateTime.now().add(const Duration(seconds: 6));
    var verified = false;
    String? nativeErr;
    while (DateTime.now().isBefore(deadline)) {
      await _drainAndroidNativeLogs();
      try {
        final status =
            await _channel.invokeMapMethod<String, dynamic>('getServiceStatus');
        final running = status?['running'] == true;
        nativeErr = status?['lastError'] as String?;
        if (running) {
          verified = true;
          break;
        }
        if (nativeErr != null && nativeErr.isNotEmpty) {
          break;
        }
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }

    await _drainAndroidNativeLogs();

    if (!verified) {
      throw Exception(
        nativeErr ?? 'Android VPN core failed to initialize. Check Logs.',
      );
    }

    _isRunning = true;
    _emitLog('Android VpnService verified active on port ${settings.mixedPort}');
    if (settings.enableLanShare) {
      final lanIp = await detectLocalLanIp();
      _emitLog('LAN VPN Sharing active at $lanIp:${settings.lanSharePort}');
    }

    _startExactTrafficPoller(settings.clashApiPort);
    _androidLogTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _drainAndroidNativeLogs(),
    );
  }

  Future<void> _drainAndroidNativeLogs() async {
    if (!Platform.isAndroid) return;
    try {
      final lines = await _channel.invokeListMethod<String>('getNativeLogs');
      if (lines != null) {
        for (final line in lines) {
          _emitLog(line);
        }
      }
    } catch (_) {}
  }

  /// Polls exact cumulative session upload & download bytes every 1 second from
  /// sing-box Clash API `/connections` (with Android TUN stats fallback) and computes
  /// accurate real-time speeds from exact byte deltas — NEVER drifts or double-counts!
  void _startExactTrafficPoller(int clashApiPort) {
    _trafficPollTimer?.cancel();
    _trafficPollTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!_isRunning) return;
      int? exactUp;
      int? exactDown;

      // Primary: sing-box Clash API /connections provides exact uploadTotal & downloadTotal
      try {
        final res = await http
            .get(Uri.parse('http://127.0.0.1:$clashApiPort/connections'))
            .timeout(const Duration(milliseconds: 900));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          exactUp = (data['uploadTotal'] as num?)?.toInt();
          exactDown = (data['downloadTotal'] as num?)?.toInt();
        }
      } catch (_) {}

      // Secondary on Android: native hev-socks5-tunnel TUN byte counters
      if ((exactUp == null || exactDown == null) && Platform.isAndroid) {
        try {
          final stats =
              await _channel.invokeMapMethod<String, dynamic>('getStats');
          if (stats != null) {
            // Note: from TUN perspective tx = device upload, rx = device download
            exactUp = (stats['txBytes'] as num?)?.toInt();
            exactDown = (stats['rxBytes'] as num?)?.toInt();
          }
        } catch (_) {}
      }

      if (exactUp == null || exactDown == null) return;

      final now = DateTime.now();
      final elapsedMs = _lastPollAt != null
          ? now.difference(_lastPollAt!).inMilliseconds.clamp(250, 5000)
          : 1000;
      _lastPollAt = now;

      final deltaUp = (exactUp - _lastSessionUp).clamp(0, 1 << 40);
      final deltaDown = (exactDown - _lastSessionDown).clamp(0, 1 << 40);
      final upBps = (deltaUp * 1000 / elapsedMs).round();
      final downBps = (deltaDown * 1000 / elapsedMs).round();

      _lastSessionUp = exactUp;
      _lastSessionDown = exactDown;

      if (!_trafficController.isClosed) {
        _trafficController.add(
          ExactTrafficSnapshot(
            sessionUploadBytes: exactUp,
            sessionDownloadBytes: exactDown,
            uploadSpeedBps: upBps,
            downloadSpeedBps: downBps,
          ),
        );
      }
    });
  }

  Future<void> stop() async {
    _isRunning = false;

    _trafficPollTimer?.cancel();
    _trafficPollTimer = null;
    _androidLogTimer?.cancel();
    _androidLogTimer = null;

    if (Platform.isWindows) {
      await _restoreWindowsSystemProxy(forceCheckRegistry: true);
      final proc = _windowsCoreProcess;
      _windowsCoreProcess = null;
      if (proc != null) {
        try {
          proc.kill(ProcessSignal.sigterm);
          await proc.exitCode.timeout(
            const Duration(seconds: 2),
            onTimeout: () {
              proc.kill(ProcessSignal.sigkill);
              return -1;
            },
          );
        } catch (_) {}
      }
      _emitLog('Disconnected Windows VPN core & restored Internet settings');
    } else if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod<void>('stopVpn');
      } catch (_) {}
      await _drainAndroidNativeLogs();
      _emitLog('Disconnected Android VpnService');
    }
  }

  Future<void> _enableWindowsSystemProxy(int port, RegionPreset region) async {
    const regKey =
        r'HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings';
    final overrides = <String>[
      'localhost',
      '127.*',
      '10.*',
      '172.16.*',
      '192.168.*',
      if (region == RegionPreset.iran) '*.ir',
      if (region == RegionPreset.russia) '*.ru',
      if (region == RegionPreset.china) '*.cn',
      '<local>',
    ].join(';');

    try {
      await Process.run('reg', [
        'add',
        regKey,
        '/v',
        'ProxyEnable',
        '/t',
        'REG_DWORD',
        '/d',
        '1',
        '/f',
      ]);
      await Process.run('reg', [
        'add',
        regKey,
        '/v',
        'ProxyServer',
        '/t',
        'REG_SZ',
        '/d',
        '127.0.0.1:$port',
        '/f',
      ]);
      await Process.run('reg', [
        'add',
        regKey,
        '/v',
        'ProxyOverride',
        '/t',
        'REG_SZ',
        '/d',
        overrides,
        '/f',
      ]);
      _windowsProxyWasModified = true;
      await _notifyWinInetProxyChanged();
      _emitLog('Windows System Proxy enabled -> 127.0.0.1:$port');
    } catch (e) {
      _emitLog('Warning: Failed to set Windows System Proxy: $e');
    }
  }

  Future<void> _restoreWindowsSystemProxy({
    bool forceCheckRegistry = false,
  }) async {
    if (!Platform.isWindows) return;
    const regKey =
        r'HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings';

    var shouldDisable = _windowsProxyWasModified;
    if (!shouldDisable && forceCheckRegistry) {
      try {
        final query = await Process.run(
          'reg',
          const ['query', regKey, '/v', 'ProxyServer'],
          runInShell: false,
        );
        final out = query.stdout.toString();
        if (out.contains('127.0.0.1:')) {
          shouldDisable = true;
        }
      } catch (_) {}
    }

    if (!shouldDisable) return;

    try {
      await Process.run('reg', [
        'add',
        regKey,
        '/v',
        'ProxyEnable',
        '/t',
        'REG_DWORD',
        '/d',
        '0',
        '/f',
      ]);
      _windowsProxyWasModified = false;
      await _notifyWinInetProxyChanged();
      _emitLog('Windows System Proxy restored');
    } catch (_) {}
  }

  /// Notifies Windows WinINET (Chrome, Edge, Telegram, system apps) immediately
  /// so System Proxy changes take effect in 0ms without needing to restart browsers.
  Future<void> _notifyWinInetProxyChanged() async {
    if (!Platform.isWindows) return;
    try {
      await Process.run('powershell.exe', [
        '-NoProfile',
        '-NonInteractive',
        '-WindowStyle',
        'Hidden',
        '-Command',
        r'Add-Type -MemberDefinition "[DllImport(\"wininet.dll\", SetLastError=true)] public static extern bool InternetSetOption(IntPtr hInternet, int dwOption, IntPtr lpBuffer, int dwBufferLength);" -Name WinInet -Namespace Arsin; [Arsin.WinInet]::InternetSetOption([IntPtr]::Zero, 39, [IntPtr]::Zero, 0) | Out-Null; [Arsin.WinInet]::InternetSetOption([IntPtr]::Zero, 37, [IntPtr]::Zero, 0) | Out-Null',
      ]);
    } catch (_) {}
  }

  Future<void> dispose() async {
    await stopPingTestCore();
    await stop();
    await _logController.close();
    await _trafficController.close();
    await _exitController.close();
  }
}
