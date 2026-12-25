import '../core/constants/app_constants.dart';

enum ServiceMode { vpn, systemProxy, proxyOnly }

enum AppUiMode { unselected, simple, advanced }

enum RegionPreset { iran, russia, china, global }

enum AppThemeOption { dark, amoled, light, system }

enum Ipv6Mode { disable, enable, prefer }

enum TunStackMode { mixed, system, gvisor }

enum DnsDomainStrategy { preferIpv4, ipv4Only, preferIpv6, ipv6Only }

extension DnsDomainStrategyExt on DnsDomainStrategy {
  String get singBoxValue {
    switch (this) {
      case DnsDomainStrategy.preferIpv4:
        return 'prefer_ipv4';
      case DnsDomainStrategy.ipv4Only:
        return 'ipv4_only';
      case DnsDomainStrategy.preferIpv6:
        return 'prefer_ipv6';
      case DnsDomainStrategy.ipv6Only:
        return 'ipv6_only';
    }
  }
}

class AppSettings {
  final String languageCode; // 'fa' or 'en'
  final AppUiMode uiMode;
  final bool rememberModeOnStart;
  final AppThemeOption themeMode;
  final RegionPreset region;
  final ServiceMode serviceMode;
  final bool autoConnectOnStart;
  final bool tvModeOverride;

  // General (Hiddify-style)
  final bool reduceAnimations;
  final bool autoCheckIp;
  final bool startOnLogin;
  final bool startMinimized;
  final bool minimizeToTrayOnClose;
  final bool minimizeToTrayOnMinimize;
  final bool memoryLimit;
  final int urlTestIntervalMinutes;
  final bool useSystemTls;

  // Routing & GeoLocation rules
  final bool bypassLan;
  final bool bypassMicrosoft;
  final bool bypassLocalRegion; // Iran sites + GeoIP/GeoSite direct
  final bool blockAds; // Ads & malware reject
  final bool enableGeoRuleSets;
  final bool blockQuic;
  final Ipv6Mode ipv6Mode;

  // DNS options
  final String remoteDns;
  final DnsDomainStrategy remoteDnsStrategy;
  final String directDns;
  final DnsDomainStrategy directDnsStrategy;
  final bool enableFakeDns;

  // Inbound & Local Proxy
  final int mixedPort;
  final bool keepLocalProxyInVpn;
  final bool localProxyAuth;
  final int clashApiPort;
  final bool strictRoute;
  final TunStackMode tunStack;
  final int tunMtu;

  // Smart LAN VPN Sharing
  final bool enableLanShare;
  final int lanSharePort;
  final bool lanShareAuthEnabled;
  final String lanShareUsername;
  final String lanSharePassword;
  final bool enableDirectPort;
  final int directPort;

  // TLS Tricks (Iran anti-censorship)
  final bool enableTlsFragment;
  final String tlsFragmentSize;
  final String tlsFragmentSleep;
  final bool enableMixedSniCase;
  final bool enableTlsPadding;

  // Auto-select & Ping
  final String connectionTestUrl;
  final int pingTimeoutMs;
  final int pingConcurrency;
  final bool autoSortByPing;

  // Subscription & Catalog
  final String catalogOwner;
  final String catalogRepo;
  final String catalogBranch;
  final int autoUpdateHours;
  final int maxConfigsPerSub;

  // Advanced
  final String logLevel;

  const AppSettings({
    this.languageCode = 'fa',
    this.uiMode = AppUiMode.unselected,
    this.rememberModeOnStart = false,
    this.themeMode = AppThemeOption.dark,
    this.region = RegionPreset.iran,
    this.serviceMode = ServiceMode.vpn,
    this.autoConnectOnStart = false,
    this.tvModeOverride = false,
    this.reduceAnimations = false,
    this.autoCheckIp = true,
    this.startOnLogin = false,
    this.startMinimized = false,
    this.minimizeToTrayOnClose = true,
    this.minimizeToTrayOnMinimize = true,
    this.memoryLimit = false,
    this.urlTestIntervalMinutes = 10,
    this.useSystemTls = true,
    this.bypassLan = true,
    this.bypassMicrosoft = true,
    this.bypassLocalRegion = true,
    this.blockAds = true,
    this.enableGeoRuleSets = false,
    this.blockQuic = false,
    this.ipv6Mode = Ipv6Mode.disable,
    this.remoteDns = 'tcp://8.8.8.8',
    this.remoteDnsStrategy = DnsDomainStrategy.preferIpv4,
    this.directDns = AppConstants.defaultDirectDns,
    this.directDnsStrategy = DnsDomainStrategy.preferIpv4,
    this.enableFakeDns = false,
    this.mixedPort = AppConstants.defaultMixedPort,
    this.keepLocalProxyInVpn = true,
    this.localProxyAuth = false,
    this.clashApiPort = AppConstants.defaultClashApiPort,
    this.strictRoute = true,
    this.tunStack = TunStackMode.mixed,
    this.tunMtu = 9000,
    this.enableLanShare = false,
    this.lanSharePort = 12338,
    this.lanShareAuthEnabled = false,
    this.lanShareUsername = 'arsin',
    this.lanSharePassword = '',
    this.enableDirectPort = false,
    this.directPort = 12337,
    this.enableTlsFragment = false,
    this.tlsFragmentSize = '10-30',
    this.tlsFragmentSleep = '10-20',
    this.enableMixedSniCase = false,
    this.enableTlsPadding = false,
    this.connectionTestUrl = AppConstants.defaultTestUrl,
    this.pingTimeoutMs = 5000,
    this.pingConcurrency = 6,
    this.autoSortByPing = true,
    this.catalogOwner = AppConstants.defaultCatalogOwner,
    this.catalogRepo = AppConstants.defaultCatalogRepo,
    this.catalogBranch = AppConstants.defaultCatalogBranch,
    this.autoUpdateHours = 6,
    this.maxConfigsPerSub = AppConstants.defaultMaxConfigsPerSub,
    this.logLevel = 'info',
  });

  bool get isPersian => languageCode == 'fa';

  AppSettings copyWith({
    String? languageCode,
    AppUiMode? uiMode,
    bool? rememberModeOnStart,
    AppThemeOption? themeMode,
    RegionPreset? region,
    ServiceMode? serviceMode,
    bool? autoConnectOnStart,
    bool? tvModeOverride,
    bool? reduceAnimations,
    bool? autoCheckIp,
    bool? startOnLogin,
    bool? startMinimized,
    bool? minimizeToTrayOnClose,
    bool? minimizeToTrayOnMinimize,
    bool? memoryLimit,
    int? urlTestIntervalMinutes,
    bool? useSystemTls,
    bool? bypassLan,
    bool? bypassMicrosoft,
    bool? bypassLocalRegion,
    bool? blockAds,
    bool? enableGeoRuleSets,
    bool? blockQuic,
    Ipv6Mode? ipv6Mode,
    String? remoteDns,
    DnsDomainStrategy? remoteDnsStrategy,
    String? directDns,
    DnsDomainStrategy? directDnsStrategy,
    bool? enableFakeDns,
    int? mixedPort,
    bool? keepLocalProxyInVpn,
    bool? localProxyAuth,
    int? clashApiPort,
    bool? strictRoute,
    TunStackMode? tunStack,
    int? tunMtu,
    bool? enableLanShare,
    int? lanSharePort,
    bool? lanShareAuthEnabled,
    String? lanShareUsername,
    String? lanSharePassword,
    bool? enableDirectPort,
    int? directPort,
    bool? enableTlsFragment,
    String? tlsFragmentSize,
    String? tlsFragmentSleep,
    bool? enableMixedSniCase,
    bool? enableTlsPadding,
    String? connectionTestUrl,
    int? pingTimeoutMs,
    int? pingConcurrency,
    bool? autoSortByPing,
    String? catalogOwner,
    String? catalogRepo,
    String? catalogBranch,
    int? autoUpdateHours,
    int? maxConfigsPerSub,
    String? logLevel,
  }) {
    return AppSettings(
      languageCode: languageCode ?? this.languageCode,
      uiMode: uiMode ?? this.uiMode,
      rememberModeOnStart: rememberModeOnStart ?? this.rememberModeOnStart,
      themeMode: themeMode ?? this.themeMode,
      region: region ?? this.region,
      serviceMode: serviceMode ?? this.serviceMode,
      autoConnectOnStart: autoConnectOnStart ?? this.autoConnectOnStart,
      tvModeOverride: tvModeOverride ?? this.tvModeOverride,
      reduceAnimations: reduceAnimations ?? this.reduceAnimations,
      autoCheckIp: autoCheckIp ?? this.autoCheckIp,
      startOnLogin: startOnLogin ?? this.startOnLogin,
      startMinimized: startMinimized ?? this.startMinimized,
      minimizeToTrayOnClose:
          minimizeToTrayOnClose ?? this.minimizeToTrayOnClose,
      minimizeToTrayOnMinimize:
          minimizeToTrayOnMinimize ?? this.minimizeToTrayOnMinimize,
      memoryLimit: memoryLimit ?? this.memoryLimit,
      urlTestIntervalMinutes:
          urlTestIntervalMinutes ?? this.urlTestIntervalMinutes,
      useSystemTls: useSystemTls ?? this.useSystemTls,
      bypassLan: bypassLan ?? this.bypassLan,
      bypassMicrosoft: bypassMicrosoft ?? this.bypassMicrosoft,
      bypassLocalRegion: bypassLocalRegion ?? this.bypassLocalRegion,
      blockAds: blockAds ?? this.blockAds,
      enableGeoRuleSets: enableGeoRuleSets ?? this.enableGeoRuleSets,
      blockQuic: blockQuic ?? this.blockQuic,
      ipv6Mode: ipv6Mode ?? this.ipv6Mode,
      remoteDns: remoteDns ?? this.remoteDns,
      remoteDnsStrategy: remoteDnsStrategy ?? this.remoteDnsStrategy,
      directDns: directDns ?? this.directDns,
      directDnsStrategy: directDnsStrategy ?? this.directDnsStrategy,
      enableFakeDns: enableFakeDns ?? this.enableFakeDns,
      mixedPort: mixedPort ?? this.mixedPort,
      keepLocalProxyInVpn: keepLocalProxyInVpn ?? this.keepLocalProxyInVpn,
      localProxyAuth: localProxyAuth ?? this.localProxyAuth,
      clashApiPort: clashApiPort ?? this.clashApiPort,
      strictRoute: strictRoute ?? this.strictRoute,
      tunStack: tunStack ?? this.tunStack,
      tunMtu: tunMtu ?? this.tunMtu,
      enableLanShare: enableLanShare ?? this.enableLanShare,
      lanSharePort: lanSharePort ?? this.lanSharePort,
      lanShareAuthEnabled: lanShareAuthEnabled ?? this.lanShareAuthEnabled,
      lanShareUsername: lanShareUsername ?? this.lanShareUsername,
      lanSharePassword: lanSharePassword ?? this.lanSharePassword,
      enableDirectPort: enableDirectPort ?? this.enableDirectPort,
      directPort: directPort ?? this.directPort,
      enableTlsFragment: enableTlsFragment ?? this.enableTlsFragment,
      tlsFragmentSize: tlsFragmentSize ?? this.tlsFragmentSize,
      tlsFragmentSleep: tlsFragmentSleep ?? this.tlsFragmentSleep,
      enableMixedSniCase: enableMixedSniCase ?? this.enableMixedSniCase,
      enableTlsPadding: enableTlsPadding ?? this.enableTlsPadding,
      connectionTestUrl: connectionTestUrl ?? this.connectionTestUrl,
      pingTimeoutMs: pingTimeoutMs ?? this.pingTimeoutMs,
      pingConcurrency: pingConcurrency ?? this.pingConcurrency,
      autoSortByPing: autoSortByPing ?? this.autoSortByPing,
      catalogOwner: catalogOwner ?? this.catalogOwner,
      catalogRepo: catalogRepo ?? this.catalogRepo,
      catalogBranch: catalogBranch ?? this.catalogBranch,
      autoUpdateHours: autoUpdateHours ?? this.autoUpdateHours,
      maxConfigsPerSub: maxConfigsPerSub ?? this.maxConfigsPerSub,
      logLevel: logLevel ?? this.logLevel,
    );
  }

  Map<String, dynamic> toJson() => {
        'languageCode': languageCode,
        'uiMode': uiMode.name,
        'rememberModeOnStart': rememberModeOnStart,
        'themeMode': themeMode.name,
        'region': region.name,
        'serviceMode': serviceMode.name,
        'autoConnectOnStart': autoConnectOnStart,
        'tvModeOverride': tvModeOverride,
        'reduceAnimations': reduceAnimations,
        'autoCheckIp': autoCheckIp,
        'startOnLogin': startOnLogin,
        'startMinimized': startMinimized,
        'minimizeToTrayOnClose': minimizeToTrayOnClose,
        'minimizeToTrayOnMinimize': minimizeToTrayOnMinimize,
        'memoryLimit': memoryLimit,
        'urlTestIntervalMinutes': urlTestIntervalMinutes,
        'useSystemTls': useSystemTls,
        'bypassLan': bypassLan,
        'bypassMicrosoft': bypassMicrosoft,
        'bypassLocalRegion': bypassLocalRegion,
        'blockAds': blockAds,
        'enableGeoRuleSets': enableGeoRuleSets,
        'blockQuic': blockQuic,
        'ipv6Mode': ipv6Mode.name,
        'remoteDns': remoteDns,
        'remoteDnsStrategy': remoteDnsStrategy.name,
        'directDns': directDns,
        'directDnsStrategy': directDnsStrategy.name,
        'enableFakeDns': enableFakeDns,
        'mixedPort': mixedPort,
        'keepLocalProxyInVpn': keepLocalProxyInVpn,
        'localProxyAuth': localProxyAuth,
        'clashApiPort': clashApiPort,
        'strictRoute': strictRoute,
        'tunStack': tunStack.name,
        'tunMtu': tunMtu,
        'enableLanShare': enableLanShare,
        'lanSharePort': lanSharePort,
        'lanShareAuthEnabled': lanShareAuthEnabled,
        'lanShareUsername': lanShareUsername,
        'lanSharePassword': lanSharePassword,
        'enableDirectPort': enableDirectPort,
        'directPort': directPort,
        'enableTlsFragment': enableTlsFragment,
        'tlsFragmentSize': tlsFragmentSize,
        'tlsFragmentSleep': tlsFragmentSleep,
        'enableMixedSniCase': enableMixedSniCase,
        'enableTlsPadding': enableTlsPadding,
        'connectionTestUrl': connectionTestUrl,
        'pingTimeoutMs': pingTimeoutMs,
        'pingConcurrency': pingConcurrency,
        'autoSortByPing': autoSortByPing,
        'catalogOwner': catalogOwner,
        'catalogRepo': catalogRepo,
        'catalogBranch': catalogBranch,
        'autoUpdateHours': autoUpdateHours,
        'maxConfigsPerSub': maxConfigsPerSub,
        'logLevel': logLevel,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    T enumByName<T extends Enum>(List<T> values, String? name, T fallback) {
      if (name == null) return fallback;
      for (final v in values) {
        if (v.name == name) return v;
      }
      return fallback;
    }

    return AppSettings(
      languageCode: json['languageCode'] as String? ?? 'fa',
      uiMode: enumByName(
        AppUiMode.values,
        json['uiMode'] as String?,
        AppUiMode.unselected,
      ),
      rememberModeOnStart: json['rememberModeOnStart'] as bool? ?? false,
      themeMode: enumByName(
        AppThemeOption.values,
        json['themeMode'] as String?,
        AppThemeOption.dark,
      ),
      region: enumByName(
        RegionPreset.values,
        json['region'] as String?,
        RegionPreset.iran,
      ),
      serviceMode: enumByName(
        ServiceMode.values,
        json['serviceMode'] as String?,
        ServiceMode.vpn,
      ),
      autoConnectOnStart: json['autoConnectOnStart'] as bool? ?? false,
      tvModeOverride: json['tvModeOverride'] as bool? ?? false,
      reduceAnimations: json['reduceAnimations'] as bool? ?? false,
      autoCheckIp: json['autoCheckIp'] as bool? ?? true,
      startOnLogin: json['startOnLogin'] as bool? ?? false,
      startMinimized: json['startMinimized'] as bool? ?? false,
      minimizeToTrayOnClose: json['minimizeToTrayOnClose'] as bool? ?? true,
      minimizeToTrayOnMinimize:
          json['minimizeToTrayOnMinimize'] as bool? ?? true,
      memoryLimit: json['memoryLimit'] as bool? ?? false,
      urlTestIntervalMinutes:
          (json['urlTestIntervalMinutes'] as num?)?.toInt() ?? 10,
      useSystemTls: json['useSystemTls'] as bool? ?? true,
      bypassLan: json['bypassLan'] as bool? ?? true,
      bypassMicrosoft: json['bypassMicrosoft'] as bool? ?? true,
      bypassLocalRegion: json['bypassLocalRegion'] as bool? ?? true,
      blockAds: json['blockAds'] as bool? ?? true,
      enableGeoRuleSets: json['enableGeoRuleSets'] as bool? ?? false,
      blockQuic: json['blockQuic'] as bool? ?? false,
      ipv6Mode: enumByName(
        Ipv6Mode.values,
        json['ipv6Mode'] as String?,
        Ipv6Mode.disable,
      ),
      remoteDns: json['remoteDns'] as String? ?? 'tcp://8.8.8.8',
      remoteDnsStrategy: enumByName(
        DnsDomainStrategy.values,
        json['remoteDnsStrategy'] as String?,
        DnsDomainStrategy.preferIpv4,
      ),
      directDns:
          json['directDns'] as String? ?? AppConstants.defaultDirectDns,
      directDnsStrategy: enumByName(
        DnsDomainStrategy.values,
        json['directDnsStrategy'] as String?,
        DnsDomainStrategy.preferIpv4,
      ),
      enableFakeDns: json['enableFakeDns'] as bool? ?? false,
      mixedPort:
          (json['mixedPort'] as num?)?.toInt() ?? AppConstants.defaultMixedPort,
      keepLocalProxyInVpn: json['keepLocalProxyInVpn'] as bool? ?? true,
      localProxyAuth: json['localProxyAuth'] as bool? ?? false,
      clashApiPort: (json['clashApiPort'] as num?)?.toInt() ??
          AppConstants.defaultClashApiPort,
      strictRoute: json['strictRoute'] as bool? ?? true,
      tunStack: enumByName(
        TunStackMode.values,
        json['tunStack'] as String?,
        TunStackMode.mixed,
      ),
      tunMtu: (json['tunMtu'] as num?)?.toInt() ?? 9000,
      enableLanShare: json['enableLanShare'] as bool? ?? false,
      lanSharePort: (json['lanSharePort'] as num?)?.toInt() ?? 12338,
      lanShareAuthEnabled: json['lanShareAuthEnabled'] as bool? ?? false,
      lanShareUsername: json['lanShareUsername'] as String? ?? 'arsin',
      lanSharePassword: json['lanSharePassword'] as String? ?? '',
      enableDirectPort: json['enableDirectPort'] as bool? ?? false,
      directPort: (json['directPort'] as num?)?.toInt() ?? 12337,
      enableTlsFragment: json['enableTlsFragment'] as bool? ?? false,
      tlsFragmentSize: json['tlsFragmentSize'] as String? ?? '10-30',
      tlsFragmentSleep: json['tlsFragmentSleep'] as String? ?? '10-20',
      enableMixedSniCase: json['enableMixedSniCase'] as bool? ?? false,
      enableTlsPadding: json['enableTlsPadding'] as bool? ?? false,
      connectionTestUrl:
          json['connectionTestUrl'] as String? ?? AppConstants.defaultTestUrl,
      pingTimeoutMs: (json['pingTimeoutMs'] as num?)?.toInt() ?? 5000,
      pingConcurrency: (json['pingConcurrency'] as num?)?.toInt() ?? 6,
      autoSortByPing: json['autoSortByPing'] as bool? ?? true,
      catalogOwner:
          json['catalogOwner'] as String? ?? AppConstants.defaultCatalogOwner,
      catalogRepo:
          json['catalogRepo'] as String? ?? AppConstants.defaultCatalogRepo,
      catalogBranch:
          json['catalogBranch'] as String? ?? AppConstants.defaultCatalogBranch,
      autoUpdateHours: (json['autoUpdateHours'] as num?)?.toInt() ?? 6,
      maxConfigsPerSub: (json['maxConfigsPerSub'] as num?)?.toInt() ??
          AppConstants.defaultMaxConfigsPerSub,
      logLevel: json['logLevel'] as String? ?? 'info',
    );
  }
}
