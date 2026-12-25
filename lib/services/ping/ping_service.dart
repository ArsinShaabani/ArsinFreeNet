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

  static const String _fallbackProbeUrl = 'http://www.gstatic.com/generate_204';

  /// Fallback TCP handshake check (ONLY used when sing-box binary is completely unavailable).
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

  /// Measures REAL end-to-end HTTP delay through a sing-box Clash API outbound.
  /// When [warmSample] is true (used for single-config / active server checks),
  /// runs a fast follow-up probe to eliminate cold TLS handshake spikes and return
  /// accurate steady-state latency!
  static Future<int> clashApiUrlTest({
    required int clashApiPort,
    required String testUrl,
    int timeoutMs = 4500,
    String proxyTag = 'proxy',
    bool warmSample = false,
  }) async {
    var first = await _singleClashDelay(
      clashApiPort: clashApiPort,
      testUrl: testUrl,
      timeoutMs: timeoutMs,
      proxyTag: proxyTag,
    );

    // Retry once against secondary 204 endpoint if primary URL returned transient failure
    if (first <= 0 && testUrl != _fallbackProbeUrl) {
      first = await _singleClashDelay(
        clashApiPort: clashApiPort,
        testUrl: _fallbackProbeUrl,
        timeoutMs: timeoutMs,
        proxyTag: proxyTag,
      );
    }

    if (first <= 0) return -1;
    if (!warmSample) return first;

    // Second warm probe removes cold-start TLS/QUIC handshake inflation
    final second = await _singleClashDelay(
      clashApiPort: clashApiPort,
      testUrl: testUrl,
      timeoutMs: timeoutMs,
      proxyTag: proxyTag,
    );
    if (second > 0) {
      return second < first ? second : ((first + second) ~/ 2);
    }
    return first;
  }

  static Future<int> _singleClashDelay({
    required int clashApiPort,
    required String testUrl,
    required int timeoutMs,
    required String proxyTag,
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

  /// Runs 100% REAL end-to-end URL-test pings across configs using chunked ephemeral
  /// `sing-box` cores with strict pre-validation & controlled concurrency (`<= 6`) so:
  /// - Malformed configs never crash the batch core or cause silent TCP fallback lies!
  /// - Network congestion / jitter does not artificially inflate ping numbers!
  static Future<Map<String, int>> pingAllReal({
    required List<VpnConfig> configs,
    required AppSettings settings,
    required VpnEngine engine,
    int testApiPort = AppConstants.defaultPingTestApiPort,
    bool warmSample = false,
    void Function(String configId, int pingMs, int completed, int total)?
        onResult,
    bool Function()? isCancelled,
  }) async {
    final results = <String, int>{};
    if (configs.isEmpty) return results;

    final total = configs.length;
    var completed = 0;

    // Separate valid vs invalid configs upfront
    final validConfigs = <VpnConfig>[];
    for (final cfg in configs) {
      if (SingBoxConfigBuilder.isValidForSingBox(cfg)) {
        validConfigs.add(cfg);
      } else {
        results[cfg.id] = -1;
        completed++;
        onResult?.call(cfg.id, -1, completed, total);
      }
    }

    if (validConfigs.isEmpty) return results;

    // Process in chunks of 35 so sing-box startup stays instant (<150ms) and isolated
    const chunkSize = 35;
    final workerCount = settings.pingConcurrency.clamp(1, 6);

    for (var offset = 0; offset < validConfigs.length; offset += chunkSize) {
      if (isCancelled != null && isCancelled()) break;
      final end = (offset + chunkSize).clamp(0, validConfigs.length);
      final chunk = validConfigs.sublist(offset, end);

      final batch = SingBoxConfigBuilder.buildBatchPingConfig(
        configs: chunk,
        settings: settings,
        testApiPort: testApiPort,
      );

      final started = await engine.startPingTestCore(
        configJson: batch.configJson,
        apiPort: testApiPort,
      );

      if (!started) {
        // Only fall back to TCP if core binary is truly absent (e.g. dev/unit test)
        final hasWindowsCore =
            Platform.isWindows && (await engine.findWindowsCoreBinary()) != null;
        if (!hasWindowsCore && !Platform.isAndroid) {
          final fallback = await pingAllTcpFallback(
            chunk,
            timeoutMs: settings.pingTimeoutMs,
            concurrency: workerCount,
            onResult: (id, ms, _, __) {
              completed++;
              onResult?.call(id, ms, completed, total);
            },
            isCancelled: isCancelled,
          );
          results.addAll(fallback);
        } else {
          // Core binary exists but chunk failed to load — mark chunk failed honestly
          for (final cfg in chunk) {
            results[cfg.id] = -1;
            completed++;
            onResult?.call(cfg.id, -1, completed, total);
          }
        }
        continue;
      }

      try {
        var nextIndex = 0;

        Future<void> worker() async {
          while (true) {
            if (isCancelled != null && isCancelled()) return;
            final current = nextIndex;
            if (current >= chunk.length) return;
            nextIndex++;

            final cfg = chunk[current];
            final tag = batch.configIdToTag[cfg.id];
            var ms = -1;
            if (tag != null) {
              ms = await clashApiUrlTest(
                clashApiPort: testApiPort,
                testUrl: settings.connectionTestUrl,
                timeoutMs: settings.pingTimeoutMs,
                proxyTag: tag,
                warmSample: warmSample || chunk.length == 1,
              );
            }
            results[cfg.id] = ms;
            completed++;
            onResult?.call(cfg.id, ms, completed, total);
          }
        }

        await Future.wait(List.generate(workerCount, (_) => worker()));
      } finally {
        await engine.stopPingTestCore();
      }
    }

    return results;
  }

  /// Fallback TCP worker pool (only used if sing-box binary is unavailable).
  static Future<Map<String, int>> pingAllTcpFallback(
    List<VpnConfig> configs, {
    int timeoutMs = 3500,
    int concurrency = 6,
    void Function(String configId, int pingMs, int completed, int total)?
        onResult,
    bool Function()? isCancelled,
  }) async {
    final results = <String, int>{};
    if (configs.isEmpty) return results;

    var nextIndex = 0;
    var completed = 0;
    final total = configs.length;
    final workerCount = concurrency.clamp(1, 10);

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
