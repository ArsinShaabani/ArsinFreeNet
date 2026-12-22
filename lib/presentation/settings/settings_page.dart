import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../models/app_settings.dart';
import '../../providers/app_controller.dart';

class SettingsPage extends StatelessWidget {
  final AppController controller;

  const SettingsPage({super.key, required this.controller});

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
  }) async {
    final ctrl = TextEditingController(text: initialValue);
    final s = controller.strings;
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
    if (res != null && res.isNotEmpty) {
      onSaved(res);
    }
  }

  @override
  Widget build(BuildContext context) {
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
              // 1. GENERAL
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
                  SwitchListTile(
                    secondary: const Icon(Icons.bolt_rounded),
                    title: Text(s.autoConnect),
                    value: cfg.autoConnectOnStart,
                    onChanged: (v) => controller.updateSettings(
                      cfg.copyWith(autoConnectOnStart: v),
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

              // 2. SERVICE MODE & INBOUNDS
              _SectionCard(
                icon: Icons.router_rounded,
                title: s.settingsInbound,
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
                  ListTile(
                    leading: const Icon(Icons.settings_ethernet_rounded),
                    title: Text(s.mixedPort),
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
                  SwitchListTile(
                    secondary: const Icon(Icons.security_rounded),
                    title: Text(s.strictRoute),
                    value: cfg.strictRoute,
                    onChanged: (v) =>
                        controller.updateSettings(cfg.copyWith(strictRoute: v)),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // 3. ROUTING & BYPASS
              _SectionCard(
                icon: Icons.alt_route_rounded,
                title: s.settingsRouting,
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.lan_outlined),
                    title: Text(s.bypassLan),
                    value: cfg.bypassLan,
                    onChanged: (v) =>
                        controller.updateSettings(cfg.copyWith(bypassLan: v)),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.flag_outlined),
                    title: Text(s.bypassLocalRegion),
                    value: cfg.bypassLocalRegion,
                    onChanged: (v) => controller.updateSettings(
                      cfg.copyWith(bypassLocalRegion: v),
                    ),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.block_rounded),
                    title: Text(s.blockAds),
                    value: cfg.blockAds,
                    onChanged: (v) =>
                        controller.updateSettings(cfg.copyWith(blockAds: v)),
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

              // 4. DNS OPTIONS
              _SectionCard(
                icon: Icons.dns_rounded,
                title: s.settingsDns,
                children: [
                  ListTile(
                    leading: const Icon(Icons.cloud_outlined),
                    title: Text(s.remoteDns),
                    subtitle: Text(cfg.remoteDns),
                    onTap: () => _editTextSetting(
                      context,
                      title: s.remoteDns,
                      initialValue: cfg.remoteDns,
                      onSaved: (v) =>
                          controller.updateSettings(cfg.copyWith(remoteDns: v)),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.home_outlined),
                    title: Text(s.directDns),
                    subtitle: Text(cfg.directDns),
                    onTap: () => _editTextSetting(
                      context,
                      title: s.directDns,
                      initialValue: cfg.directDns,
                      onSaved: (v) =>
                          controller.updateSettings(cfg.copyWith(directDns: v)),
                    ),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.hub_outlined),
                    title: Text(s.fakeDns),
                    value: cfg.enableFakeDns,
                    onChanged: (v) => controller
                        .updateSettings(cfg.copyWith(enableFakeDns: v)),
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

              // 6. SUBSCRIPTIONS & CATALOG
              _SectionCard(
                icon: Icons.cloud_sync_rounded,
                title: s.settingsSubscriptions,
                children: [
                  ListTile(
                    leading: const Icon(Icons.code_rounded),
                    title: Text(s.catalogRepo),
                    subtitle: Text('${cfg.catalogOwner}/${cfg.catalogRepo}'),
                    onTap: () => _editTextSetting(
                      context,
                      title: s.catalogRepo,
                      initialValue: '${cfg.catalogOwner}/${cfg.catalogRepo}',
                      onSaved: (v) {
                        final parts = v.split('/');
                        if (parts.length == 2 &&
                            parts[0].isNotEmpty &&
                            parts[1].isNotEmpty) {
                          controller.updateSettings(
                            cfg.copyWith(
                              catalogOwner: parts[0].trim(),
                              catalogRepo: parts[1].trim(),
                            ),
                          );
                        }
                      },
                    ),
                  ),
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
                              : '${s.upToDate} (v${AppConstants.appVersion})')
                          : 'v${AppConstants.appVersion} • sing-box ${AppConstants.singBoxVersion}',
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
                              if (info == null) return;
                              if (info.hasUpdate) {
                                showDialog<void>(
                                  context: context,
                                  builder: (_) => AlertDialog(
                                    title: Text(
                                      '${s.updateAvailable} (v${info.latestVersion})',
                                    ),
                                    content: SingleChildScrollView(
                                      child: Text(
                                        info.releaseNotes.isEmpty
                                            ? AppConstants.githubRepoUrl
                                            : info.releaseNotes,
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(context).pop(),
                                        child: Text(s.close),
                                      ),
                                      FilledButton.icon(
                                        onPressed: () => _openUrl(
                                          info.directAssetUrl ??
                                              info.releasePageUrl,
                                        ),
                                        icon: const Icon(Icons.download_rounded),
                                        label: Text(s.downloadUpdate),
                                      ),
                                    ],
                                  ),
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

              // Freedom Mission Footer
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppTheme.primaryIndigo.withValues(alpha: 0.14),
                      AppTheme.connectedEmerald.withValues(alpha: 0.14),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    const Text(
                      'ArsinFreeNet • v${AppConstants.appVersion}',
                      style: TextStyle(fontWeight: FontWeight.w800),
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
        initiallyExpanded: true,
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
