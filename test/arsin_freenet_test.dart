import 'dart:convert';
import 'package:arsin_freenet/core/utils/formatters.dart';
import 'package:arsin_freenet/main.dart';
import 'package:arsin_freenet/models/app_settings.dart';
import 'package:arsin_freenet/models/vpn_config.dart';
import 'package:arsin_freenet/providers/app_controller.dart';
import 'package:arsin_freenet/services/catalog/goida_catalog_service.dart';
import 'package:arsin_freenet/services/parser/vpn_uri_parser.dart';
import 'package:arsin_freenet/services/singbox/singbox_config_builder.dart';
import 'package:arsin_freenet/services/updater/app_updater_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('GoidaCatalogService Markdown parser', () {
    test('parses live goida-vpn-configs README table accurately', () {
      const sampleReadme = '''
## 📊 Статус конфигов

| № | Файл | Источник | Время | Дата |
|--|--|--|--|--|
| 1 | [`1.txt`](https://github.com/aneek0/goida-vpn-configs/raw/refs/heads/main/githubmirror/1.txt) | [sakha1370/OpenRay](https://github.com/sakha1370/OpenRay/raw/refs/heads/main/output/all_valid_proxies.txt) | 22:18 (МСК) | 17.12.2026 |
| 5 | [`5.txt`](https://github.com/aneek0/goida-vpn-configs/raw/refs/heads/main/githubmirror/5.txt) | [miladtahanian/V2RayCFGDumper](https://raw.githubusercontent.com/miladtahanian/V2RayCFGDumper/refs/heads/main/sub.txt) | 18:06 (МСК) | 22.12.2026 |
| 26 | [`26.txt`](https://github.com/aneek0/goida-vpn-configs/raw/refs/heads/main/githubmirror/26.txt) | [Обход SNI/CIDR белых списков](https://github.com/aneek0/goida-vpn-configs/raw/refs/heads/main/githubmirror/26.txt) | 18:06 (МСК) | 22.12.2026 |
''';

      final items = GoidaCatalogService.parseReadmeCatalog(sampleReadme);
      expect(items.length, 3);
      expect(items[0].index, 1);
      expect(items[0].sourceName, 'sakha1370/OpenRay');
      expect(
        items[0].mirrorUrl,
        'https://raw.githubusercontent.com/aneek0/goida-vpn-configs/main/githubmirror/1.txt',
      );
      expect(items[0].lastUpdatedLabel, '17.12.2026 • 22:18 MSK');
      expect(items[2].index, 26);
      expect(items[2].isSpecialWhitelistBypass, isTrue);
    });
  });

  group('VpnUriParser universal protocol support', () {
    test('parses VLESS Reality, VMess, Trojan, SS, Hysteria2, TUIC, WG', () {
      final vmessPayload = base64Encode(
        utf8.encode(
          jsonEncode({
            'v': '2',
            'ps': '🇩🇪 Germany VMess',
            'add': '1.2.3.4',
            'port': '443',
            'id': '5c040f1d-45db-43bd-8d46-e4950e433735',
            'aid': '0',
            'net': 'ws',
            'tls': 'tls',
            'host': 'cdn.example.com',
            'path': '/ws',
          }),
        ),
      );
      final ssUser = base64Encode(utf8.encode('aes-256-gcm:secretpass'));

      final rawSub = '''
vless://7d4a8e01-a063-4745-a791-e24233a14a5d@146.235.18.14:443?flow=xtls-rprx-vision&fp=chrome&pbk=abc123&security=reality&sid=d819&sni=yahoo.com&type=tcp#%F0%9F%87%B8%F0%9F%87%ACSG-Reality
vmess://$vmessPayload
trojan://mypass@trojan.example.com:443?security=tls&sni=trojan.example.com#Trojan-NL
ss://$ssUser@ss.example.com:8388#SS-US
hysteria2://hy2pass@hy.example.com:443?sni=hy.example.com&obfs=salamander&obfs-password=obf#HY2-FI
tuic://11111111-1111-1111-1111-111111111111:tuicpass@tuic.example.com:443?sni=tuic.example.com#TUIC-JP
wireguard://privkey123@wg.example.com:51820?publickey=pubkey456&address=172.16.0.2/32#WG-DE
''';

      final configs = VpnUriParser.parseSubscriptionBody(
        rawSub,
        subscriptionId: 'sub1',
      );
      expect(configs.length, 7);
      expect(configs[0].protocol, VpnProtocol.vless);
      expect(configs[0].security, 'reality');
      expect(configs[0].countryFlag, '🇸🇬');

      expect(configs[1].protocol, VpnProtocol.vmess);
      expect(configs[1].transport, 'ws');
      expect(configs[1].countryFlag, '🇩🇪');

      expect(configs[2].protocol, VpnProtocol.trojan);
      expect(configs[3].protocol, VpnProtocol.shadowsocks);
      expect(configs[4].protocol, VpnProtocol.hysteria2);
      expect(configs[5].protocol, VpnProtocol.tuic);
      expect(configs[6].protocol, VpnProtocol.wireguard);
    });

    test('decodes Base64-wrapped subscription payloads', () {
      const inner = 'trojan://pass@example.org:443#TestNode';
      final b64 = base64Encode(utf8.encode(inner));
      final configs =
          VpnUriParser.parseSubscriptionBody(b64, subscriptionId: 'sub_b64');
      expect(configs.length, 1);
      expect(configs.first.protocol, VpnProtocol.trojan);
      expect(configs.first.name, 'TestNode');
    });
  });

  group('SingBoxConfigBuilder', () {
    test('generates valid sing-box JSON with Iran bypass & TLS fragment', () {
      final cfg = VpnUriParser.parseUri(
        'vless://7d4a8e01-a063-4745-a791-e24233a14a5d@example.com:443?security=reality&pbk=pub&sid=12&sni=yahoo.com&fp=chrome#IranTest',
        subscriptionId: 's1',
      )!;
      const settings = AppSettings(
        region: RegionPreset.iran,
        bypassLocalRegion: true,
        enableTlsFragment: true,
        mixedPort: 12334,
        clashApiPort: 19090,
      );

      final map = SingBoxConfigBuilder.buildConfigMap(
        config: cfg,
        settings: settings,
        enableTunInbound: false,
      );

      final outbounds = map['outbounds'] as List<dynamic>;
      final proxy = outbounds.first as Map<String, dynamic>;
      expect(proxy['type'], 'vless');
      expect((proxy['tls'] as Map)['fragment'], isTrue);
      expect(((proxy['tls'] as Map)['reality'] as Map)['public_key'], 'pub');

      final route = map['route'] as Map<String, dynamic>;
      final rules = route['rules'] as List<dynamic>;
      final hasIrBypass = rules.any(
        (r) =>
            r is Map &&
            r['domain_suffix'] is List &&
            (r['domain_suffix'] as List).contains('ir'),
      );
      expect(hasIrBypass, isTrue);
    });
  });

  group('Updater & Formatters', () {
    test('compares semantic versions properly', () {
      expect(
        AppUpdaterService.isNewerVersion(latest: '1.1.0', current: '1.0.0'),
        isTrue,
      );
      expect(
        AppUpdaterService.isNewerVersion(latest: '1.0.0', current: '1.0.0'),
        isFalse,
      );
      expect(
        AppUpdaterService.isNewerVersion(latest: '2.0.0', current: '1.9.9'),
        isTrue,
      );
    });

    test('formats Persian digits and speeds accurately', () {
      expect(Formatters.toPersianDigits('123ms'), '۱۲۳ms');
      expect(Formatters.formatBytes(1024 * 1024), '1.0 MB');
      expect(Formatters.formatPing(-1, persian: true), 'خطا');
    });
  });

  testWidgets('ArsinFreeNetApp renders bilingual UI and switches FA/EN',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final controller = AppController();
    await controller.initialize();

    await tester.pumpWidget(ArsinFreeNetApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('ArsinFreeNet'), findsWidgets);
    expect(find.text('متصل نیست'), findsOneWidget);

    // Switch language to English
    await controller.toggleLanguage();
    await tester.pumpAndSettle();
    expect(find.text('Disconnected'), findsOneWidget);
  });
}
