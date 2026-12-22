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

class TrafficSample {
  final int uploadSpeed;
  final int downloadSpeed;
  final int? totalUploadOverride;
  final int? totalDownloadOverride;

  const TrafficSample({
    required this.uploadSpeed,
    required this.downloadSpeed,
    this.totalUploadOverride,
    this.totalDownloadOverride,
  });
}

/// Real cross-platform VPN engine powered by sing-box 1.14.
/// - Windows: launches bundled `sing-box.exe`, supports full VPN (TUN) when elevated
///   with graceful automatic fallback to WinINET System Proxy if launched without Admin,
///   supports LAN VPN sharing (`0.0.0.0:<lanSharePort>`), and streams live Clash API stats.
/// - Android (Phone & Android TV): delegates to native `ArsinVpnService` (Android VpnService
///   + `libsingbox.so` + `libhev-socks5-tunnel.so`) via MethodChannel and reads live stats.
class VpnEngine {
  static const MethodChannel _channel = MethodChannel(AppConstants.channelName);

  Process? _windowsCoreProcess;
  WebSocket? _trafficWs;
  Timer? _androidStatsTimer;
  bool _windowsProxyWasModified = false;
  bool _isRunning = false;

  final _logController = StreamController<String>.broadcast();
  final _trafficController = StreamController<TrafficSample>.broadcast();
  final _exitController = StreamController<String>.broadcast();

  Stream<String> get logStream => _logController.stream;
  Stream<TrafficSample> get trafficStream => _trafficController.stream;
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
          if (ip.startsWith('169.254.') || ip.startsWith('172.19.0.')) {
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

  /// Polls live LAN VPN Sharing stats (connected LAN clients & bytes transferred)
  /// directly from sing-box Clash API `/connections`.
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
                !srcIp.startsWith('172.19.0.'));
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

    var useTun = settings.serviceMode == ServiceMode.vpn;
    var startedOk = await _spawnWindowsSingBox(
      coreFile: coreFile,
      workDir: workDir,
      config: config,
      settings: settings,
      useTun: useTun,
    );

    // If TUN mode failed (e.g., launched without Administrator rights on Windows),
    // gracefully fall back to System Proxy mode so the user connects immediately!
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

    _connectClashTrafficStream(settings.clashApiPort);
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

    await Future<void>.delayed(const Duration(milliseconds: 650));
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

    _emitLog('Requesting Android VpnService (${config.protocol.displayName})');
    final started = await _channel.invokeMethod<bool>('startVpn', {
      'configJson': configJson,
      'mixedPort': settings.mixedPort,
      'clashApiPort': settings.clashApiPort,
      'tunMtu': settings.tunMtu,
      'ipv6': settings.ipv6Mode != Ipv6Mode.disable,
      'serverName': config.name,
      'proxyOnly': settings.serviceMode == ServiceMode.proxyOnly,
    });

    if (started != true) {
      throw Exception('Android VPN permission denied or service failed to start.');
    }

    _isRunning = true;
    _emitLog('Android VpnService active on port ${settings.mixedPort}');
    if (settings.enableLanShare) {
      final lanIp = await detectLocalLanIp();
      _emitLog('LAN VPN Sharing active at $lanIp:${settings.lanSharePort}');
    }
    _connectClashTrafficStream(settings.clashApiPort);
    _startAndroidNativeStatsFallback();
  }

  Future<void> stop() async {
    _isRunning = false;

    _androidStatsTimer?.cancel();
    _androidStatsTimer = null;

    try {
      await _trafficWs?.close();
    } catch (_) {}
    _trafficWs = null;

    if (Platform.isWindows) {
      await _restoreWindowsSystemProxy();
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
      _emitLog('Disconnected Windows VPN core');
    } else if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod<void>('stopVpn');
      } catch (_) {}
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
      _emitLog('Windows System Proxy enabled -> 127.0.0.1:$port');
    } catch (e) {
      _emitLog('Warning: Failed to set Windows System Proxy: $e');
    }
  }

  Future<void> _restoreWindowsSystemProxy() async {
    if (!Platform.isWindows || !_windowsProxyWasModified) return;
    const regKey =
        r'HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings';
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
      _emitLog('Windows System Proxy restored');
    } catch (_) {}
  }

  void _connectClashTrafficStream(int clashApiPort) async {
    for (var attempt = 0; attempt < 6; attempt++) {
      if (!_isRunning) return;
      try {
        final ws = await WebSocket.connect(
          'ws://127.0.0.1:$clashApiPort/traffic',
        ).timeout(const Duration(seconds: 3));
        _trafficWs = ws;
        ws.listen(
          (event) {
            if (!_isRunning) return;
            try {
              final map = jsonDecode(event.toString()) as Map<String, dynamic>;
              final up = (map['up'] as num?)?.toInt() ?? 0;
              final down = (map['down'] as num?)?.toInt() ?? 0;
              if (!_trafficController.isClosed) {
                _trafficController.add(
                  TrafficSample(uploadSpeed: up, downloadSpeed: down),
                );
              }
            } catch (_) {}
          },
          onError: (_) {},
          onDone: () {},
        );
        return;
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
    }
  }

  void _startAndroidNativeStatsFallback() {
    if (!Platform.isAndroid) return;
    int lastTx = 0;
    int lastRx = 0;
    _androidStatsTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!_isRunning || _trafficWs != null) return;
      try {
        final stats = await _channel.invokeMapMethod<String, dynamic>('getStats');
        if (stats == null) return;
        final tx = (stats['txBytes'] as num?)?.toInt() ?? 0;
        final rx = (stats['rxBytes'] as num?)?.toInt() ?? 0;
        final upSpeed = (tx - lastTx).clamp(0, 1 << 40);
        final downSpeed = (rx - lastRx).clamp(0, 1 << 40);
        lastTx = tx;
        lastRx = rx;
        if (!_trafficController.isClosed) {
          _trafficController.add(
            TrafficSample(
              uploadSpeed: upSpeed,
              downloadSpeed: downSpeed,
              totalUploadOverride: tx,
              totalDownloadOverride: rx,
            ),
          );
        }
      } catch (_) {}
    });
  }

  Future<void> dispose() async {
    await stop();
    await _logController.close();
    await _trafficController.close();
    await _exitController.close();
  }
}
