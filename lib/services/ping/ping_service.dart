import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../../core/constants/app_constants.dart';
import '../../models/app_settings.dart';
import '../../models/vpn_config.dart';
import '../singbox/singbox_config_builder.dart';
import '../vpn/vpn_engine.dart';

class PingService {
  PingService._();

  /// Fallback TCP handshake check (only used when sing-box core binary is unavailable).
  static Future<int> tcpPing(
    String host,
    int port, {
    int timeoutMs = 3500,
  }) async {
    if (host.isEmpty || port <= 0 || port > 65535) return -1;
    final sw = Stopwatch()..start();
    Socket? socket;
    try {
      socket = await Socket.connect(
        host,
        port,
        timeout: Duration(milliseconds: timeoutMs),
      );
      sw.stop();
      return sw.elapsedMilliseconds.clamp(1, timeoutMs);
    } catch (_) {
      return -1;
    } finally {
      try {
        socket?.destroy();
      } catch (_) {}
    }
  }

  /// Measures REAL end-to-end HTTP 204 latency through a sing-box Clash API outbound.
  /// Returns delay in ms, or -1 if the proxy cannot reach the real internet.
  static Future<int> clashApiUrlTest({
    required int clashApiPort,
    required String testUrl,
    int timeoutMs = 4500,
    String proxyTag = 'proxy',
  }) async {
    try {
      final uri = Uri.parse(
        'http://127.0.0.1:$clashApiPort/proxies/${Uri.encodeComponent(proxyTag)}/delay'
        '?timeout=$timeoutMs&url=${Uri.encodeQueryComponent(testUrl)}',
      );
      final res = await http
          .get(uri)
          .timeout(Duration(milliseconds: timeoutMs + 1500));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final delay = (data['delay'] as num?)?.toInt();
        if (delay != null && delay > 0) return delay;
      }
      return -1;
    } catch (_) {
      return -1;
    }
  }

  /// Runs 100% REAL end-to-end URL-test pings across a batch of configs using
  /// an ephemeral sing-box core (tests actual VLESS/VMess/Trojan/Reality/HY2 handshake
  /// + HTTP 204 internet connectivity — dead Cloudflare IPs & bad UUIDs return -1!).
  static Future<Map<String, int>> pingAllReal({
    required List<VpnConfig> configs,
    required AppSettings settings,
    required VpnEngine engine,
    int testApiPort = AppConstants.defaultPingTestApiPort,
    void Function(String configId, int pingMs, int completed, int total)?
        onResult,
    bool Function()? isCancelled,
  }) async {
    final results = <String, int>{};
    if (configs.isEmpty) return results;

    final batch = SingBoxConfigBuilder.buildBatchPingConfig(
      configs: configs,
      settings: settings,
      testApiPort: testApiPort,
    );

    final started = await engine.startPingTestCore(
      configJson: batch.configJson,
      apiPort: testApiPort,
    );

    if (!started) {
      // Fallback only if core binary is not present (e.g. unit test environment)
      return pingAllTcpFallback(
        configs,
        timeoutMs: settings.pingTimeoutMs,
        concurrency: settings.pingConcurrency,
        onResult: onResult,
        isCancelled: isCancelled,
      );
    }

    try {
      final total = configs.length;
      var nextIndex = 0;
      var completed = 0;
      final workerCount = settings.pingConcurrency.clamp(1, 14);

      Future<void> worker() async {
        while (true) {
          if (isCancelled != null && isCancelled()) return;
          final current = nextIndex;
          if (current >= total) return;
          nextIndex++;

          final cfg = configs[current];
          final tag = batch.configIdToTag[cfg.id];
          int ms = -1;
          if (tag != null) {
            ms = await clashApiUrlTest(
              clashApiPort: testApiPort,
              testUrl: settings.connectionTestUrl,
              timeoutMs: settings.pingTimeoutMs,
              proxyTag: tag,
            );
          }
          results[cfg.id] = ms;
          completed++;
          onResult?.call(cfg.id, ms, completed, total);
        }
      }

      await Future.wait(List.generate(workerCount, (_) => worker()));
      return results;
    } finally {
      await engine.stopPingTestCore();
    }
  }

  /// Fallback TCP worker pool.
  static Future<Map<String, int>> pingAllTcpFallback(
    List<VpnConfig> configs, {
    int timeoutMs = 3500,
    int concurrency = 12,
    void Function(String configId, int pingMs, int completed, int total)?
        onResult,
    bool Function()? isCancelled,
  }) async {
    final results = <String, int>{};
    if (configs.isEmpty) return results;

    var nextIndex = 0;
    var completed = 0;
    final total = configs.length;
    final workerCount = concurrency.clamp(1, 16);

    Future<void> worker() async {
      while (true) {
        if (isCancelled != null && isCancelled()) return;
        final current = nextIndex;
        if (current >= total) return;
        nextIndex++;

        final cfg = configs[current];
        final ms = await tcpPing(cfg.server, cfg.port, timeoutMs: timeoutMs);
        results[cfg.id] = ms;
        completed++;
        onResult?.call(cfg.id, ms, completed, total);
      }
    }

    await Future.wait(List.generate(workerCount, (_) => worker()));
    return results;
  }
}
