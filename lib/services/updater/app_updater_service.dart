import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../../core/constants/app_constants.dart';

class AppUpdateInfo {
  final String currentVersion;
  final String latestVersion;
  final bool hasUpdate;
  final String releaseNotes;
  final String releasePageUrl;
  final String? directAssetUrl;
  final String? assetName;
  final DateTime? publishedAt;

  const AppUpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.hasUpdate,
    required this.releaseNotes,
    required this.releasePageUrl,
    this.directAssetUrl,
    this.assetName,
    this.publishedAt,
  });
}

class AppUpdaterService {
  final http.Client _client;

  AppUpdaterService({http.Client? client}) : _client = client ?? http.Client();

  Future<AppUpdateInfo> checkForUpdate({
    String currentVersion = AppConstants.appVersion,
  }) async {
    final response = await _client.get(
      Uri.parse(AppConstants.githubReleasesApi),
      headers: {
        'User-Agent': '${AppConstants.appName}/$currentVersion',
        'Accept': 'application/vnd.github+json',
      },
    ).timeout(const Duration(seconds: 12));

    if (response.statusCode == 404) {
      return AppUpdateInfo(
        currentVersion: currentVersion,
        latestVersion: currentVersion,
        hasUpdate: false,
        releaseNotes: '',
        releasePageUrl: '${AppConstants.githubRepoUrl}/releases',
      );
    }

    if (response.statusCode != 200) {
      throw Exception('Update check failed (HTTP ${response.statusCode})');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final tag = (data['tag_name'] as String? ?? currentVersion)
        .replaceFirst(RegExp(r'^v'), '');
    final htmlUrl =
        data['html_url'] as String? ?? '${AppConstants.githubRepoUrl}/releases';
    final body = data['body'] as String? ?? '';
    final publishedRaw = data['published_at'] as String?;

    String? assetUrl;
    String? assetName;
    final assets = (data['assets'] as List<dynamic>? ?? []);
    for (final a in assets.whereType<Map<String, dynamic>>()) {
      final name = (a['name'] as String? ?? '').toLowerCase();
      final url = a['browser_download_url'] as String?;
      if (url == null) continue;
      if (Platform.isWindows &&
          (name.contains('windows') &&
              (name.endsWith('.zip') || name.endsWith('.exe')))) {
        assetUrl = url;
        assetName = a['name'] as String?;
        break;
      }
      if (Platform.isAndroid && name.endsWith('.apk')) {
        if (name.contains('universal') || assetUrl == null) {
          assetUrl = url;
          assetName = a['name'] as String?;
          if (name.contains('universal')) break;
        }
      }
    }

    return AppUpdateInfo(
      currentVersion: currentVersion,
      latestVersion: tag,
      hasUpdate: isNewerVersion(latest: tag, current: currentVersion),
      releaseNotes: body,
      releasePageUrl: htmlUrl,
      directAssetUrl: assetUrl,
      assetName: assetName,
      publishedAt:
          publishedRaw != null ? DateTime.tryParse(publishedRaw)?.toLocal() : null,
    );
  }

  static bool isNewerVersion({
    required String latest,
    required String current,
  }) {
    final l = _parseSemver(latest);
    final c = _parseSemver(current);
    for (var i = 0; i < 3; i++) {
      if (l[i] > c[i]) return true;
      if (l[i] < c[i]) return false;
    }
    return false;
  }

  static List<int> _parseSemver(String raw) {
    final clean = raw.split('+').first.split('-').first.replaceFirst('v', '');
    final parts = clean.split('.');
    return List.generate(
      3,
      (i) => i < parts.length ? (int.tryParse(parts[i]) ?? 0) : 0,
    );
  }
}
