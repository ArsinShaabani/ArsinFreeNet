import '../core/constants/app_constants.dart';

enum ServiceMode { vpn, systemProxy, proxyOnly }

enum RegionPreset { iran, russia, china, global }

enum AppThemeOption { dark, amoled, light, system }

enum Ipv6Mode { disable, enable, prefer }

enum TunStackMode { mixed, system, gvisor }

class AppSettings {
  final String languageCode; // 'fa' or 'en'
  final AppThemeOption themeMode;
  final RegionPreset region;
  final ServiceMode serviceMode;
  final bool autoConnectOnStart;
  final bool tvModeOverride;

  // Routing options
  final bool bypassLan;
  final bool bypassLocalRegion;
  final bool blockAds;
  final bool blockQuic;
  final Ipv6Mode ipv6Mode;

  // DNS options
  final String remoteDns;
  final String directDns;
  final bool enableFakeDns;
  final bool independentDnsCache;

  // Inbound options
  final int mixedPort;
  final int clashApiPort;
  final bool strictRoute;
  final TunStackMode tunStack;
  final int tunMtu;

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
    this.themeMode = AppThemeOption.dark,
    this.region = RegionPreset.iran,
    this.serviceMode = ServiceMode.systemProxy,
    this.autoConnectOnStart = false,
    this.tvModeOverride = false,
    this.bypassLan = true,
    this.bypassLocalRegion = true,
    this.blockAds = true,
    this.blockQuic = false,
    this.ipv6Mode = Ipv6Mode.disable,
    this.remoteDns = AppConstants.defaultRemoteDns,
    this.directDns = AppConstants.defaultDirectDns,
    this.enableFakeDns = false,
    this.independentDnsCache = true,
    this.mixedPort = AppConstants.defaultMixedPort,
    this.clashApiPort = AppConstants.defaultClashApiPort,
    this.strictRoute = false,
    this.tunStack = TunStackMode.mixed,
    this.tunMtu = 9000,
    this.enableTlsFragment = false,
    this.tlsFragmentSize = '10-30',
    this.tlsFragmentSleep = '10-20',
    this.enableMixedSniCase = false,
    this.enableTlsPadding = false,
    this.connectionTestUrl = AppConstants.defaultTestUrl,
    this.pingTimeoutMs = 3500,
    this.pingConcurrency = 12,
    this.autoSortByPing = true,
    this.catalogOwner = AppConstants.defaultCatalogOwner,
    this.catalogRepo = AppConstants.defaultCatalogRepo,
    this.catalogBranch = AppConstants.defaultCatalogBranch,
    this.autoUpdateHours = 6,
    this.maxConfigsPerSub = AppConstants.defaultMaxConfigsPerSub,
    this.logLevel = 'info',
  });

  bool get isPersian => languageCode == 'fa';

  String get catalogReadmeUrl =>
      'https://raw.githubusercontent.com/$catalogOwner/$catalogRepo/$catalogBranch/README.md';

  String get catalogRepoApiUrl =>
      'https://api.github.com/repos/$catalogOwner/$catalogRepo';

  AppSettings copyWith({
    String? languageCode,
    AppThemeOption? themeMode,
    RegionPreset? region,
    ServiceMode? serviceMode,
    bool? autoConnectOnStart,
    bool? tvModeOverride,
    bool? bypassLan,
    bool? bypassLocalRegion,
    bool? blockAds,
    bool? blockQuic,
    Ipv6Mode? ipv6Mode,
    String? remoteDns,
    String? directDns,
    bool? enableFakeDns,
    bool? independentDnsCache,
    int? mixedPort,
    int? clashApiPort,
    bool? strictRoute,
    TunStackMode? tunStack,
    int? tunMtu,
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
      themeMode: themeMode ?? this.themeMode,
      region: region ?? this.region,
      serviceMode: serviceMode ?? this.serviceMode,
      autoConnectOnStart: autoConnectOnStart ?? this.autoConnectOnStart,
      tvModeOverride: tvModeOverride ?? this.tvModeOverride,
      bypassLan: bypassLan ?? this.bypassLan,
      bypassLocalRegion: bypassLocalRegion ?? this.bypassLocalRegion,
      blockAds: blockAds ?? this.blockAds,
      blockQuic: blockQuic ?? this.blockQuic,
      ipv6Mode: ipv6Mode ?? this.ipv6Mode,
      remoteDns: remoteDns ?? this.remoteDns,
      directDns: directDns ?? this.directDns,
      enableFakeDns: enableFakeDns ?? this.enableFakeDns,
      independentDnsCache: independentDnsCache ?? this.independentDnsCache,
      mixedPort: mixedPort ?? this.mixedPort,
      clashApiPort: clashApiPort ?? this.clashApiPort,
      strictRoute: strictRoute ?? this.strictRoute,
      tunStack: tunStack ?? this.tunStack,
      tunMtu: tunMtu ?? this.tunMtu,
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
        'themeMode': themeMode.name,
        'region': region.name,
        'serviceMode': serviceMode.name,
        'autoConnectOnStart': autoConnectOnStart,
        'tvModeOverride': tvModeOverride,
        'bypassLan': bypassLan,
        'bypassLocalRegion': bypassLocalRegion,
        'blockAds': blockAds,
        'blockQuic': blockQuic,
        'ipv6Mode': ipv6Mode.name,
        'remoteDns': remoteDns,
        'directDns': directDns,
        'enableFakeDns': enableFakeDns,
        'independentDnsCache': independentDnsCache,
        'mixedPort': mixedPort,
        'clashApiPort': clashApiPort,
        'strictRoute': strictRoute,
        'tunStack': tunStack.name,
        'tunMtu': tunMtu,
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
        ServiceMode.systemProxy,
      ),
      autoConnectOnStart: json['autoConnectOnStart'] as bool? ?? false,
      tvModeOverride: json['tvModeOverride'] as bool? ?? false,
      bypassLan: json['bypassLan'] as bool? ?? true,
      bypassLocalRegion: json['bypassLocalRegion'] as bool? ?? true,
      blockAds: json['blockAds'] as bool? ?? true,
      blockQuic: json['blockQuic'] as bool? ?? false,
      ipv6Mode: enumByName(
        Ipv6Mode.values,
        json['ipv6Mode'] as String?,
        Ipv6Mode.disable,
      ),
      remoteDns:
          json['remoteDns'] as String? ?? AppConstants.defaultRemoteDns,
      directDns:
          json['directDns'] as String? ?? AppConstants.defaultDirectDns,
      enableFakeDns: json['enableFakeDns'] as bool? ?? false,
      independentDnsCache: json['independentDnsCache'] as bool? ?? true,
      mixedPort:
          (json['mixedPort'] as num?)?.toInt() ?? AppConstants.defaultMixedPort,
      clashApiPort: (json['clashApiPort'] as num?)?.toInt() ??
          AppConstants.defaultClashApiPort,
      strictRoute: json['strictRoute'] as bool? ?? false,
      tunStack: enumByName(
        TunStackMode.values,
        json['tunStack'] as String?,
        TunStackMode.mixed,
      ),
      tunMtu: (json['tunMtu'] as num?)?.toInt() ?? 9000,
      enableTlsFragment: json['enableTlsFragment'] as bool? ?? false,
      tlsFragmentSize: json['tlsFragmentSize'] as String? ?? '10-30',
      tlsFragmentSleep: json['tlsFragmentSleep'] as String? ?? '10-20',
      enableMixedSniCase: json['enableMixedSniCase'] as bool? ?? false,
      enableTlsPadding: json['enableTlsPadding'] as bool? ?? false,
      connectionTestUrl:
          json['connectionTestUrl'] as String? ?? AppConstants.defaultTestUrl,
      pingTimeoutMs: (json['pingTimeoutMs'] as num?)?.toInt() ?? 3500,
      pingConcurrency: (json['pingConcurrency'] as num?)?.toInt() ?? 12,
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
