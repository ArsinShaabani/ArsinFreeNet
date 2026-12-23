enum VpnProtocol {
  vless,
  vmess,
  trojan,
  shadowsocks,
  hysteria2,
  hysteria,
  tuic,
  wireguard,
  socks,
  http,
  ssh,
  unknown;

  String get displayName {
    switch (this) {
      case VpnProtocol.vless:
        return 'VLESS';
      case VpnProtocol.vmess:
        return 'VMess';
      case VpnProtocol.trojan:
        return 'Trojan';
      case VpnProtocol.shadowsocks:
        return 'Shadowsocks';
      case VpnProtocol.hysteria2:
        return 'Hysteria2';
      case VpnProtocol.hysteria:
        return 'Hysteria';
      case VpnProtocol.tuic:
        return 'TUIC';
      case VpnProtocol.wireguard:
        return 'WireGuard';
      case VpnProtocol.socks:
        return 'SOCKS5';
      case VpnProtocol.http:
        return 'HTTP';
      case VpnProtocol.ssh:
        return 'SSH';
      case VpnProtocol.unknown:
        return 'Unknown';
    }
  }

  static VpnProtocol fromString(String value) {
    final normalized = value.toLowerCase().trim();
    switch (normalized) {
      case 'vless':
        return VpnProtocol.vless;
      case 'vmess':
        return VpnProtocol.vmess;
      case 'trojan':
        return VpnProtocol.trojan;
      case 'ss':
      case 'shadowsocks':
        return VpnProtocol.shadowsocks;
      case 'hy2':
      case 'hysteria2':
        return VpnProtocol.hysteria2;
      case 'hy':
      case 'hysteria':
        return VpnProtocol.hysteria;
      case 'tuic':
        return VpnProtocol.tuic;
      case 'wg':
      case 'wireguard':
        return VpnProtocol.wireguard;
      case 'socks':
      case 'socks5':
        return VpnProtocol.socks;
      case 'http':
      case 'https':
        return VpnProtocol.http;
      case 'ssh':
        return VpnProtocol.ssh;
      default:
        return VpnProtocol.unknown;
    }
  }
}

class VpnConfig {
  final String id;
  final String subscriptionId;
  final String name;
  final VpnProtocol protocol;
  final String server;
  final int port;
  final String rawUri;
  final String transport;
  final String security;
  final String? countryFlag;
  final Map<String, dynamic> params;
  final int? pingMs; // null = untested, -1 = timeout/failed, >=0 = ms
  final double? downloadMbps; // null = untested, -1 = failed, >=0 = Mbps
  final double? uploadMbps; // null = untested, -1 = failed, >=0 = Mbps
  final bool? isVerifiedWorking;
  final bool isFavorite;

  const VpnConfig({
    required this.id,
    required this.subscriptionId,
    required this.name,
    required this.protocol,
    required this.server,
    required this.port,
    required this.rawUri,
    this.transport = 'tcp',
    this.security = 'none',
    this.countryFlag,
    this.params = const {},
    this.pingMs,
    this.downloadMbps,
    this.uploadMbps,
    this.isVerifiedWorking,
    this.isFavorite = false,
  });

  bool get hasGoodPing => pingMs != null && pingMs! > 0 && pingMs! <= 600;
  bool get hasAnyPing => pingMs != null && pingMs! > 0;
  bool get hasSpeedResult =>
      (downloadMbps != null && downloadMbps! >= 0) ||
      (uploadMbps != null && uploadMbps! >= 0);

  VpnConfig copyWith({
    String? id,
    String? subscriptionId,
    String? name,
    VpnProtocol? protocol,
    String? server,
    int? port,
    String? rawUri,
    String? transport,
    String? security,
    String? countryFlag,
    Map<String, dynamic>? params,
    int? pingMs,
    bool clearPing = false,
    double? downloadMbps,
    double? uploadMbps,
    bool? isVerifiedWorking,
    bool clearSpeed = false,
    bool? isFavorite,
  }) {
    return VpnConfig(
      id: id ?? this.id,
      subscriptionId: subscriptionId ?? this.subscriptionId,
      name: name ?? this.name,
      protocol: protocol ?? this.protocol,
      server: server ?? this.server,
      port: port ?? this.port,
      rawUri: rawUri ?? this.rawUri,
      transport: transport ?? this.transport,
      security: security ?? this.security,
      countryFlag: countryFlag ?? this.countryFlag,
      params: params ?? this.params,
      pingMs: clearPing ? null : (pingMs ?? this.pingMs),
      downloadMbps: clearSpeed ? null : (downloadMbps ?? this.downloadMbps),
      uploadMbps: clearSpeed ? null : (uploadMbps ?? this.uploadMbps),
      isVerifiedWorking:
          clearSpeed ? null : (isVerifiedWorking ?? this.isVerifiedWorking),
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'subscriptionId': subscriptionId,
        'name': name,
        'protocol': protocol.name,
        'server': server,
        'port': port,
        'rawUri': rawUri,
        'transport': transport,
        'security': security,
        'countryFlag': countryFlag,
        'params': params,
        'pingMs': pingMs,
        'downloadMbps': downloadMbps,
        'uploadMbps': uploadMbps,
        'isVerifiedWorking': isVerifiedWorking,
        'isFavorite': isFavorite,
      };

  factory VpnConfig.fromJson(Map<String, dynamic> json) => VpnConfig(
        id: json['id'] as String? ?? '',
        subscriptionId: json['subscriptionId'] as String? ?? '',
        name: json['name'] as String? ?? 'Unnamed Server',
        protocol: VpnProtocol.fromString(json['protocol'] as String? ?? ''),
        server: json['server'] as String? ?? '',
        port: (json['port'] as num?)?.toInt() ?? 443,
        rawUri: json['rawUri'] as String? ?? '',
        transport: json['transport'] as String? ?? 'tcp',
        security: json['security'] as String? ?? 'none',
        countryFlag: json['countryFlag'] as String?,
        params: (json['params'] as Map?)?.cast<String, dynamic>() ?? const {},
        pingMs: (json['pingMs'] as num?)?.toInt(),
        downloadMbps: (json['downloadMbps'] as num?)?.toDouble(),
        uploadMbps: (json['uploadMbps'] as num?)?.toDouble(),
        isVerifiedWorking: json['isVerifiedWorking'] as bool?,
        isFavorite: json['isFavorite'] as bool? ?? false,
      );
}
