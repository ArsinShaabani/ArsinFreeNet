import 'dart:convert';
import '../../models/app_settings.dart';
import '../../models/vpn_config.dart';

/// Builds a valid sing-box 1.12–1.14+ JSON configuration for any supported VpnConfig
/// with live Iran GeoSite/GeoIP rule-sets, Microsoft bypass, Ads/Malware block,
/// FakeDNS, LAN VPN sharing inbound (`lan-share-in`), Direct port, TLS Fragment,
/// and Clash API telemetry.
class SingBoxConfigBuilder {
  SingBoxConfigBuilder._();

  static const String _iranGeoSiteUrl =
      'https://raw.githubusercontent.com/Chocolate4U/Iran-sing-box-rules/rule-set/geosite-ir.srs';
  static const String _iranGeoIpUrl =
      'https://raw.githubusercontent.com/Chocolate4U/Iran-sing-box-rules/rule-set/geoip-ir.srs';
  static const String _adsRuleSetUrl =
      'https://raw.githubusercontent.com/Chocolate4U/Iran-sing-box-rules/rule-set/geosite-ads.srs';
  static const String _malwareRuleSetUrl =
      'https://raw.githubusercontent.com/Chocolate4U/Iran-sing-box-rules/rule-set/geosite-malware.srs';
  static const String _microsoftRuleSetUrl =
      'https://raw.githubusercontent.com/SagerNet/sing-geosite/rule-set/geosite-microsoft.srs';

  static String buildJsonConfig({
    required VpnConfig config,
    required AppSettings settings,
    required bool enableTunInbound,
  }) {
    final map = buildConfigMap(
      config: config,
      settings: settings,
      enableTunInbound: enableTunInbound,
    );
    return const JsonEncoder.withIndent('  ').convert(map);
  }

  static Map<String, dynamic> buildConfigMap({
    required VpnConfig config,
    required AppSettings settings,
    required bool enableTunInbound,
  }) {
    final isWireGuard = config.protocol == VpnProtocol.wireguard;
    final outbounds = <Map<String, dynamic>>[];
    final endpoints = <Map<String, dynamic>>[];

    if (isWireGuard) {
      endpoints.add(buildWireGuardEndpoint(config));
    } else {
      outbounds.add(buildOutbound(config, settings));
    }
    outbounds.add({'type': 'direct', 'tag': 'direct'});

    // Inbounds
    final inbounds = <Map<String, dynamic>>[];
    final needLocalMixed = !enableTunInbound || settings.keepLocalProxyInVpn;
    if (needLocalMixed) {
      inbounds.add({
        'type': 'mixed',
        'tag': 'mixed-in',
        'listen': '127.0.0.1',
        'listen_port': settings.mixedPort,
        if (settings.localProxyAuth && settings.lanSharePassword.isNotEmpty)
          'users': [
            {
              'username': settings.lanShareUsername.isEmpty
                  ? 'arsin'
                  : settings.lanShareUsername,
              'password': settings.lanSharePassword,
            },
          ],
      });
    }

    if (enableTunInbound) {
      inbounds.add({
        'type': 'tun',
        'tag': 'tun-in',
        'interface_name': 'arsin-tun0',
        'address': settings.ipv6Mode == Ipv6Mode.disable
            ? ['172.19.0.1/30']
            : ['172.19.0.1/30', 'fdfe:dcba:9876::1/126'],
        'mtu': settings.tunMtu,
        'auto_route': true,
        'strict_route': settings.strictRoute,
        'stack': settings.tunStack.name,
      });
    }

    // Smart LAN VPN Sharing inbound (0.0.0.0:<lanSharePort>, HTTP + SOCKS5)
    if (settings.enableLanShare) {
      inbounds.add({
        'type': 'mixed',
        'tag': 'lan-share-in',
        'listen': '0.0.0.0',
        'listen_port': settings.lanSharePort,
        if (settings.lanShareAuthEnabled && settings.lanSharePassword.isNotEmpty)
          'users': [
            {
              'username': settings.lanShareUsername.isEmpty
                  ? 'arsin'
                  : settings.lanShareUsername,
              'password': settings.lanSharePassword,
            },
          ],
      });
    }

    // Optional Direct Bypass Port
    if (settings.enableDirectPort) {
      inbounds.add({
        'type': 'mixed',
        'tag': 'direct-in',
        'listen': settings.enableLanShare ? '0.0.0.0' : '127.0.0.1',
        'listen_port': settings.directPort,
      });
    }

    // GeoLocation & Ad-Block Rule-Sets (sing-box 1.14 remote binary .srs)
    final ruleSets = <Map<String, dynamic>>[];
    final routeRules = <Map<String, dynamic>>[
      {'action': 'sniff'},
      {'protocol': 'dns', 'action': 'hijack-dns'},
    ];

    if (settings.enableDirectPort) {
      routeRules.add({
        'inbound': ['direct-in'],
        'outbound': 'direct',
      });
    }

    // 1. Bypass LAN (Direct)
    if (settings.bypassLan) {
      routeRules.add({'ip_is_private': true, 'outbound': 'direct'});
    }

    // 2. Microsoft Services (Direct)
    if (settings.bypassMicrosoft) {
      if (settings.enableGeoRuleSets) {
        ruleSets.add({
          'tag': 'geosite-microsoft',
          'type': 'remote',
          'format': 'binary',
          'url': _microsoftRuleSetUrl,
          'download_detour': 'proxy',
          'update_interval': '48h',
        });
        routeRules.add({
          'rule_set': ['geosite-microsoft'],
          'outbound': 'direct',
        });
      }
      routeRules.add({
        'domain_suffix': const [
          'microsoft.com',
          'windowsupdate.com',
          'windows.com',
          'live.com',
          'office.com',
          'office365.com',
          'msftconnecttest.com',
          'xboxlive.com',
          'bing.com',
          'azureedge.net',
          'msn.com',
          'visualstudio.com',
        ],
        'outbound': 'direct',
      });
    }

    // 3. Block QUIC if enabled
    if (settings.blockQuic) {
      routeRules.add({'network': 'udp', 'port': 443, 'action': 'reject'});
    }

    // 4. Ads & Malware Blocking (Reject)
    if (settings.blockAds) {
      if (settings.enableGeoRuleSets) {
        ruleSets.addAll([
          {
            'tag': 'geosite-ads',
            'type': 'remote',
            'format': 'binary',
            'url': _adsRuleSetUrl,
            'download_detour': 'proxy',
            'update_interval': '24h',
          },
          {
            'tag': 'geosite-malware',
            'type': 'remote',
            'format': 'binary',
            'url': _malwareRuleSetUrl,
            'download_detour': 'proxy',
            'update_interval': '24h',
          },
        ]);
        routeRules.add({
          'rule_set': ['geosite-ads', 'geosite-malware'],
          'action': 'reject',
        });
      }
      routeRules.add({
        'domain_suffix': const [
          'doubleclick.net',
          'googlesyndication.com',
          'googleadservices.com',
          'adservice.google.com',
          'ads.youtube.com',
          'yektanet.com',
          'mediaad.org',
          'sabavision.com',
        ],
        'action': 'reject',
      });
    }

    // 5. Iran / Regional Sites & GeoIP Bypass (Direct without VPN!)
    final regionSuffixes = settings.bypassLocalRegion
        ? _regionBypassSuffixes(settings.region)
        : const <String>[];
    final useIranGeoSets = settings.bypassLocalRegion &&
        settings.region == RegionPreset.iran &&
        settings.enableGeoRuleSets;

    if (useIranGeoSets) {
      ruleSets.addAll([
        {
          'tag': 'geosite-ir',
          'type': 'remote',
          'format': 'binary',
          'url': _iranGeoSiteUrl,
          'download_detour': 'proxy',
          'update_interval': '24h',
        },
        {
          'tag': 'geoip-ir',
          'type': 'remote',
          'format': 'binary',
          'url': _iranGeoIpUrl,
          'download_detour': 'proxy',
          'update_interval': '24h',
        },
      ]);
      routeRules.add({
        'rule_set': ['geosite-ir', 'geoip-ir'],
        'outbound': 'direct',
      });
    }

    if (regionSuffixes.isNotEmpty) {
      routeRules.add({'domain_suffix': regionSuffixes, 'outbound': 'direct'});
    }

    // Native sing-box 1.14 typed DNS servers
    final dnsServers = <Map<String, dynamic>>[
      parseDnsServer(
        tag: 'remote-dns',
        raw: settings.remoteDns,
        detour: 'proxy',
      ),
      parseDnsServer(
        tag: 'direct-dns',
        raw: settings.directDns,
      ),
      if (settings.enableFakeDns)
        {
          'tag': 'fakeip-dns',
          'type': 'fakeip',
          'inet4_range': '198.18.0.0/15',
          if (settings.ipv6Mode != Ipv6Mode.disable)
            'inet6_range': 'fc00::/18',
        },
    ];

    final dnsRules = <Map<String, dynamic>>[];
    if (useIranGeoSets) {
      dnsRules.add({
        'rule_set': ['geosite-ir'],
        'server': 'direct-dns',
      });
    }
    if (regionSuffixes.isNotEmpty) {
      dnsRules.add({
        'domain_suffix': regionSuffixes,
        'server': 'direct-dns',
      });
    }
    if (settings.enableFakeDns) {
      dnsRules.add({
        'query_type': ['A', 'AAAA'],
        'server': 'fakeip-dns',
      });
    }

    return {
      'log': {
        'level': settings.logLevel,
        'timestamp': true,
      },
      'dns': {
        'servers': dnsServers,
        if (dnsRules.isNotEmpty) 'rules': dnsRules,
        'final': 'remote-dns',
        'strategy': settings.remoteDnsStrategy.singBoxValue,
      },
      'inbounds': inbounds,
      'outbounds': outbounds,
      if (endpoints.isNotEmpty) 'endpoints': endpoints,
      'route': {
        if (ruleSets.isNotEmpty) 'rule_set': ruleSets,
        'rules': routeRules,
        'final': 'proxy',
        'auto_detect_interface': true,
        'default_domain_resolver': {
          'server': 'direct-dns',
          'strategy': settings.directDnsStrategy.singBoxValue,
        },
      },
      'experimental': {
        'cache_file': {
          'enabled': true,
          'store_fakeip': settings.enableFakeDns,
        },
        'clash_api': {
          'external_controller': '127.0.0.1:${settings.clashApiPort}',
        },
      },
    };
  }

  /// Parses DNS string into sing-box 1.12–1.14 typed DNS server JSON.
  static Map<String, dynamic> parseDnsServer({
    required String tag,
    required String raw,
    String? detour,
  }) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed.toLowerCase() == 'local') {
      return {
        'tag': tag,
        'type': 'local',
        if (detour != null && detour.isNotEmpty) 'detour': detour,
      };
    }

    if (trimmed.startsWith('https://')) {
      final uri = Uri.tryParse(trimmed);
      return {
        'tag': tag,
        'type': 'https',
        'server': uri?.host.isNotEmpty == true ? uri!.host : '1.1.1.1',
        if (uri != null && uri.hasPort) 'server_port': uri.port,
        'path': (uri?.path.isNotEmpty == true) ? uri!.path : '/dns-query',
        if (detour != null && detour.isNotEmpty) 'detour': detour,
      };
    }

    if (trimmed.startsWith('tls://')) {
      final uri = Uri.tryParse(trimmed);
      return {
        'tag': tag,
        'type': 'tls',
        'server': uri?.host.isNotEmpty == true ? uri!.host : '1.1.1.1',
        if (uri != null && uri.hasPort) 'server_port': uri.port,
        if (detour != null && detour.isNotEmpty) 'detour': detour,
      };
    }

    if (trimmed.startsWith('tcp://')) {
      final uri = Uri.tryParse(trimmed);
      return {
        'tag': tag,
        'type': 'tcp',
        'server': uri?.host.isNotEmpty == true ? uri!.host : '8.8.8.8',
        if (uri != null && uri.hasPort) 'server_port': uri.port,
        if (detour != null && detour.isNotEmpty) 'detour': detour,
      };
    }

    final cleanHost = trimmed.replaceFirst(RegExp(r'^udp://'), '');
    return {
      'tag': tag,
      'type': 'udp',
      'server': cleanHost.isNotEmpty ? cleanHost : '1.1.1.1',
      if (detour != null && detour.isNotEmpty) 'detour': detour,
    };
  }

  static Map<String, dynamic> buildWireGuardEndpoint(VpnConfig config) {
    final p = config.params;
    final addr = (p['address'] ?? '172.16.0.2/32')
        .toString()
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return {
      'type': 'wireguard',
      'tag': 'proxy',
      'address': addr.isEmpty ? ['172.16.0.2/32'] : addr,
      'private_key': p['privateKey'] ?? '',
      'mtu': (p['mtu'] as int?) ?? 1280,
      'peers': [
        {
          'address': config.server,
          'port': config.port,
          'public_key': p['publicKey'] ?? '',
          'allowed_ips': ['0.0.0.0/0', '::/0'],
        },
      ],
    };
  }

  static Map<String, dynamic> buildOutbound(
    VpnConfig config,
    AppSettings settings,
  ) {
    final p = config.params;

    switch (config.protocol) {
      case VpnProtocol.vless:
        final out = <String, dynamic>{
          'type': 'vless',
          'tag': 'proxy',
          'server': config.server,
          'server_port': config.port,
          'uuid': p['uuid'] ?? '',
        };
        final flow = (p['flow'] ?? '').toString();
        if (flow.isNotEmpty) out['flow'] = flow;
        _attachTransport(out, config.transport, p);
        _attachTls(out, config.security, p, config.server, settings);
        return out;

      case VpnProtocol.vmess:
        final out = <String, dynamic>{
          'type': 'vmess',
          'tag': 'proxy',
          'server': config.server,
          'server_port': config.port,
          'uuid': p['uuid'] ?? '',
          'security': (p['cipher'] ?? 'auto').toString().isEmpty
              ? 'auto'
              : p['cipher'],
          'alter_id': (p['alterId'] as int?) ?? 0,
        };
        _attachTransport(out, config.transport, p);
        _attachTls(out, config.security, p, config.server, settings);
        return out;

      case VpnProtocol.trojan:
        final out = <String, dynamic>{
          'type': 'trojan',
          'tag': 'proxy',
          'server': config.server,
          'server_port': config.port,
          'password': p['password'] ?? '',
        };
        _attachTransport(out, config.transport, p);
        _attachTls(
          out,
          config.security == 'none' ? 'tls' : config.security,
          p,
          config.server,
          settings,
        );
        return out;

      case VpnProtocol.shadowsocks:
        return {
          'type': 'shadowsocks',
          'tag': 'proxy',
          'server': config.server,
          'server_port': config.port,
          'method': p['method'] ?? 'aes-256-gcm',
          'password': p['password'] ?? '',
        };

      case VpnProtocol.hysteria2:
        final out = <String, dynamic>{
          'type': 'hysteria2',
          'tag': 'proxy',
          'server': config.server,
          'server_port': config.port,
          'password': p['password'] ?? '',
          'up_mbps': (p['upMbps'] as int?) ?? 50,
          'down_mbps': (p['downMbps'] as int?) ?? 100,
          'tls': {
            'enabled': true,
            'server_name': (p['sni'] ?? config.server).toString().isEmpty
                ? config.server
                : p['sni'],
            'insecure': p['insecure'] == true,
          },
        };
        final obfs = (p['obfs'] ?? '').toString();
        if (obfs.isNotEmpty) {
          out['obfs'] = {
            'type': obfs,
            'password': p['obfsPassword'] ?? '',
          };
        }
        return out;

      case VpnProtocol.hysteria:
        return {
          'type': 'hysteria',
          'tag': 'proxy',
          'server': config.server,
          'server_port': config.port,
          'auth_str': p['auth'] ?? '',
          'up_mbps': (p['upMbps'] as int?) ?? 30,
          'down_mbps': (p['downMbps'] as int?) ?? 100,
          if ((p['obfs'] ?? '').toString().isNotEmpty) 'obfs': p['obfs'],
          'tls': {
            'enabled': true,
            'server_name': (p['sni'] ?? config.server).toString().isEmpty
                ? config.server
                : p['sni'],
            'insecure': p['insecure'] == true,
          },
        };

      case VpnProtocol.tuic:
        return {
          'type': 'tuic',
          'tag': 'proxy',
          'server': config.server,
          'server_port': config.port,
          'uuid': p['uuid'] ?? '',
          'password': p['password'] ?? '',
          'congestion_control': p['congestionControl'] ?? 'bbr',
          'udp_relay_mode': p['udpRelayMode'] ?? 'native',
          'tls': {
            'enabled': true,
            'server_name': (p['sni'] ?? config.server).toString().isEmpty
                ? config.server
                : p['sni'],
            'alpn': [(p['alpn'] ?? 'h3').toString()],
            'insecure': p['insecure'] == true,
          },
        };

      case VpnProtocol.wireguard:
        return buildWireGuardEndpoint(config);

      case VpnProtocol.socks:
        return {
          'type': 'socks',
          'tag': 'proxy',
          'server': config.server,
          'server_port': config.port,
          if ((p['username'] ?? '').toString().isNotEmpty)
            'username': p['username'],
          if ((p['password'] ?? '').toString().isNotEmpty)
            'password': p['password'],
        };

      case VpnProtocol.http:
        return {
          'type': 'http',
          'tag': 'proxy',
          'server': config.server,
          'server_port': config.port,
          if ((p['username'] ?? '').toString().isNotEmpty)
            'username': p['username'],
          if ((p['password'] ?? '').toString().isNotEmpty)
            'password': p['password'],
          if (config.security == 'tls') 'tls': {'enabled': true},
        };

      case VpnProtocol.ssh:
        return {
          'type': 'ssh',
          'tag': 'proxy',
          'server': config.server,
          'server_port': config.port,
          'user': p['user'] ?? 'root',
          if ((p['password'] ?? '').toString().isNotEmpty)
            'password': p['password'],
        };

      case VpnProtocol.unknown:
        throw UnsupportedError('Unsupported protocol: ${config.protocol}');
    }
  }

  static void _attachTransport(
    Map<String, dynamic> out,
    String transport,
    Map<String, dynamic> p,
  ) {
    final t = transport.toLowerCase();
    final path = (p['path'] ?? '/').toString();
    final host = (p['host'] ?? '').toString();

    if (t == 'ws') {
      out['transport'] = {
        'type': 'ws',
        'path': path.isEmpty ? '/' : path,
        if (host.isNotEmpty) 'headers': {'Host': host},
      };
    } else if (t == 'grpc') {
      final serviceName = (p['serviceName'] ?? '').toString();
      out['transport'] = {
        'type': 'grpc',
        'service_name':
            serviceName.isNotEmpty ? serviceName : path.replaceFirst('/', ''),
      };
    } else if (t == 'httpupgrade') {
      out['transport'] = {
        'type': 'httpupgrade',
        'path': path.isEmpty ? '/' : path,
        if (host.isNotEmpty) 'host': host,
      };
    } else if (t == 'http' || t == 'h2') {
      out['transport'] = {
        'type': 'http',
        'path': path.isEmpty ? '/' : path,
        if (host.isNotEmpty) 'host': [host],
      };
    }
  }

  static void _attachTls(
    Map<String, dynamic> out,
    String security,
    Map<String, dynamic> p,
    String fallbackServer,
    AppSettings settings,
  ) {
    final sec = security.toLowerCase();
    if (sec != 'tls' && sec != 'reality') return;

    final sni = (p['sni'] ?? '').toString().isNotEmpty
        ? p['sni'].toString()
        : ((p['host'] ?? '').toString().isNotEmpty
            ? p['host'].toString()
            : fallbackServer);

    final tls = <String, dynamic>{
      'enabled': true,
      'server_name': sni,
      'insecure': p['insecure'] == true,
    };

    final fp = (p['fp'] ?? (settings.useSystemTls ? '' : 'chrome')).toString();
    if (fp.isNotEmpty) {
      tls['utls'] = {'enabled': true, 'fingerprint': fp};
    }

    final alpnRaw = (p['alpn'] ?? '').toString();
    if (alpnRaw.isNotEmpty) {
      final list = alpnRaw
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (list.isNotEmpty) tls['alpn'] = list;
    }

    if (sec == 'reality') {
      tls['reality'] = {
        'enabled': true,
        'public_key': (p['pbk'] ?? '').toString(),
        'short_id': (p['sid'] ?? '').toString(),
      };
    }

    if (settings.enableTlsFragment) {
      tls['fragment'] = true;
    }

    out['tls'] = tls;
  }

  static List<String> _regionBypassSuffixes(RegionPreset region) {
    switch (region) {
      case RegionPreset.iran:
        return const [
          'ir',
          'shaparak.ir',
          'bmi.ir',
          'digikala.com',
          'aparat.com',
          'divar.ir',
          'snapp.ir',
          'rubika.ir',
          'eitaa.com',
          'bale.ai',
          'telewebion.com',
          'filimo.com',
        ];
      case RegionPreset.russia:
        return const ['ru', 'rf', 'su', 'yandex.ru', 'vk.com'];
      case RegionPreset.china:
        return const ['cn', 'baidu.com', 'qq.com', 'taobao.com'];
      case RegionPreset.global:
        return const [];
    }
  }
}
