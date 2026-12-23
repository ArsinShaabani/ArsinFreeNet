import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/app_settings.dart';
import '../../providers/app_controller.dart';
import '../widgets/update_dialog.dart';

class SettingsPage extends StatefulWidget {
  final AppController controller;

  const SettingsPage({super.key, required this.controller});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _showLanPassword = false;

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _editTextSetting(
    BuildContext context, {
    required String title,
    required String initialValue,
    required ValueChanged<String> onSaved,
    TextInputType keyboardType = TextInputType.text,
    bool allowEmpty = false,
  }) async {
    final ctrl = TextEditingController(text: initialValue);
    final s = widget.controller.strings;
    final res = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          keyboardType: keyboardType,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(ctrl.text.trim()),
            child: Text(s.save),
          ),
        ],
      ),
    );
    if (res != null && (allowEmpty || res.isNotEmpty)) {
      onSaved(res);
    }
  }

  String _strategyLabel(DnsDomainStrategy st, bool isFa) {
    switch (st) {
      case DnsDomainStrategy.preferIpv4:
        return isFa ? 'ترجیح IPv4' : 'Prefer IPv4';
      case DnsDomainStrategy.ipv4Only:
        return isFa ? 'فقط IPv4' : 'IPv4 Only';
      case DnsDomainStrategy.preferIpv6:
        return isFa ? 'ترجیح IPv6' : 'Prefer IPv6';
      case DnsDomainStrategy.ipv6Only:
        return isFa ? 'فقط IPv6' : 'IPv6 Only';
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final s = controller.strings;
        final cfg = controller.settings;
        final isFa = cfg.isPersian;

        return Scaffold(
          appBar: AppBar(title: Text(s.navSettings)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
            children: [
              // 1. GENERAL (Hiddify-style)
              _SectionCard(
                icon: Icons.tune_rounded,
                title: s.settingsGeneral,
                children: [
                  ListTile(
                    leading: const Icon(Icons.translate_rounded),
                    title: Text(s.language),
                    trailing: SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'fa', label: Text('فارسی')),
                        ButtonSegment(value: 'en', label: Text('EN')),
                      ],
                      selected: {cfg.languageCode},
                      onSelectionChanged: (v) => controller.updateSettings(
                        cfg.copyWith(languageCode: v.first),
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.palette_outlined),
                    title: Text(s.theme),
                    trailing: DropdownButton<AppThemeOption>(
                      value: cfg.themeMode,
                      underline: const SizedBox.shrink(),
                      items: [
                        DropdownMenuItem(
                          value: AppThemeOption.dark,
                          child: Text(s.themeDark),
                        ),
                        DropdownMenuItem(
                          value: AppThemeOption.amoled,
                          child: Text(s.themeAmoled),
                        ),
                        DropdownMenuItem(
                          value: AppThemeOption.light,
                          child: Text(s.themeLight),
                        ),
                        DropdownMenuItem(
                          value: AppThemeOption.system,
                          child: Text(s.themeSystem),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          controller.updateSettings(cfg.copyWith(themeMode: v));
                        }
                      },
                    ),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.animation_rounded),
                    title: Text(isFa ? 'کاهش انیمیشن‌ها' : 'Reduce Animations'),
                    subtitle: Text(
                      isFa
                          ? 'نور دور دکمه اتصال ثابت می‌ماند تا باتری کمتر مصرف شود'
                          : 'Keeps connect glow static to save battery',
                    ),
                    value: cfg.reduceAnimations,
                    onChanged: (v) => controller.updateSettings(
                      cfg.copyWith(reduceAnimations: v),
                    ),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.flag_outlined),
                    title: Text(
                      isFa ? 'بررسی خودکار IP اتصال' : 'Auto-Check Connected IP',
                    ),
                    value: cfg.autoCheckIp,
                    onChanged: (v) => controller.updateSettings(
                      cfg.copyWith(autoCheckIp: v),
                    ),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.bolt_rounded),
                    title: Text(s.autoConnect),
                    value: cfg.autoConnectOnStart,
                    onChanged: (v) => controller.updateSettings(
                      cfg.copyWith(autoConnectOnStart: v),
                    ),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.power_settings_new_rounded),
                    title: Text(
                      isFa ? 'شروع هنگام ورود به سیستم' : 'Start on Login',
                    ),
                    value: cfg.startOnLogin,
                    onChanged: (v) => controller.updateSettings(
                      cfg.copyWith(startOnLogin: v),
                    ),
                  ),
                  if (!kIsWeb && Platform.isWindows) ...[
                    SwitchListTile(
                      secondary: const Icon(Icons.minimize_rounded),
                      title: Text(
                        isFa
                            ? 'کمینه در سینی کنار ساعت هنگام بستن'
                            : 'Minimize to System Tray on Close',
                      ),
                      subtitle: Text(
                        isFa
                            ? 'با زدن ضربدر پنجره، برنامه کنار ساعت فعال می‌ماند'
                            : 'Keeps VPN running in taskbar tray when closing window',
                      ),
                      value: cfg.minimizeToTrayOnClose,
                      onChanged: (v) => controller.updateSettings(
                        cfg.copyWith(minimizeToTrayOnClose: v),
                      ),
                    ),
                    SwitchListTile(
                      secondary: const Icon(Icons.arrow_downward_rounded),
                      title: Text(
                        isFa
                            ? 'کمینه در سینی هنگام کوچک‌کردن پنجره'
                            : 'Minimize to System Tray on Minimize',
                      ),
                      value: cfg.minimizeToTrayOnMinimize,
                      onChanged: (v) => controller.updateSettings(
                        cfg.copyWith(minimizeToTrayOnMinimize: v),
                      ),
                    ),
                    SwitchListTile(
                      secondary: const Icon(Icons.visibility_off_outlined),
                      title: Text(
                        isFa
                            ? 'شروع در حالت کمینه (سینی نوار ابزار)'
                            : 'Start Minimized to Tray',
                      ),
                      value: cfg.startMinimized,
                      onChanged: (v) => controller.updateSettings(
                        cfg.copyWith(startMinimized: v),
                      ),
                    ),
                  ],
                  if (!kIsWeb && Platform.isAndroid)
                    ListTile(
                      leading: Icon(
                        controller.isIgnoringBatteryOptimizations
                            ? Icons.battery_charging_full_rounded
                            : Icons.battery_alert_rounded,
                        color: controller.isIgnoringBatteryOptimizations
                            ? AppTheme.connectedEmerald
                            : AppTheme.warningAmber,
                      ),
                      title: Text(
                        isFa
                            ? 'حفظ اتصال VPN در پس‌زمینه (باتری)'
                            : 'Keep VPN Alive in Background (Battery)',
                      ),
                      subtitle: Text(
                        controller.isIgnoringBatteryOptimizations
                            ? (isFa
                                ? 'فعال • اندروید اتصال را قطع نمی‌کند'
                                : 'Enabled • Unrestricted background VPN')
                            : (isFa
                                ? 'توصیه‌شده • لمس کنید تا محدودیت باتری برداشته شود'
                                : 'Recommended • Tap to exempt from battery killer'),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: controller.requestAndroidBatteryExemption,
                    ),
                  SwitchListTile(
                    secondary: const Icon(Icons.memory_rounded),
                    title: Text(isFa ? 'محدودیت حافظه' : 'Memory Limit'),
                    subtitle: Text(
                      isFa
                          ? 'در صورت خطای کمبود حافظه در گوشی یا تلویزیون اندروید فعال کنید'
                          : 'Enable on low-RAM Android TV or phone devices',
                    ),
                    value: cfg.memoryLimit,
                    onChanged: (v) => controller.updateSettings(
                      cfg.copyWith(memoryLimit: v),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.link_rounded),
                    title: Text(isFa ? 'URL تست اتصال' : 'Connection Test URL'),
                    subtitle: Text(cfg.connectionTestUrl),
                    onTap: () => _editTextSetting(
                      context,
                      title: isFa ? 'URL تست اتصال' : 'Connection Test URL',
                      initialValue: cfg.connectionTestUrl,
                      onSaved: (v) => controller.updateSettings(
                        cfg.copyWith(connectionTestUrl: v),
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.timer_outlined),
                    title: Text(
                      isFa ? 'فاصله زمانی تست URL' : 'URL Test Interval',
                    ),
                    subtitle: Text(
                      isFa
                          ? '${Formatters.toPersianDigits('${cfg.urlTestIntervalMinutes}')} دقیقه'
                          : '${cfg.urlTestIntervalMinutes} minutes',
                    ),
                    onTap: () => _editTextSetting(
                      context,
                      title: isFa ? 'فاصله زمانی (دقیقه)' : 'Interval (minutes)',
                      initialValue: '${cfg.urlTestIntervalMinutes}',
                      keyboardType: TextInputType.number,
                      onSaved: (v) {
                        final m = int.tryParse(v);
                        if (m != null && m >= 1 && m <= 120) {
                          controller.updateSettings(
                            cfg.copyWith(urlTestIntervalMinutes: m),
                          );
                        }
                      },
                    ),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.verified_user_outlined),
                    title: Text(
                      isFa
                          ? 'استفاده از TLS سیستم در صورت امکان'
                          : 'Use System TLS When Possible',
                    ),
                    value: cfg.useSystemTls,
                    onChanged: (v) => controller.updateSettings(
                      cfg.copyWith(useSystemTls: v),
                    ),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.tv_rounded),
                    title: Text(s.tvMode),
                    value: cfg.tvModeOverride,
                    onChanged: (v) => controller.updateSettings(
                      cfg.copyWith(tvModeOverride: v),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // 2. ROUTING & GEOLOCATION (Matches Hiddify Rules Screenshot)
              _SectionCard(
                icon: Icons.alt_route_rounded,
                title: isFa
                    ? 'قوانین مسیریابی و مکان‌یابی (GeoLocation)'
                    : 'Routing & GeoLocation Rules',
                children: [
                  ListTile(
                    leading: const Icon(Icons.public_rounded),
                    title: Text(s.regionPreset),
                    trailing: DropdownButton<RegionPreset>(
                      value: cfg.region,
                      underline: const SizedBox.shrink(),
                      items: [
                        DropdownMenuItem(
                          value: RegionPreset.iran,
                          child: Text(s.regionIran),
                        ),
                        DropdownMenuItem(
                          value: RegionPreset.russia,
                          child: Text(s.regionRussia),
                        ),
                        DropdownMenuItem(
                          value: RegionPreset.china,
                          child: Text(s.regionChina),
                        ),
                        DropdownMenuItem(
                          value: RegionPreset.global,
                          child: Text(s.regionGlobal),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          controller.updateSettings(cfg.copyWith(region: v));
                        }
                      },
                    ),
                  ),
                  _RuleToggleTile(
                    title: isFa ? 'دور زدن LAN' : 'Bypass LAN',
                    actionLabel: isFa
                        ? 'مستقیم (بدون فیلترشکن)'
                        : 'Direct (No VPN)',
                    actionColor: AppTheme.connectedEmerald,
                    badges: isFa ? const ['IP CIDR مقصد | ۱۲'] : const ['Private CIDR | 12'],
                    value: cfg.bypassLan,
                    onChanged: (v) =>
                        controller.updateSettings(cfg.copyWith(bypassLan: v)),
                  ),
                  _RuleToggleTile(
                    title: isFa ? 'سرویس‌های مایکروسافت' : 'Microsoft Services',
                    actionLabel: isFa
                        ? 'مستقیم (بدون فیلترشکن)'
                        : 'Direct (No VPN)',
                    actionColor: AppTheme.connectedEmerald,
                    badges: const ['URLset | 1', 'domain_suffix | 12'],
                    value: cfg.bypassMicrosoft,
                    onChanged: (v) => controller.updateSettings(
                      cfg.copyWith(bypassMicrosoft: v),
                    ),
                  ),
                  _RuleToggleTile(
                    title: isFa ? 'تبلیغات و بدافزار' : 'Ads & Malware',
                    actionLabel: isFa ? 'مسدود' : 'Block',
                    actionColor: AppTheme.dangerRose,
                    badges: const ['URLset | 2', 'Ads + Malware'],
                    value: cfg.blockAds,
                    onChanged: (v) =>
                        controller.updateSettings(cfg.copyWith(blockAds: v)),
                  ),
                  _RuleToggleTile(
                    title: isFa
                        ? 'سایت‌ها و بانک‌های ایران (بدون فیلترشکن)'
                        : 'Iran Sites & Banking (Direct Bypass)',
                    actionLabel: isFa
                        ? 'مستقیم (بدون فیلترشکن)'
                        : 'Direct (No VPN)',
                    actionColor: AppTheme.connectedEmerald,
                    badges: const ['.ir', 'بانک‌ها', 'آفلاین و فوری'],
                    value: cfg.bypassLocalRegion,
                    onChanged: (v) => controller.updateSettings(
                      cfg.copyWith(bypassLocalRegion: v),
                    ),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.speed_rounded),
                    title: Text(s.blockQuic),
                    value: cfg.blockQuic,
                    onChanged: (v) =>
                        controller.updateSettings(cfg.copyWith(blockQuic: v)),
                  ),
                  ListTile(
                    leading: const Icon(Icons.language_rounded),
                    title: Text(s.ipv6Mode),
                    trailing: DropdownButton<Ipv6Mode>(
                      value: cfg.ipv6Mode,
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(
                          value: Ipv6Mode.disable,
                          child: Text('IPv4 Only'),
                        ),
                        DropdownMenuItem(
                          value: Ipv6Mode.enable,
                          child: Text('Prefer IPv4'),
                        ),
                        DropdownMenuItem(
                          value: Ipv6Mode.prefer,
                          child: Text('Prefer IPv6'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          controller.updateSettings(cfg.copyWith(ipv6Mode: v));
                        }
                      },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // 3. DNS OPTIONS (Matches DNS Screenshot)
              _SectionCard(
                icon: Icons.dns_rounded,
                title: s.settingsDns,
                children: [
                  ListTile(
                    leading: const Icon(Icons.cloud_outlined),
                    title: Text(
                      isFa ? 'DNS اصلی (ریموت)' : 'Remote DNS',
                    ),
                    subtitle: Text(cfg.remoteDns),
                    onTap: () => _editTextSetting(
                      context,
                      title: isFa ? 'DNS اصلی (ریموت)' : 'Remote DNS',
                      initialValue: cfg.remoteDns,
                      onSaved: (v) =>
                          controller.updateSettings(cfg.copyWith(remoteDns: v)),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.swap_horiz_rounded),
                    title: Text(
                      isFa ? 'استراتژی دامنه DNS' : 'Remote DNS Strategy',
                    ),
                    trailing: DropdownButton<DnsDomainStrategy>(
                      value: cfg.remoteDnsStrategy,
                      underline: const SizedBox.shrink(),
                      items: [
                        for (final st in DnsDomainStrategy.values)
                          DropdownMenuItem(
                            value: st,
                            child: Text(_strategyLabel(st, isFa)),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          controller.updateSettings(
                            cfg.copyWith(remoteDnsStrategy: v),
                          );
                        }
                      },
                    ),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.hub_outlined),
                    title: Text(
                      isFa ? 'فعال‌سازی DNS جعلی (FakeDNS)' : 'Enable FakeDNS',
                    ),
                    value: cfg.enableFakeDns,
                    onChanged: (v) => controller
                        .updateSettings(cfg.copyWith(enableFakeDns: v)),
                  ),
                  ListTile(
                    leading: const Icon(Icons.home_outlined),
                    title: Text(
                      isFa ? 'DNS پروکسی‌ها (مستقیم)' : 'Direct DNS',
                    ),
                    subtitle: Text(cfg.directDns),
                    onTap: () => _editTextSetting(
                      context,
                      title: isFa ? 'DNS پروکسی‌ها (مستقیم)' : 'Direct DNS',
                      initialValue: cfg.directDns,
                      onSaved: (v) =>
                          controller.updateSettings(cfg.copyWith(directDns: v)),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.swap_horiz_rounded),
                    title: Text(
                      isFa
                          ? 'استراتژی دامنه DNS مستقیم'
                          : 'Direct DNS Strategy',
                    ),
                    trailing: DropdownButton<DnsDomainStrategy>(
                      value: cfg.directDnsStrategy,
                      underline: const SizedBox.shrink(),
                      items: [
                        for (final st in DnsDomainStrategy.values)
                          DropdownMenuItem(
                            value: st,
                            child: Text(_strategyLabel(st, isFa)),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          controller.updateSettings(
                            cfg.copyWith(directDnsStrategy: v),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // 4. INBOUND, VPN MODE & SMART LAN SHARE (Matches Inbound Screenshot)
              _SectionCard(
                icon: Icons.router_rounded,
                title: isFa
                    ? 'ورودی، حالت VPN و اشتراک شبکه محلی'
                    : 'Inbound, VPN Mode & LAN Sharing',
                children: [
                  ListTile(
                    leading: const Icon(Icons.vpn_key_outlined),
                    title: Text(s.serviceMode),
                    trailing: DropdownButton<ServiceMode>(
                      value: cfg.serviceMode,
                      underline: const SizedBox.shrink(),
                      items: [
                        DropdownMenuItem(
                          value: ServiceMode.vpn,
                          child: Text(s.modeVpn),
                        ),
                        DropdownMenuItem(
                          value: ServiceMode.systemProxy,
                          child: Text(s.modeSystemProxy),
                        ),
                        DropdownMenuItem(
                          value: ServiceMode.proxyOnly,
                          child: Text(s.modeProxyOnly),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          controller
                              .updateSettings(cfg.copyWith(serviceMode: v));
                        }
                      },
                    ),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.security_rounded),
                    title: Text(s.strictRoute),
                    value: cfg.strictRoute,
                    onChanged: (v) =>
                        controller.updateSettings(cfg.copyWith(strictRoute: v)),
                  ),
                  ListTile(
                    leading: const Icon(Icons.layers_outlined),
                    title: Text(isFa ? 'پیاده‌سازی TUN' : 'TUN Stack'),
                    trailing: DropdownButton<TunStackMode>(
                      value: cfg.tunStack,
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(
                          value: TunStackMode.mixed,
                          child: Text('Mixed (Sing)'),
                        ),
                        DropdownMenuItem(
                          value: TunStackMode.system,
                          child: Text('System'),
                        ),
                        DropdownMenuItem(
                          value: TunStackMode.gvisor,
                          child: Text('gVisor'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          controller.updateSettings(cfg.copyWith(tunStack: v));
                        }
                      },
                    ),
                  ),

                  // Local Proxy Subheader
                  _SubHeader(title: isFa ? 'پروکسی محلی' : 'Local Proxy'),
                  ListTile(
                    leading: const Icon(Icons.settings_ethernet_rounded),
                    title: Text(
                      isFa
                          ? 'پورت پروکسی (HTTP, SOCKS4/5)'
                          : 'Mixed Proxy Port (HTTP, SOCKS4/5)',
                    ),
                    subtitle: Text('${cfg.mixedPort}'),
                    onTap: () => _editTextSetting(
                      context,
                      title: s.mixedPort,
                      initialValue: '${cfg.mixedPort}',
                      keyboardType: TextInputType.number,
                      onSaved: (v) {
                        final p = int.tryParse(v);
                        if (p != null && p > 1024 && p < 65535) {
                          controller.updateSettings(cfg.copyWith(mixedPort: p));
                        }
                      },
                    ),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.public_rounded),
                    title: Text(
                      isFa ? 'باز ماندن در حالت VPN' : 'Keep Open in VPN Mode',
                    ),
                    subtitle: Text(
                      isFa
                          ? 'برنامه‌ها از خود VPN استفاده می‌کنند؛ فقط برای برنامه‌هایی که روی پروکسی تنظیم شده‌اند'
                          : 'Keeps local proxy available alongside TUN VPN',
                    ),
                    value: cfg.keepLocalProxyInVpn,
                    onChanged: (v) => controller.updateSettings(
                      cfg.copyWith(keepLocalProxyInVpn: v),
                    ),
                  ),

                  // Smart LAN Share Subheader
                  _SubHeader(
                    title: isFa
                        ? 'اشتراک در شبکه محلی (هوشمند)'
                        : 'Share VPN on Local Network (Smart LAN)',
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.wifi_tethering_rounded),
                    title: Text(
                      isFa ? 'اشتراک در شبکه محلی' : 'Enable LAN VPN Sharing',
                    ),
                    subtitle: Text(
                      isFa
                          ? 'آدرس فعلی: ${controller.lanShareStats.endpoint}'
                          : 'Endpoint: ${controller.lanShareStats.endpoint}',
                    ),
                    value: cfg.enableLanShare,
                    onChanged: (v) => controller.toggleLanShare(v),
                  ),
                  ListTile(
                    leading: const Icon(Icons.hub_rounded),
                    title: Text(isFa ? 'پورت اشتراک' : 'Share Port'),
                    subtitle: Text('${cfg.lanSharePort}'),
                    onTap: () => _editTextSetting(
                      context,
                      title: isFa ? 'پورت اشتراک شبکه محلی' : 'LAN Share Port',
                      initialValue: '${cfg.lanSharePort}',
                      keyboardType: TextInputType.number,
                      onSaved: (v) {
                        final p = int.tryParse(v);
                        if (p != null && p > 1024 && p < 65535) {
                          controller
                              .updateSettings(cfg.copyWith(lanSharePort: p));
                        }
                      },
                    ),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.lock_outline_rounded),
                    title: Text(
                      isFa
                          ? 'درخواست رمز برای شبکه محلی'
                          : 'Require Proxy Password on LAN',
                    ),
                    value: cfg.lanShareAuthEnabled,
                    onChanged: (v) => controller.updateSettings(
                      cfg.copyWith(lanShareAuthEnabled: v),
                    ),
                  ),
                  if (cfg.lanShareAuthEnabled) ...[
                    ListTile(
                      leading: const Icon(Icons.person_outline_rounded),
                      title: Text(isFa ? 'نام کاربری پروکسی' : 'Proxy Username'),
                      subtitle: Text(cfg.lanShareUsername),
                      onTap: () => _editTextSetting(
                        context,
                        title: isFa ? 'نام کاربری' : 'Username',
                        initialValue: cfg.lanShareUsername,
                        onSaved: (v) => controller.updateSettings(
                          cfg.copyWith(lanShareUsername: v),
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.key_rounded),
                      title: Text(isFa ? 'رمز پروکسی' : 'Proxy Password'),
                      subtitle: Text(
                        cfg.lanSharePassword.isEmpty
                            ? (isFa ? 'تنظیم نشده' : 'Not set')
                            : (_showLanPassword
                                ? cfg.lanSharePassword
                                : '••••••••'),
                      ),
                      trailing: IconButton(
                        icon: Icon(
                          _showLanPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        onPressed: () => setState(
                          () => _showLanPassword = !_showLanPassword,
                        ),
                      ),
                      onTap: () => _editTextSetting(
                        context,
                        title: isFa ? 'رمز پروکسی' : 'Proxy Password',
                        initialValue: cfg.lanSharePassword,
                        allowEmpty: true,
                        onSaved: (v) => controller.updateSettings(
                          cfg.copyWith(lanSharePassword: v),
                        ),
                      ),
                    ),
                  ],

                  // Other Ports Subheader
                  _SubHeader(title: isFa ? 'پورت‌های دیگر' : 'Other Ports'),
                  SwitchListTile(
                    secondary: const Icon(Icons.alt_route_rounded),
                    title: Text(isFa ? 'پورت مستقیم' : 'Direct Port'),
                    subtitle: Text(
                      '${cfg.directPort} • ${isFa ? 'ترافیک مستقیم بدون فیلترشکن' : 'Direct bypass port'}',
                    ),
                    value: cfg.enableDirectPort,
                    onChanged: (v) => controller.updateSettings(
                      cfg.copyWith(enableDirectPort: v),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.api_rounded),
                    title: Text(s.clashApiPort),
                    subtitle: Text('${cfg.clashApiPort}'),
                    onTap: () => _editTextSetting(
                      context,
                      title: s.clashApiPort,
                      initialValue: '${cfg.clashApiPort}',
                      keyboardType: TextInputType.number,
                      onSaved: (v) {
                        final p = int.tryParse(v);
                        if (p != null && p > 1024 && p < 65535) {
                          controller
                              .updateSettings(cfg.copyWith(clashApiPort: p));
                        }
                      },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // 5. TLS TRICKS (ANTI-CENSORSHIP FOR IRAN)
              _SectionCard(
                icon: Icons.enhanced_encryption_rounded,
                title: s.settingsTlsTricks,
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.cut_rounded),
                    title: Text(s.enableTlsFragment),
                    subtitle: Text(s.tlsFragmentDesc),
                    value: cfg.enableTlsFragment,
                    onChanged: (v) => controller.updateSettings(
                      cfg.copyWith(enableTlsFragment: v),
                    ),
                  ),
                  if (cfg.enableTlsFragment) ...[
                    ListTile(
                      title: Text(s.tlsFragmentSize),
                      subtitle: Text(cfg.tlsFragmentSize),
                      onTap: () => _editTextSetting(
                        context,
                        title: s.tlsFragmentSize,
                        initialValue: cfg.tlsFragmentSize,
                        onSaved: (v) => controller
                            .updateSettings(cfg.copyWith(tlsFragmentSize: v)),
                      ),
                    ),
                    ListTile(
                      title: Text(s.tlsFragmentSleep),
                      subtitle: Text('${cfg.tlsFragmentSleep} ms'),
                      onTap: () => _editTextSetting(
                        context,
                        title: s.tlsFragmentSleep,
                        initialValue: cfg.tlsFragmentSleep,
                        onSaved: (v) => controller
                            .updateSettings(cfg.copyWith(tlsFragmentSleep: v)),
                      ),
                    ),
                  ],
                  SwitchListTile(
                    secondary: const Icon(Icons.text_fields_rounded),
                    title: Text(s.mixedSniCase),
                    value: cfg.enableMixedSniCase,
                    onChanged: (v) => controller.updateSettings(
                      cfg.copyWith(enableMixedSniCase: v),
                    ),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.shield_outlined),
                    title: Text(s.tlsPadding),
                    value: cfg.enableTlsPadding,
                    onChanged: (v) => controller.updateSettings(
                      cfg.copyWith(enableTlsPadding: v),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // 6. SUBSCRIPTIONS
              _SectionCard(
                icon: Icons.cloud_sync_rounded,
                title: s.settingsSubscriptions,
                children: [
                  ListTile(
                    leading: const Icon(Icons.format_list_numbered_rounded),
                    title: Text(s.maxConfigsPerSub),
                    subtitle: Text('${cfg.maxConfigsPerSub}'),
                    onTap: () => _editTextSetting(
                      context,
                      title: s.maxConfigsPerSub,
                      initialValue: '${cfg.maxConfigsPerSub}',
                      keyboardType: TextInputType.number,
                      onSaved: (v) {
                        final n = int.tryParse(v);
                        if (n != null && n >= 20 && n <= 3000) {
                          controller.updateSettings(
                            cfg.copyWith(maxConfigsPerSub: n),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // 7. ADVANCED, BACKUP & SELF-UPGRADE
              _SectionCard(
                icon: Icons.system_update_rounded,
                title: s.settingsAdvanced,
                children: [
                  ListTile(
                    leading: const Icon(Icons.new_releases_outlined),
                    title: Text(s.checkUpdates),
                    subtitle: Text(
                      controller.updateInfo != null
                          ? (controller.updateInfo!.hasUpdate
                              ? '${s.updateAvailable} v${controller.updateInfo!.latestVersion}'
                              : '${s.upToDate} (v${controller.installedVersion})')
                          : 'v${controller.installedVersion} • sing-box ${AppConstants.singBoxVersion}',
                    ),
                    trailing: controller.isCheckingUpdate
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : FilledButton.tonal(
                            onPressed: () async {
                              final info = await controller.checkForUpdates();
                              if (!context.mounted) return;
                              if (info == null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isFa
                                          ? 'خطا در بررسی نسخه جدید از گیت‌هاب'
                                          : 'Could not check GitHub for updates',
                                    ),
                                  ),
                                );
                                return;
                              }
                              if (info.hasUpdate) {
                                await UpdateDialog.show(
                                  context,
                                  controller,
                                  info,
                                );
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(s.upToDate)),
                                );
                              }
                            },
                            child: Text(isFa ? 'بررسی' : 'Check'),
                          ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.backup_outlined),
                    title: Text(s.exportBackup),
                    onTap: () async {
                      final json = await controller.exportBackupJson();
                      await Clipboard.setData(ClipboardData(text: json));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(s.backupCopied)),
                        );
                      }
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.open_in_new_rounded),
                    title: Text(s.openGithub),
                    subtitle: const Text(AppConstants.githubRepoUrl),
                    onTap: () => _openUrl(AppConstants.githubRepoUrl),
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.restart_alt_rounded,
                      color: AppTheme.dangerRose,
                    ),
                    title: Text(
                      s.resetSettings,
                      style: const TextStyle(color: AppTheme.dangerRose),
                    ),
                    onTap: controller.resetSettings,
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // Brand Banner + Freedom Mission Footer
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppTheme.persianGold.withValues(alpha: 0.28),
                  ),
                  gradient: LinearGradient(
                    colors: [
                      AppTheme.primaryIndigo.withValues(alpha: 0.14),
                      AppTheme.connectedEmerald.withValues(alpha: 0.14),
                    ],
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    Image.asset(
                      'assets/images/brand_banner.png',
                      height: 135,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          Text(
                            'ArsinFreeNet • v${controller.installedVersion}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            s.freeForIranBanner,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;

  const _SectionCard({
    required this.icon,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        initiallyExpanded: false,
        shape: const Border(),
        leading: Icon(icon, color: AppTheme.primaryIndigo),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        children: children,
      ),
    );
  }
}

class _SubHeader extends StatelessWidget {
  final String title;
  const _SubHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AppTheme.primaryIndigo,
          ),
        ),
      ),
    );
  }
}

class _RuleToggleTile extends StatelessWidget {
  final String title;
  final String actionLabel;
  final Color actionColor;
  final List<String> badges;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _RuleToggleTile({
    required this.title,
    required this.actionLabel,
    required this.actionColor,
    required this.badges,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                actionColor == AppTheme.dangerRose
                    ? Icons.block_rounded
                    : Icons.north_east_rounded,
                size: 14,
                color: actionColor,
              ),
              const SizedBox(width: 4),
              Text(
                actionLabel,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: actionColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
          ),
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final b in badges)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .surfaceContainerHighest
                      .withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(b, style: const TextStyle(fontSize: 11)),
              ),
          ],
        ),
      ),
    );
  }
}
