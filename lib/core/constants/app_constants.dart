class AppConstants {
  AppConstants._();

  static const String appName = 'ArsinFreeNet';
  static const String appVersion = '1.3.0';
  static const int appBuildNumber = 4;

  // Project GitHub repository for self-upgrade & community links
  static const String githubOwner = 'ArsinShaabani';
  static const String githubRepo = 'ArsinFreeNet';
  static const String githubRepoUrl =
      'https://github.com/$githubOwner/$githubRepo';
  static const String githubReleasesApi =
      'https://api.github.com/repos/$githubOwner/$githubRepo/releases/latest';

  // Upstream live subscription catalog repository (goida-vpn-configs)
  static const String defaultCatalogOwner = 'aneek0';
  static const String defaultCatalogRepo = 'goida-vpn-configs';
  static const String defaultCatalogBranch = 'main';
  static const String defaultCatalogRepoUrl =
      'https://github.com/$defaultCatalogOwner/$defaultCatalogRepo';
  static const String defaultCatalogReadmeRawUrl =
      'https://raw.githubusercontent.com/$defaultCatalogOwner/$defaultCatalogRepo/$defaultCatalogBranch/README.md';
  static const String defaultCatalogRepoApiUrl =
      'https://api.github.com/repos/$defaultCatalogOwner/$defaultCatalogRepo';
  static const String defaultCatalogMirrorBaseUrl =
      'https://raw.githubusercontent.com/$defaultCatalogOwner/$defaultCatalogRepo/$defaultCatalogBranch/githubmirror';

  // Official sing-box core release metadata
  static const String singBoxVersion = '1.14.10';
  static const String singBoxWindowsDownloadUrl =
      'https://github.com/SagerNet/sing-box/releases/download/v$singBoxVersion/sing-box-$singBoxVersion-windows-amd64.zip';

  // Network & safety limits (100 configs default for fast real URL-test ping & low RAM)
  static const int defaultMaxDownloadBytes = 1536 * 1024; // 1.5 MB stream cap
  static const int defaultMaxConfigsPerSub = 100;
  static const int defaultMixedPort = 12334;
  static const int defaultClashApiPort = 19090;
  static const int defaultPingTestApiPort = 19199;
  static const int defaultSpeedTestProxyPort = 19205;
  static const int defaultSpeedTestApiPort = 19206;
  static const String defaultTestUrl =
      'http://captive.apple.com/hotspot-detect.html';
  static const String defaultRemoteDns = 'tcp://8.8.8.8';
  // Reliable direct DNS IP (never fails on Android where /etc/resolv.conf is absent)
  static const String defaultDirectDns = '8.8.8.8';
  static const String channelName = 'ir.arsinfreenet.vpn/core';
}
