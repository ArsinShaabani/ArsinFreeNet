import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../../core/constants/app_constants.dart';
import '../../models/app_settings.dart';
import '../../models/vpn_config.dart';
import '../singbox/singbox_config_builder.dart';
import '../vpn/vpn_engine.dart';

/// Scope selector for batch Download/Upload speed testing.
enum SpeedTestFilter {
  /// Test every config in the subscription.
  all,

  /// Test only configs with low/good ping (>0ms and <=600ms).
  goodPing,

  /// Test all reachable configs that returned any valid ping (>0ms).
  allPinged,
}

class ConfigSpeedResult {
  final String configId;
  final double downloadMbps; // -1 = failed
  final double uploadMbps; // -1 = failed
  final bool isWorking;

  const ConfigSpeedResult({
    required this.configId,
    required this.downloadMbps,
    required this.uploadMbps,
    required this.isWorking,
  });

  /// Composite throughput score for ranking verified configs.
  double get score {
    if (!isWorking) return -1;
    final down = downloadMbps > 0 ? downloadMbps : 0;
    final up = uploadMbps > 0 ? uploadMbps : 0;
    return down * 0.75 + up * 0.25;
  }
}

/// Real end-to-end Download & Upload speed tester powered by sing-box.
/// Sends actual HTTP download & upload payloads through the proxy tunnel so users
/// know with 100% certainty which configs truly deliver real internet throughput!
class SpeedTestService {
  SpeedTestService._();

  // Lightweight, CDN-backed global speed test endpoints (1.5 MB down / 512 KB up)
  static const List<String> _downloadUrls = [
    'https://speed.cloudflare.com/__down?bytes=1500000',
    'http://speed.cloudflare.com/__down?bytes=1500000',
    'http://cachefly.cachefly.net/1mb.test',
  ];

  static const List<String> _uploadUrls = [
    'https://speed.cloudflare.com/__up',
    'http://speed.cloudflare.com/__up',
  ];

  static final Uint8List _uploadPayload = Uint8List.fromList(
    List<int>.generate(512 * 1024, (i) => (i * 31) & 0xFF),
  );

  /// Filters a list of configs according to the user's chosen speed-test scope.
  static List<VpnConfig> filterConfigs(
    List<VpnConfig> configs,
    SpeedTestFilter filter,
  ) {
    switch (filter) {
      case SpeedTestFilter.all:
        return List<VpnConfig>.from(configs);
      case SpeedTestFilter.goodPing:
        return configs.where((c) => c.hasGoodPing).toList();
      case SpeedTestFilter.allPinged:
        return configs.where((c) => c.hasAnyPing).toList();
    }
  }

  /// Measures REAL Download & Upload speed (in Mbps) through a local HTTP/SOCKS5
  /// proxy running at `127.0.0.1:<proxyPort>`.
  static Future<ConfigSpeedResult> measureThroughProxy({
    required String configId,
    required int proxyPort,
    Duration timeout = const Duration(seconds: 7),
  }) async {
    final downMbps = await _measureDownloadMbps(
      proxyPort: proxyPort,
      timeout: timeout,
    );
    // If download completely failed, don't waste time uploading on a dead tunnel
    if (downMbps <= 0) {
      return ConfigSpeedResult(
        configId: configId,
        downloadMbps: -1,
        uploadMbps: -1,
        isWorking: false,
      );
    }

    final upMbps = await _measureUploadMbps(
      proxyPort: proxyPort,
      timeout: timeout,
    );

    return ConfigSpeedResult(
      configId: configId,
      downloadMbps: downMbps,
      uploadMbps: upMbps,
      isWorking: downMbps >= 0.05,
    );
  }

  static Future<double> _measureDownloadMbps({
    required int proxyPort,
    required Duration timeout,
  }) async {
    for (final rawUrl in _downloadUrls) {
      HttpClient? client;
      try {
        client = HttpClient();
        client.connectionTimeout = const Duration(seconds: 5);
        client.badCertificateCallback = (_, __, ___) => true;
        client.findProxy = (_) => 'PROXY 127.0.0.1:$proxyPort';

        final req = await client.getUrl(Uri.parse(rawUrl)).timeout(timeout);
        req.headers.set(HttpHeaders.userAgentHeader, 'ArsinFreeNet-SpeedTest');
        final res = await req.close().timeout(timeout);
        if (res.statusCode < 200 || res.statusCode >= 400) {
          continue;
        }

        final sw = Stopwatch()..start();
        var totalBytes = 0;
        const maxTestMs = 4500;

        await for (final chunk in res.timeout(const Duration(seconds: 5))) {
          totalBytes += chunk.length;
          if (sw.elapsedMilliseconds >= maxTestMs ||
              totalBytes >= 1500000) {
            break;
          }
        }
        sw.stop();

        if (totalBytes >= 16 * 1024 && sw.elapsedMilliseconds > 0) {
          final seconds = sw.elapsedMilliseconds / 1000.0;
          final mbps = (totalBytes * 8.0) / (seconds * 1000000.0);
          return double.parse(mbps.toStringAsFixed(2));
        }
      } catch (_) {
        // Try next mirror URL
      } finally {
        client?.close(force: true);
      }
    }
    return -1;
  }

  static Future<double> _measureUploadMbps({
    required int proxyPort,
    required Duration timeout,
  }) async {
    for (final rawUrl in _uploadUrls) {
      HttpClient? client;
      try {
        client = HttpClient();
        client.connectionTimeout = const Duration(seconds: 5);
        client.badCertificateCallback = (_, __, ___) => true;
        client.findProxy = (_) => 'PROXY 127.0.0.1:$proxyPort';

        final req = await client.postUrl(Uri.parse(rawUrl)).timeout(timeout);
        req.headers.set(HttpHeaders.contentTypeHeader, 'application/octet-stream');
        req.contentLength = _uploadPayload.length;

        final sw = Stopwatch()..start();
        req.add(_uploadPayload);
        await req.flush().timeout(timeout);
        final res = await req.close().timeout(timeout);
        await res.drain<void>().timeout(const Duration(seconds: 3));
        sw.stop();

        if (res.statusCode >= 200 &&
            res.statusCode < 400 &&
            sw.elapsedMilliseconds > 0) {
          final seconds = sw.elapsedMilliseconds / 1000.0;
          final mbps = (_uploadPayload.length * 8.0) / (seconds * 1000000.0);
          return double.parse(mbps.toStringAsFixed(2));
        }
      } catch (_) {
        // Try next upload endpoint
      } finally {
        client?.close(force: true);
      }
    }
    return -1;
  }

  /// Runs real Download & Upload speed tests across a list of configs using ONE
  /// ephemeral sing-box process with a Clash API `selector` (`speed-select`).
  static Future<Map<String, ConfigSpeedResult>> testBatch({
    required List<VpnConfig> configs,
    required AppSettings settings,
    required VpnEngine engine,
    int proxyPort = AppConstants.defaultSpeedTestProxyPort,
    int apiPort = AppConstants.defaultSpeedTestApiPort,
    String? bindInterface,
    String? bindIpv4,
    void Function(
      ConfigSpeedResult result,
      VpnConfig config,
      int completed,
      int total,
    )? onResult,
    bool Function()? isCancelled,
  }) async {
    final results = <String, ConfigSpeedResult>{};
    if (configs.isEmpty) return results;

    final batch = SingBoxConfigBuilder.buildBatchSpeedTestConfig(
      configs: configs,
      settings: settings,
      proxyPort: proxyPort,
      apiPort: apiPort,
      bindInterface: bindInterface,
      bindIpv4: bindIpv4,
    );

    final started = await engine.startPingTestCore(
      configJson: batch.configJson,
      apiPort: apiPort,
    );
    if (!started) return results;

    try {
      final total = configs.length;
      for (var i = 0; i < total; i++) {
        if (isCancelled != null && isCancelled()) break;

        final cfg = configs[i];
        final tag = batch.configIdToTag[cfg.id];
        ConfigSpeedResult result;

        if (tag == null) {
          result = ConfigSpeedResult(
            configId: cfg.id,
            downloadMbps: -1,
            uploadMbps: -1,
            isWorking: false,
          );
        } else {
          final switched = await _switchSelectorOutbound(
            apiPort: apiPort,
            outboundTag: tag,
          );
          if (!switched) {
            result = ConfigSpeedResult(
              configId: cfg.id,
              downloadMbps: -1,
              uploadMbps: -1,
              isWorking: false,
            );
          } else {
            result = await measureThroughProxy(
              configId: cfg.id,
              proxyPort: proxyPort,
            );
          }
        }

        results[cfg.id] = result;
        onResult?.call(result, cfg, i + 1, total);
      }
      return results;
    } finally {
      await engine.stopPingTestCore();
    }
  }

  static Future<bool> _switchSelectorOutbound({
    required int apiPort,
    required String outboundTag,
  }) async {
    try {
      final res = await http
          .put(
            Uri.parse('http://127.0.0.1:$apiPort/proxies/speed-select'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'name': outboundTag}),
          )
          .timeout(const Duration(seconds: 2));
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      return false;
    }
  }
}
