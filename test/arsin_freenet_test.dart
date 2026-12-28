import 'dart:convert';
import 'package:arsin_freenet/core/utils/formatters.dart';
import 'package:arsin_freenet/main.dart';
import 'package:arsin_freenet/models/app_settings.dart';
import 'package:arsin_freenet/models/subscription.dart';
import 'package:arsin_freenet/models/vpn_config.dart';
import 'package:arsin_freenet/providers/app_controller.dart';
import 'package:arsin_freenet/services/catalog/mahsa_catalog_service.dart';
import 'package:arsin_freenet/services/parser/vpn_uri_parser.dart';
import 'package:arsin_freenet/services/ping/speed_test_service.dart';
import 'package:arsin_freenet/services/singbox/singbox_config_builder.dart';
import 'package:arsin_freenet/services/updater/app_updater_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('MahsaCatalogService MCI & MTN operator catalogs', () {
    test('parses MCI and MTN directory contents cleanly into two categories', () {
      final sampleMci = [
        {
          'type': 'file',
          'name': 'sub_2.txt',
          'size': 9028,
          'download_url':
              'https://raw.githubusercontent.com/mahsanet/MahsaFreeConfig/main/mci/sub_2.txt',
          'html_url':
              'https://github.com/mahsanet/MahsaFreeConfig/blob/main/mci/sub_2.txt',
        },
        {
          'type': 'file',
          'name': 'sub_1.txt',
          'size': 7992,
          'download_url':
              'https://raw.githubusercontent.com/mahsanet/MahsaFreeConfig/main/mci/sub_1.txt',
          'html_url':
              'https://github.com/mahsanet/MahsaFreeConfig/blob/main/mci/sub_1.txt',
        },
      ];

      final mciItems = MahsaCatalogService.parseDirectoryContentsJson(
        sampleMci,
        owner: 'mahsanet',
        repo: 'MahsaFreeConfig',
        branch: 'main',
        folder: 'mci',
        category: OperatorCategory.mci,
        lastUpdatedDate: '2026-12-25',
        lastUpdatedTime: '04:30',
      );

      expect(mciItems.length, 2);
      expect(mciItems[0].index, 1);
      expect(mciItems[0].operatorCategory, OperatorCategory.mci);
      expect(mciItems[0].displayConfigTitle(isPersian: true),
          'همراه اول • اشتراک ۱ (sub_1.txt)');
      expect(mciItems[0].displayConfigTitle(isPersian: false),
          'MCI • Sub #1 (sub_1.txt)');
      expect(mciItems[0].lastUpdatedLabel, '2026-12-25 • 04:30');

      final mtnItems = MahsaCatalogService.parseDirectoryContentsJson(
        [
          {
            'type': 'file',
            'name': 'sub_1.txt',
            'size': 9212,
            'download_url':
                'https://raw.githubusercontent.com/mahsanet/MahsaFreeConfig/main/mtn/sub_1.txt',
          },
        ],
        owner: 'mahsanet',
        repo: 'MahsaFreeConfig',
        branch: 'main',
        folder: 'mtn',
        category: OperatorCategory.mtn,
      );
      expect(mtnItems.length, 1);
      expect(mtnItems[0].operatorCategory, OperatorCategory.mtn);
      expect(mtnItems[0].displayConfigTitle(isPersian: true),
          'ایرانسل • اشتراک ۱ (sub_1.txt)');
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

    test('parses percent-encoded Base64 Shadowsocks & validates sing-box safety', () {
      final ssPercent =
          'ss://YWVzLTI1Ni1nY206WlJwZ2FCZUd4dEVOSVhndmhwa1pCS3o5R25XUlMyZFljeDlPK2EyaXdOND0%3D@149.102.239.195:19999#%40V2rayng_Fast';
      final parsed = VpnUriParser.parseUri(ssPercent, subscriptionId: 'mci1');
      expect(parsed, isNotNull);
      expect(parsed!.protocol, VpnProtocol.shadowsocks);
      expect(parsed.params['method'], 'aes-256-gcm');
      expect(SingBoxConfigBuilder.isValidForSingBox(parsed), isTrue);

      const brokenSs = VpnConfig(
        id: 'bad',
        subscriptionId: 's',
        name: 'Bad',
        protocol: VpnProtocol.shadowsocks,
        server: '1.2.3.4',
        port: 443,
        rawUri: 'ss://bad',
        params: {'method': 'invalid-cipher-xyz', 'password': '123'},
      );
      expect(SingBoxConfigBuilder.isValidForSingBox(brokenSs), isFalse);
    });
  });

  group('SingBoxConfigBuilder (sing-box 1.14 native schema)', () {
    test('generates typed DNS servers, default_domain_resolver, Iran bypass & TLS fragment', () {
      final cfg = VpnUriParser.parseUri(
        'vless://7d4a8e01-a063-4745-a791-e24233a14a5d@example.com:443?security=reality&pbk=pub&sid=12&sni=yahoo.com&fp=chrome#IranTest',
        subscriptionId: 's1',
      )!;
      const settings = AppSettings(
        region: RegionPreset.iran,
        bypassLocalRegion: true,
        bypassMicrosoft: true,
        blockAds: true,
        enableGeoRuleSets: false,
        enableFakeDns: true,
        enableLanShare: true,
        lanSharePort: 12338,
        enableTlsFragment: true,
        mixedPort: 12334,
        clashApiPort: 19090,
      );

      final map = SingBoxConfigBuilder.buildConfigMap(
        config: cfg,
        settings: settings,
        enableTunInbound: true,
      );

      final dnsServers = (map['dns'] as Map)['servers'] as List<dynamic>;
      expect((dnsServers[0] as Map)['type'], 'tcp');
      expect((dnsServers[1] as Map)['type'], 'udp');
      expect((dnsServers[2] as Map)['type'], 'fakeip');

      final inbounds = map['inbounds'] as List<dynamic>;
      expect(inbounds.any((i) => (i as Map)['tag'] == 'tun-in'), isTrue);
      expect(inbounds.any((i) => (i as Map)['tag'] == 'lan-share-in'), isTrue);

      final route = map['route'] as Map<String, dynamic>;
      expect((route['default_domain_resolver'] as Map)['server'], 'direct-dns');
      expect(route.containsKey('rule_set'), isFalse);

      final outbounds = map['outbounds'] as List<dynamic>;
      final proxy = outbounds.first as Map<String, dynamic>;
      expect(proxy['type'], 'vless');
      expect(proxy['tcp_keep_alive'], '25s');
      expect((proxy['tls'] as Map)['fragment'], isTrue);

      // Verify batch URL-test ping config builder & defaults
      final batch = SingBoxConfigBuilder.buildBatchPingConfig(
        configs: [cfg],
        settings: settings,
        testApiPort: 19199,
      );
      expect(batch.configIdToTag[cfg.id], 'p_0');
      expect(batch.configJson, contains('127.0.0.1:19199'));
      expect(const AppSettings().maxConfigsPerSub, 100);
      expect(const AppSettings().enableGeoRuleSets, isFalse);
      expect(
        const AppSettings().connectionTestUrl,
        'http://captive.apple.com/hotspot-detect.html',
      );
    });

    test('places WireGuard into sing-box 1.14 endpoints block', () {
      final wg = VpnUriParser.parseUri(
        'wireguard://privkey123@wg.example.com:51820?publickey=pubkey456&address=172.16.0.2/32#WG-DE',
        subscriptionId: 's2',
      )!;
      final map = SingBoxConfigBuilder.buildConfigMap(
        config: wg,
        settings: const AppSettings(),
        enableTunInbound: false,
      );
      expect(map['endpoints'], isA<List<dynamic>>());
      expect(((map['endpoints'] as List).first as Map)['type'], 'wireguard');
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
      expect(Formatters.formatMbps(12.34), '12.3 Mbps');
      expect(Formatters.formatMbps(5.5, persian: true), '۵.۵۰ Mbps');
    });

    test('filters configs for speed test scope (all / goodPing / allPinged)', () {
      final list = [
        const VpnConfig(
          id: '1',
          subscriptionId: 's',
          name: 'Fast',
          protocol: VpnProtocol.vless,
          server: '1.1.1.1',
          port: 443,
          rawUri: 'vless://1',
          params: {'uuid': '11111111-1111-1111-1111-111111111111'},
          pingMs: 180,
        ),
        const VpnConfig(
          id: '2',
          subscriptionId: 's',
          name: 'Slow',
          protocol: VpnProtocol.vless,
          server: '2.2.2.2',
          port: 443,
          rawUri: 'vless://2',
          params: {'uuid': '11111111-1111-1111-1111-111111111111'},
          pingMs: 1100,
        ),
        const VpnConfig(
          id: '3',
          subscriptionId: 's',
          name: 'Dead',
          protocol: VpnProtocol.vless,
          server: '3.3.3.3',
          port: 443,
          rawUri: 'vless://3',
          params: {'uuid': '11111111-1111-1111-1111-111111111111'},
          pingMs: -1,
        ),
        const VpnConfig(
          id: '4',
          subscriptionId: 's',
          name: 'Untested',
          protocol: VpnProtocol.vless,
          server: '4.4.4.4',
          port: 443,
          rawUri: 'vless://4',
          params: {'uuid': '11111111-1111-1111-1111-111111111111'},
        ),
      ];

      expect(SpeedTestService.filterConfigs(list, SpeedTestFilter.all).length, 4);
      expect(
        SpeedTestService.filterConfigs(list, SpeedTestFilter.goodPing)
            .map((e) => e.id)
            .toList(),
        ['1'],
      );
      expect(
        SpeedTestService.filterConfigs(list, SpeedTestFilter.allPinged)
            .map((e) => e.id)
            .toList(),
        ['1', '2'],
      );

      final speedCfg = SingBoxConfigBuilder.buildBatchSpeedTestConfig(
        configs: list,
        settings: const AppSettings(),
        proxyPort: 19205,
        apiPort: 19206,
        bindInterface: 'Wi-Fi 2',
        bindIpv4: '192.168.1.5',
      );
      expect(speedCfg.configIdToTag['1'], 's_0');
      expect(speedCfg.configJson, contains('speed-select'));
      expect(speedCfg.configJson, contains('19205'));
      expect(speedCfg.configJson, contains('"bind_interface":"Wi-Fi 2"'));
      expect(speedCfg.configJson, contains('"inet4_bind_address":"192.168.1.5"'));
    });
  });

  testWidgets(
      'ArsinFreeNetApp shows Mode Selection, Simple Mode (MCI/MTN/Personal), and Advanced Mode FA/EN',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final controller = AppController();
    await tester.runAsync(() => controller.initialize());

    await tester.pumpWidget(
      ArsinFreeNetApp(controller: controller, checkUpdateOnStart: false),
    );
    await tester.pump(const Duration(milliseconds: 150));

    // 1. Starts on Mode Selection Screen
    expect(find.text('ArsinFreeNet'), findsWidgets);
    expect(find.text('حالت ساده'), findsOneWidget);
    expect(find.text('حالت پیشرفته'), findsOneWidget);

    // 2. Enter Simple Mode & verify 3 operator/sub choices
    await tester.runAsync(() => controller.chooseUiMode(AppUiMode.simple));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('رایگان همراه اول'), findsOneWidget);
    expect(find.text('رایگان ایرانسل'), findsOneWidget);
    expect(find.text('ساب شخصی'), findsOneWidget);

    // 3. Switch to Advanced Mode & verify FA/EN bilingual Home
    await tester.runAsync(() => controller.chooseUiMode(AppUiMode.advanced));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('متصل نیست'), findsOneWidget);
    expect(find.text('اتصال به سریع‌ترین'), findsOneWidget);
    expect(find.text('یافتن بهترین کانفیگ‌ها'), findsOneWidget);

    await tester.runAsync(() => controller.toggleLanguage());
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('Disconnected'), findsOneWidget);

    controller.dispose();
  });
}
