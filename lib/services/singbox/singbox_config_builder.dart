import 'dart:convert';
import '../../models/app_settings.dart';
import '../../models/vpn_config.dart';

/// Builds a valid sing-box 1.11+ JSON configuration for any supported VpnConfig
/// with Iran/Region routing presets, DNS options, TLS Fragment, and Clash API telemetry.
class SingBoxConfigBuilder {
  SingBoxConfigBuilder._();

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
    final proxyOutbound = buildOutbound(config, settings);

    final inbounds = <Map<String, dynamic>>[
      {
        'type': 'mixed',
        'tag': 'mixed-in',
        'listen': '127.0.0.1',
        'listen_port': settings.mixedPort,
      },
    ];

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

    final routeRules = <Map<String, dynamic>>[
      {'action': 'sniff'},
      {'protocol': 'dns', 'action': 'hijack-dns'},
    ];

    if (settings.bypassLan) {
      routeRules.add({'ip_is_private': true, 'outbound': 'direct'});
    }

    if (settings.blockQuic) {
      routeRules.add({'network': 'udp', 'port': 443, 'action': 'reject'});
    }

    if (settings.blockAds) {
      routeRules.add({
        'domain_suffix': [
          'doubleclick.net',
          'googlesyndication.com',
          'googleadservices.com',
          'adservice.google.com',
          'ads.youtube.com',
        ],
        'action': 'reject',
      });
    }

    if (settings.bypassLocalRegion) {
      final suffixes = _regionBypassSuffixes(settings.region);
      if (suffixes.isNotEmpty) {
        routeRules.add({'domain_suffix': suffixes, 'outbound': 'direct'});
      }
    }

    final dnsServers = <Map<String, dynamic>>[
      {
        'tag': 'remote-dns',
        'address': settings.remoteDns,
        'detour': 'proxy',
      },
      {
        'tag': 'direct-dns',
        'address': settings.directDns,
        'detour': 'direct',
      },
    ];

    final dnsRules = <Map<String, dynamic>>[
      {'outbound': 'any', 'server': 'direct-dns'},
    ];

    if (settings.bypassLocalRegion) {
      final suffixes = _regionBypassSuffixes(settings.region);
      if (suffixes.isNotEmpty) {
        dnsRules.add({'domain_suffix': suffixes, 'server': 'direct-dns'});
      }
    }

    return {
      'log': {
        'level': settings.logLevel,
        'timestamp': true,
      },
      'dns': {
        'servers': dnsServers,
        'rules': dnsRules,
        'final': 'remote-dns',
        'strategy': settings.ipv6Mode == Ipv6Mode.disable
            ? 'ipv4_only'
            : (settings.ipv6Mode == Ipv6Mode.prefer
                ? 'prefer_ipv6'
                : 'prefer_ipv4'),
        'independent_cache': settings.independentDnsCache,
      },
      'inbounds': inbounds,
      'outbounds': [
        proxyOutbound,
        {'type': 'direct', 'tag': 'direct'},
      ],
      'route': {
        'rules': routeRules,
        'final': 'proxy',
        'auto_detect_interface': true,
      },
      'experimental': {
        'clash_api': {
          'external_controller': '127.0.0.1:${settings.clashApiPort}',
        },
      },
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
        final addr = (p['address'] ?? '172.16.0.2/32')
            .toString()
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
        return {
          'type': 'wireguard',
          'tag': 'proxy',
          'server': config.server,
          'server_port': config.port,
          'local_address': addr.isEmpty ? ['172.16.0.2/32'] : addr,
          'private_key': p['privateKey'] ?? '',
          'peer_public_key': p['publicKey'] ?? '',
          'mtu': (p['mtu'] as int?) ?? 1280,
        };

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
        'service_name': serviceName.isNotEmpty ? serviceName : path.replaceFirst('/', ''),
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

    final fp = (p['fp'] ?? 'chrome').toString();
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
        return ['ir', 'shaparak.ir', 'bmi.ir', 'digikala.com', 'aparat.com', 'divar.ir', 'snapp.ir'];
      case RegionPreset.russia:
        return ['ru', 'rf', 'su', 'yandex.ru', 'vk.com'];
      case RegionPreset.china:
        return ['cn', 'baidu.com', 'qq.com', 'taobao.com'];
      case RegionPreset.global:
        return [];
    }
  }
}
