import 'dart:convert';
import '../../models/vpn_config.dart';

/// Universal VPN subscription and proxy URI parser.
/// Supports VLESS, VMess, Trojan, Shadowsocks, Hysteria2, Hysteria, TUIC,
/// WireGuard, SOCKS5, HTTP, and SSH (plain lines or Base64-encoded bundles).
class VpnUriParser {
  VpnUriParser._();

  static const _supportedSchemes = [
    'vless://',
    'vmess://',
    'trojan://',
    'ss://',
    'hysteria2://',
    'hy2://',
    'hysteria://',
    'hy://',
    'tuic://',
    'wireguard://',
    'wg://',
    'socks://',
    'socks5://',
    'http://',
    'https://',
    'ssh://',
  ];

  /// Parses raw subscription text (plain URI list or Base64-encoded list).
  static List<VpnConfig> parseSubscriptionBody(
    String body, {
    required String subscriptionId,
    int maxConfigs = 500,
  }) {
    var content = body.trim();
    if (content.isEmpty) return [];

    // Try Base64 decoding if body does not directly contain known URI schemes
    final hasDirectScheme = _supportedSchemes.any(
      (scheme) => content.contains(scheme),
    );
    if (!hasDirectScheme) {
      final decoded = _tryDecodeBase64(content);
      if (decoded != null &&
          _supportedSchemes.any((scheme) => decoded.contains(scheme))) {
        content = decoded;
      }
    }

    final lines = content.split(RegExp(r'\r?\n'));
    final results = <VpnConfig>[];
    final seenUris = <String>{};

    for (var i = 0; i < lines.length && results.length < maxConfigs; i++) {
      final line = lines[i].trim();
      if (line.isEmpty || line.startsWith('#') || line.startsWith('//')) {
        continue;
      }
      if (!seenUris.add(line)) continue;

      final parsed = parseUri(
        line,
        subscriptionId: subscriptionId,
        indexHint: results.length,
      );
      if (parsed != null) {
        results.add(parsed);
      }
    }

    return results;
  }

  static VpnConfig? parseUri(
    String rawUri, {
    required String subscriptionId,
    int indexHint = 0,
  }) {
    final trimmed = rawUri.trim();
    if (trimmed.isEmpty) return null;

    final lower = trimmed.toLowerCase();
    try {
      if (lower.startsWith('vless://')) {
        return _parseVless(trimmed, subscriptionId, indexHint);
      }
      if (lower.startsWith('vmess://')) {
        return _parseVmess(trimmed, subscriptionId, indexHint);
      }
      if (lower.startsWith('trojan://')) {
        return _parseTrojan(trimmed, subscriptionId, indexHint);
      }
      if (lower.startsWith('ss://')) {
        return _parseShadowsocks(trimmed, subscriptionId, indexHint);
      }
      if (lower.startsWith('hysteria2://') || lower.startsWith('hy2://')) {
        return _parseHysteria2(trimmed, subscriptionId, indexHint);
      }
      if (lower.startsWith('hysteria://') || lower.startsWith('hy://')) {
        return _parseHysteria(trimmed, subscriptionId, indexHint);
      }
      if (lower.startsWith('tuic://')) {
        return _parseTuic(trimmed, subscriptionId, indexHint);
      }
      if (lower.startsWith('wireguard://') || lower.startsWith('wg://')) {
        return _parseWireGuard(trimmed, subscriptionId, indexHint);
      }
      if (lower.startsWith('socks://') || lower.startsWith('socks5://')) {
        return _parseSocksOrHttp(
          trimmed,
          subscriptionId,
          indexHint,
          VpnProtocol.socks,
        );
      }
      if (lower.startsWith('http://') || lower.startsWith('https://')) {
        return _parseSocksOrHttp(
          trimmed,
          subscriptionId,
          indexHint,
          VpnProtocol.http,
        );
      }
      if (lower.startsWith('ssh://')) {
        return _parseSsh(trimmed, subscriptionId, indexHint);
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  static VpnConfig? _parseVless(
    String raw,
    String subscriptionId,
    int indexHint,
  ) {
    final uri = Uri.parse(raw);
    if (uri.host.isEmpty || uri.userInfo.isEmpty) return null;
    final q = uri.queryParameters;
    final port = uri.hasPort ? uri.port : 443;
    final remark = _decodeRemark(uri.fragment, '${uri.host}:$port');
    final transport = (q['type'] ?? 'tcp').toLowerCase();
    final security = (q['security'] ?? 'none').toLowerCase();

    return VpnConfig(
      id: _makeId(subscriptionId, raw, indexHint),
      subscriptionId: subscriptionId,
      name: remark,
      protocol: VpnProtocol.vless,
      server: uri.host,
      port: port,
      rawUri: raw,
      transport: transport,
      security: security,
      countryFlag: extractFlagEmoji(remark),
      params: {
        'uuid': Uri.decodeComponent(uri.userInfo),
        'flow': q['flow'] ?? '',
        'encryption': q['encryption'] ?? 'none',
        'sni': q['sni'] ?? q['peer'] ?? '',
        'fp': q['fp'] ?? 'chrome',
        'pbk': q['pbk'] ?? '',
        'sid': q['sid'] ?? '',
        'spx': q['spx'] ?? '',
        'alpn': q['alpn'] ?? '',
        'path': q['path'] ?? '/',
        'host': q['host'] ?? '',
        'serviceName': q['serviceName'] ?? q['service_name'] ?? '',
        'headerType': q['headerType'] ?? 'none',
        'insecure': q['allowInsecure'] == '1' || q['insecure'] == '1',
      },
    );
  }

  static VpnConfig? _parseVmess(
    String raw,
    String subscriptionId,
    int indexHint,
  ) {
    final payload = raw.substring('vmess://'.length).trim();
    final decoded = _tryDecodeBase64(payload);
    if (decoded == null) return null;
    final data = jsonDecode(decoded);
    if (data is! Map<String, dynamic>) return null;

    final server = (data['add'] ?? '').toString().trim();
    final port = int.tryParse((data['port'] ?? '443').toString()) ?? 443;
    final uuid = (data['id'] ?? '').toString().trim();
    if (server.isEmpty || uuid.isEmpty) return null;

    final remark = (data['ps'] ?? '').toString().trim().isNotEmpty
        ? data['ps'].toString().trim()
        : '$server:$port';
    final net = (data['net'] ?? 'tcp').toString().toLowerCase();
    final tls = (data['tls'] ?? '').toString().toLowerCase();
    final security = tls == 'tls' ? 'tls' : 'none';

    return VpnConfig(
      id: _makeId(subscriptionId, raw, indexHint),
      subscriptionId: subscriptionId,
      name: remark,
      protocol: VpnProtocol.vmess,
      server: server,
      port: port,
      rawUri: raw,
      transport: net,
      security: security,
      countryFlag: extractFlagEmoji(remark),
      params: {
        'uuid': uuid,
        'alterId': int.tryParse((data['aid'] ?? '0').toString()) ?? 0,
        'cipher': (data['scy'] ?? 'auto').toString(),
        'sni': (data['sni'] ?? data['host'] ?? '').toString(),
        'host': (data['host'] ?? '').toString(),
        'path': (data['path'] ?? '/').toString(),
        'headerType': (data['type'] ?? 'none').toString(),
        'alpn': (data['alpn'] ?? '').toString(),
        'fp': (data['fp'] ?? 'chrome').toString(),
      },
    );
  }

  static VpnConfig? _parseTrojan(
    String raw,
    String subscriptionId,
    int indexHint,
  ) {
    final uri = Uri.parse(raw);
    if (uri.host.isEmpty || uri.userInfo.isEmpty) return null;
    final q = uri.queryParameters;
    final port = uri.hasPort ? uri.port : 443;
    final remark = _decodeRemark(uri.fragment, '${uri.host}:$port');
    final transport = (q['type'] ?? 'tcp').toLowerCase();
    final security = (q['security'] ?? 'tls').toLowerCase();

    return VpnConfig(
      id: _makeId(subscriptionId, raw, indexHint),
      subscriptionId: subscriptionId,
      name: remark,
      protocol: VpnProtocol.trojan,
      server: uri.host,
      port: port,
      rawUri: raw,
      transport: transport,
      security: security,
      countryFlag: extractFlagEmoji(remark),
      params: {
        'password': Uri.decodeComponent(uri.userInfo),
        'sni': q['sni'] ?? q['peer'] ?? uri.host,
        'fp': q['fp'] ?? 'chrome',
        'pbk': q['pbk'] ?? '',
        'sid': q['sid'] ?? '',
        'alpn': q['alpn'] ?? '',
        'path': q['path'] ?? '/',
        'host': q['host'] ?? '',
        'serviceName': q['serviceName'] ?? '',
        'insecure': q['allowInsecure'] == '1' || q['insecure'] == '1',
      },
    );
  }

  static VpnConfig? _parseShadowsocks(
    String raw,
    String subscriptionId,
    int indexHint,
  ) {
    var body = raw.substring('ss://'.length);
    var remark = '';
    final hashIdx = body.indexOf('#');
    if (hashIdx >= 0) {
      remark = _decodeRemark(body.substring(hashIdx + 1), '');
      body = body.substring(0, hashIdx);
    }

    String method = '';
    String password = '';
    String server = '';
    int port = 443;

    if (body.contains('@')) {
      // SIP002: ss://base64(method:password)@host:port/?plugin=...
      final atIdx = body.lastIndexOf('@');
      final rawUserPart = body.substring(0, atIdx).trim();
      final hostPart = body.substring(atIdx + 1).split('?').first.replaceAll('/', '');

      // Decode percent-encoding first (many subs encode trailing '=' as '%3D')
      String userPart = rawUserPart;
      try {
        userPart = Uri.decodeComponent(rawUserPart);
      } catch (_) {}

      String decodedUser = userPart;
      if (!userPart.contains(':')) {
        decodedUser = _tryDecodeBase64(userPart) ?? userPart;
      }

      final colonIdx = decodedUser.indexOf(':');
      if (colonIdx <= 0) return null;
      method = decodedUser.substring(0, colonIdx).trim();
      password = decodedUser.substring(colonIdx + 1);

      final hostUri = Uri.parse('ss://$hostPart');
      server = hostUri.host;
      port = hostUri.hasPort ? hostUri.port : 443;
    } else {
      // Legacy: ss://base64(method:password@host:port)
      final clean = body.split('?').first;
      final decoded = _tryDecodeBase64(clean);
      if (decoded == null || !decoded.contains('@')) return null;
      final atIdx = decoded.lastIndexOf('@');
      final userPart = decoded.substring(0, atIdx);
      final hostPart = decoded.substring(atIdx + 1);
      final colonIdx = userPart.indexOf(':');
      if (colonIdx <= 0) return null;
      method = userPart.substring(0, colonIdx);
      password = userPart.substring(colonIdx + 1);
      final hostUri = Uri.parse('ss://$hostPart');
      server = hostUri.host;
      port = hostUri.hasPort ? hostUri.port : 443;
    }

    if (server.isEmpty || method.isEmpty) return null;
    if (remark.isEmpty) remark = '$server:$port';

    return VpnConfig(
      id: _makeId(subscriptionId, raw, indexHint),
      subscriptionId: subscriptionId,
      name: remark,
      protocol: VpnProtocol.shadowsocks,
      server: server,
      port: port,
      rawUri: raw,
      transport: 'tcp',
      security: method,
      countryFlag: extractFlagEmoji(remark),
      params: {
        'method': method,
        'password': password,
      },
    );
  }

  static VpnConfig? _parseHysteria2(
    String raw,
    String subscriptionId,
    int indexHint,
  ) {
    final normalized = raw.replaceFirst(RegExp(r'^hy2://', caseSensitive: false), 'hysteria2://');
    final uri = Uri.parse(normalized);
    if (uri.host.isEmpty) return null;
    final q = uri.queryParameters;
    final port = uri.hasPort ? uri.port : 443;
    final remark = _decodeRemark(uri.fragment, '${uri.host}:$port');

    return VpnConfig(
      id: _makeId(subscriptionId, raw, indexHint),
      subscriptionId: subscriptionId,
      name: remark,
      protocol: VpnProtocol.hysteria2,
      server: uri.host,
      port: port,
      rawUri: raw,
      transport: 'quic',
      security: 'tls',
      countryFlag: extractFlagEmoji(remark),
      params: {
        'password': Uri.decodeComponent(uri.userInfo),
        'sni': q['sni'] ?? uri.host,
        'obfs': q['obfs'] ?? '',
        'obfsPassword': q['obfs-password'] ?? '',
        'insecure': q['insecure'] == '1' || q['allowInsecure'] == '1',
        'upMbps': int.tryParse(q['upmbps'] ?? '') ?? 50,
        'downMbps': int.tryParse(q['downmbps'] ?? '') ?? 100,
      },
    );
  }

  static VpnConfig? _parseHysteria(
    String raw,
    String subscriptionId,
    int indexHint,
  ) {
    final normalized = raw.replaceFirst(RegExp(r'^hy://', caseSensitive: false), 'hysteria://');
    final uri = Uri.parse(normalized);
    if (uri.host.isEmpty) return null;
    final q = uri.queryParameters;
    final port = uri.hasPort ? uri.port : 443;
    final remark = _decodeRemark(uri.fragment, '${uri.host}:$port');

    return VpnConfig(
      id: _makeId(subscriptionId, raw, indexHint),
      subscriptionId: subscriptionId,
      name: remark,
      protocol: VpnProtocol.hysteria,
      server: uri.host,
      port: port,
      rawUri: raw,
      transport: q['protocol'] ?? 'udp',
      security: 'tls',
      countryFlag: extractFlagEmoji(remark),
      params: {
        'auth': q['auth'] ?? Uri.decodeComponent(uri.userInfo),
        'sni': q['peer'] ?? q['sni'] ?? uri.host,
        'obfs': q['obfsParam'] ?? q['obfs'] ?? '',
        'alpn': q['alpn'] ?? '',
        'insecure': q['insecure'] == '1',
        'upMbps': int.tryParse(q['upmbps'] ?? '') ?? 30,
        'downMbps': int.tryParse(q['downmbps'] ?? '') ?? 100,
      },
    );
  }

  static VpnConfig? _parseTuic(
    String raw,
    String subscriptionId,
    int indexHint,
  ) {
    final uri = Uri.parse(raw);
    if (uri.host.isEmpty) return null;
    final q = uri.queryParameters;
    final port = uri.hasPort ? uri.port : 443;
    final remark = _decodeRemark(uri.fragment, '${uri.host}:$port');
    final userParts = uri.userInfo.split(':');
    final uuid = userParts.isNotEmpty ? Uri.decodeComponent(userParts[0]) : '';
    final password =
        userParts.length > 1 ? Uri.decodeComponent(userParts.sublist(1).join(':')) : '';

    return VpnConfig(
      id: _makeId(subscriptionId, raw, indexHint),
      subscriptionId: subscriptionId,
      name: remark,
      protocol: VpnProtocol.tuic,
      server: uri.host,
      port: port,
      rawUri: raw,
      transport: 'quic',
      security: 'tls',
      countryFlag: extractFlagEmoji(remark),
      params: {
        'uuid': uuid,
        'password': password,
        'sni': q['sni'] ?? uri.host,
        'alpn': q['alpn'] ?? 'h3',
        'congestionControl': q['congestion_control'] ?? 'bbr',
        'udpRelayMode': q['udp_relay_mode'] ?? 'native',
        'insecure': q['allow_insecure'] == '1' || q['insecure'] == '1',
      },
    );
  }

  static VpnConfig? _parseWireGuard(
    String raw,
    String subscriptionId,
    int indexHint,
  ) {
    final normalized = raw.replaceFirst(RegExp(r'^wg://', caseSensitive: false), 'wireguard://');
    final uri = Uri.parse(normalized);
    if (uri.host.isEmpty) return null;
    final q = uri.queryParameters;
    final port = uri.hasPort ? uri.port : 51820;
    final remark = _decodeRemark(uri.fragment, 'WG ${uri.host}:$port');

    return VpnConfig(
      id: _makeId(subscriptionId, raw, indexHint),
      subscriptionId: subscriptionId,
      name: remark,
      protocol: VpnProtocol.wireguard,
      server: uri.host,
      port: port,
      rawUri: raw,
      transport: 'udp',
      security: 'noise',
      countryFlag: extractFlagEmoji(remark),
      params: {
        'privateKey': Uri.decodeComponent(uri.userInfo),
        'publicKey': q['publickey'] ?? q['peer_public_key'] ?? '',
        'address': q['address'] ?? '172.16.0.2/32',
        'reserved': q['reserved'] ?? '',
        'mtu': int.tryParse(q['mtu'] ?? '') ?? 1280,
      },
    );
  }

  static VpnConfig? _parseSocksOrHttp(
    String raw,
    String subscriptionId,
    int indexHint,
    VpnProtocol protocol,
  ) {
    final uri = Uri.parse(raw);
    if (uri.host.isEmpty) return null;
    final port = uri.hasPort ? uri.port : (protocol == VpnProtocol.socks ? 1080 : 8080);
    final remark = _decodeRemark(uri.fragment, '${uri.host}:$port');
    final userParts = uri.userInfo.split(':');

    return VpnConfig(
      id: _makeId(subscriptionId, raw, indexHint),
      subscriptionId: subscriptionId,
      name: remark,
      protocol: protocol,
      server: uri.host,
      port: port,
      rawUri: raw,
      transport: 'tcp',
      security: raw.toLowerCase().startsWith('https://') ? 'tls' : 'none',
      countryFlag: extractFlagEmoji(remark),
      params: {
        'username': userParts.isNotEmpty ? Uri.decodeComponent(userParts[0]) : '',
        'password': userParts.length > 1
            ? Uri.decodeComponent(userParts.sublist(1).join(':'))
            : '',
      },
    );
  }

  static VpnConfig? _parseSsh(
    String raw,
    String subscriptionId,
    int indexHint,
  ) {
    final uri = Uri.parse(raw);
    if (uri.host.isEmpty) return null;
    final port = uri.hasPort ? uri.port : 22;
    final remark = _decodeRemark(uri.fragment, 'SSH ${uri.host}:$port');
    final userParts = uri.userInfo.split(':');

    return VpnConfig(
      id: _makeId(subscriptionId, raw, indexHint),
      subscriptionId: subscriptionId,
      name: remark,
      protocol: VpnProtocol.ssh,
      server: uri.host,
      port: port,
      rawUri: raw,
      transport: 'tcp',
      security: 'ssh',
      countryFlag: extractFlagEmoji(remark),
      params: {
        'user': userParts.isNotEmpty ? Uri.decodeComponent(userParts[0]) : 'root',
        'password': userParts.length > 1
            ? Uri.decodeComponent(userParts.sublist(1).join(':'))
            : '',
      },
    );
  }

  static String? _tryDecodeBase64(String input) {
    try {
      var normalized = input.replaceAll(RegExp(r'\s+'), '');
      normalized = normalized.replaceAll('-', '+').replaceAll('_', '/');
      final mod = normalized.length % 4;
      if (mod > 0) {
        normalized += '=' * (4 - mod);
      }
      return utf8.decode(base64Decode(normalized), allowMalformed: true);
    } catch (_) {
      return null;
    }
  }

  static String _decodeRemark(String fragment, String fallback) {
    if (fragment.trim().isEmpty) return fallback;
    try {
      final decoded = Uri.decodeComponent(fragment).trim();
      return decoded.isEmpty ? fallback : decoded;
    } catch (_) {
      return fragment.trim().isEmpty ? fallback : fragment.trim();
    }
  }

  static String? extractFlagEmoji(String text) {
    final runes = text.runes.toList();
    for (var i = 0; i < runes.length - 1; i++) {
      final r1 = runes[i];
      final r2 = runes[i + 1];
      if (r1 >= 0x1F1E6 && r1 <= 0x1F1FF && r2 >= 0x1F1E6 && r2 <= 0x1F1FF) {
        return String.fromCharCodes([r1, r2]);
      }
    }
    return null;
  }

  static String _makeId(String subId, String raw, int idx) {
    final hash = raw.hashCode.toUnsigned(32).toRadixString(16);
    return '${subId}_${idx}_$hash';
  }
}
