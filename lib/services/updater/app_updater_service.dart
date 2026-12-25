import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../core/constants/app_constants.dart';

class AppUpdateInfo {
  final String currentVersion;
  final String latestVersion;
  final bool hasUpdate;
  final String releaseNotes;
  final String releasePageUrl;
  final String? directAssetUrl;
  final String? assetName;
  final int assetSizeBytes;
  final DateTime? publishedAt;

  const AppUpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.hasUpdate,
    required this.releaseNotes,
    required this.releasePageUrl,
    this.directAssetUrl,
    this.assetName,
    this.assetSizeBytes = 0,
    this.publishedAt,
  });
}

enum InstallOutcome {
  launchedInstaller,
  permissionRequired,
  openedReleasePage,
  failed,
}

class AppUpdaterService {
  static const MethodChannel _channel = MethodChannel(AppConstants.channelName);
  final http.Client _client;

  AppUpdaterService({http.Client? client}) : _client = client ?? http.Client();

  Future<String> getInstalledVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.trim().isNotEmpty) return info.version.trim();
    } catch (_) {}
    return AppConstants.appVersion;
  }

  Future<String> _getDeviceAbi() async {
    if (!Platform.isAndroid) return 'windows';
    try {
      final abi = await _channel.invokeMethod<String>('getDeviceAbi');
      if (abi != null && abi.isNotEmpty) return abi.toLowerCase();
    } catch (_) {}
    return 'universal';
  }

  Future<AppUpdateInfo> checkForUpdate({String? currentVersionOverride}) async {
    final currentVersion =
        currentVersionOverride ?? await getInstalledVersion();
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

    final assets = (data['assets'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();

    final picked = await _pickBestAsset(assets);

    return AppUpdateInfo(
      currentVersion: currentVersion,
      latestVersion: tag,
      hasUpdate: isNewerVersion(latest: tag, current: currentVersion),
      releaseNotes: body,
      releasePageUrl: htmlUrl,
      directAssetUrl: picked?.$1,
      assetName: picked?.$2,
      assetSizeBytes: picked?.$3 ?? 0,
      publishedAt:
          publishedRaw != null ? DateTime.tryParse(publishedRaw)?.toLocal() : null,
    );
  }

  Future<(String, String, int)?> _pickBestAsset(
    List<Map<String, dynamic>> assets,
  ) async {
    if (assets.isEmpty) return null;

    if (Platform.isWindows) {
      // Prefer .exe installer if present, else portable windows-x64.zip
      for (final ext in ['.exe', '.zip']) {
        for (final a in assets) {
          final name = (a['name'] as String? ?? '');
          final lower = name.toLowerCase();
          final url = a['browser_download_url'] as String?;
          final size = (a['size'] as num?)?.toInt() ?? 0;
          if (url != null && lower.contains('windows') && lower.endsWith(ext)) {
            return (url, name, size);
          }
        }
      }
      return null;
    }

    if (Platform.isAndroid) {
      final abi = await _getDeviceAbi();
      // 1. Exact ABI match (arm64-v8a or armeabi-v7a)
      for (final a in assets) {
        final name = (a['name'] as String? ?? '');
        final lower = name.toLowerCase();
        final url = a['browser_download_url'] as String?;
        final size = (a['size'] as num?)?.toInt() ?? 0;
        if (url != null && lower.endsWith('.apk') && lower.contains(abi)) {
          return (url, name, size);
        }
      }
      // 2. Universal APK fallback
      for (final a in assets) {
        final name = (a['name'] as String? ?? '');
        final lower = name.toLowerCase();
        final url = a['browser_download_url'] as String?;
        final size = (a['size'] as num?)?.toInt() ?? 0;
        if (url != null && lower.endsWith('.apk') && lower.contains('universal')) {
          return (url, name, size);
        }
      }
      // 3. Any APK
      for (final a in assets) {
        final name = (a['name'] as String? ?? '');
        final lower = name.toLowerCase();
        final url = a['browser_download_url'] as String?;
        final size = (a['size'] as num?)?.toInt() ?? 0;
        if (url != null && lower.endsWith('.apk')) {
          return (url, name, size);
        }
      }
    }

    return null;
  }

  /// Streams the release binary to local storage while emitting real-time progress.
  Future<File> downloadUpdate(
    AppUpdateInfo info, {
    required void Function(int receivedBytes, int totalBytes) onProgress,
    required bool Function() isCancelled,
  }) async {
    final url = info.directAssetUrl;
    if (url == null || url.isEmpty) {
      throw Exception('No downloadable installer found in latest release.');
    }

    Directory dir;
    if (Platform.isAndroid) {
      final extDirs = await getExternalCacheDirectories();
      dir = (extDirs != null && extDirs.isNotEmpty)
          ? extDirs.first
          : await getTemporaryDirectory();
    } else {
      dir = await getTemporaryDirectory();
    }
    final updateDir = Directory(p.join(dir.path, 'arsin_updates'));
    if (!await updateDir.exists()) {
      await updateDir.create(recursive: true);
    }

    final fileName = info.assetName ??
        (Platform.isAndroid
            ? 'ArsinFreeNet-v${info.latestVersion}.apk'
            : 'ArsinFreeNet-v${info.latestVersion}-windows-x64.zip');
    final outFile = File(p.join(updateDir.path, fileName));
    if (await outFile.exists()) {
      await outFile.delete();
    }

    final request = http.Request('GET', Uri.parse(url));
    request.headers['User-Agent'] =
        '${AppConstants.appName}/${info.currentVersion}';

    final response = await _client.send(request);
    if (response.statusCode != 200) {
      throw Exception('Download failed (HTTP ${response.statusCode})');
    }

    final totalBytes =
        response.contentLength ?? (info.assetSizeBytes > 0 ? info.assetSizeBytes : 0);
    var received = 0;

    final sink = outFile.openWrite();
    try {
      await for (final chunk in response.stream) {
        if (isCancelled()) {
          await sink.close();
          if (await outFile.exists()) await outFile.delete();
          throw Exception('Download cancelled');
        }
        sink.add(chunk);
        received += chunk.length;
        onProgress(received, totalBytes);
      }
      await sink.flush();
    } finally {
      await sink.close();
    }

    return outFile;
  }

  /// Launches the OS installer for the downloaded update file and closes the
  /// running app completely so Windows & Android upgrades never fail on locked files.
  Future<InstallOutcome> installDownloadedUpdate(File file) async {
    if (Platform.isAndroid) {
      try {
        final status = await _channel.invokeMethod<String>(
          'installApk',
          {'path': file.path},
        );
        if (status == 'permission_required') {
          return InstallOutcome.permissionRequired;
        }
        if (status == 'launched') {
          // Close the running app cleanly so Android PackageInstaller upgrades seamlessly
          Future<void>.delayed(const Duration(milliseconds: 450), () async {
            try {
              await _channel.invokeMethod<void>('exitApp');
            } catch (_) {}
          });
          return InstallOutcome.launchedInstaller;
        }
        return InstallOutcome.failed;
      } catch (_) {
        return InstallOutcome.failed;
      }
    }

    if (Platform.isWindows) {
      return _installWindowsUpdate(file);
    }

    return InstallOutcome.failed;
  }

  Future<InstallOutcome> _installWindowsUpdate(File downloadedFile) async {
    final lower = downloadedFile.path.toLowerCase();
    if (lower.endsWith('.exe')) {
      // Launch real Inno Setup Windows installer with force-close & exit immediately
      await Process.start(
        downloadedFile.path,
        const [
          '/SILENT',
          '/CLOSEAPPLICATIONS',
          '/FORCECLOSEAPPLICATIONS',
          '/RESTARTAPPLICATIONS',
          '/NORESTART',
        ],
        mode: ProcessStartMode.detached,
      );
      Future<void>.delayed(const Duration(milliseconds: 350), () => exit(0));
      return InstallOutcome.launchedInstaller;
    }

    if (lower.endsWith('.zip')) {
      final exePath = Platform.resolvedExecutable;
      final appDir = p.dirname(exePath);
      final exeName = p.basename(exePath);
      final tempDir = await getTemporaryDirectory();
      final stageDir = p.join(tempDir.path, 'arsin_update_stage');
      final scriptPath = p.join(tempDir.path, 'arsin_apply_update.ps1');

      final psScript = '''
\$ErrorActionPreference = 'SilentlyContinue'
Start-Sleep -Seconds 2
Stop-Process -Name 'sing-box' -Force
for (\$i = 0; \$i -lt 30; \$i++) {
  if (-not (Get-Process -Id $pid -ErrorAction SilentlyContinue)) { break }
  Start-Sleep -Milliseconds 400
}
Start-Sleep -Milliseconds 500
if (Test-Path "$stageDir") { Remove-Item -Recurse -Force "$stageDir" }
Expand-Archive -Path "${downloadedFile.path}" -DestinationPath "$stageDir" -Force
Copy-Item -Path "$stageDir\\*" -Destination "$appDir" -Recurse -Force
Start-Process -FilePath "${p.join(appDir, exeName)}"
Remove-Item -Recurse -Force "$stageDir"
''';

      await File(scriptPath).writeAsString(psScript, flush: true);
      await Process.start(
        'powershell.exe',
        [
          '-NoProfile',
          '-ExecutionPolicy',
          'Bypass',
          '-WindowStyle',
          'Hidden',
          '-File',
          scriptPath,
        ],
        mode: ProcessStartMode.detached,
      );
      Future<void>.delayed(const Duration(milliseconds: 600), () => exit(0));
      return InstallOutcome.launchedInstaller;
    }

    return InstallOutcome.failed;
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
