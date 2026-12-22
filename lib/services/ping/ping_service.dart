import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../../models/vpn_config.dart';

class PingService {
  PingService._();

  /// Performs a fast TCP handshake latency measurement to server:port.
  /// Returns latency in milliseconds, or -1 if unreachable/timed out.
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

  /// Measures real end-to-end URL delay through the active sing-box Clash API.
  static Future<int> clashApiUrlTest({
    required int clashApiPort,
    required String testUrl,
    int timeoutMs = 5000,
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

  /// Tests a list of configs concurrently with bounded worker pool and emits
  /// progress callbacks so UI stays 60fps smooth on mobile & Android TV.
  static Future<Map<String, int>> pingAll(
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
    final workerCount = concurrency.clamp(1, 24);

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
