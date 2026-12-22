class AppConstants {
  AppConstants._();

  static const String appName = 'ArsinFreeNet';
  static const String appVersion = '1.0.0';
  static const int appBuildNumber = 1;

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

  // Network & safety limits (keeps low-RAM Android TV boxes smooth)
  static const int defaultMaxDownloadBytes = 2 * 1024 * 1024; // 2 MB cap per sub
  static const int defaultMaxConfigsPerSub = 500;
  static const int defaultMixedPort = 12334;
  static const int defaultClashApiPort = 19090;
  static const String defaultTestUrl = 'https://www.gstatic.com/generate_204';
  static const String defaultRemoteDns = 'https://1.1.1.1/dns-query';
  static const String defaultDirectDns = '1.1.1.1';
  static const String channelName = 'ir.arsinfreenet.vpn/core';
}
