import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/app_settings.dart';
import '../../models/subscription.dart';
import '../../models/traffic_stats.dart';
import '../../providers/app_controller.dart';
import '../configs/subscription_configs_page.dart';
import '../subscriptions/catalog_picker_dialog.dart';
import '../widgets/connect_button.dart';
import '../widgets/traffic_sparkline.dart';
import '../widgets/tv_focus_card.dart';

class HomePage extends StatelessWidget {
  final AppController controller;
  final VoidCallback onOpenSubscriptionsTab;
  final VoidCallback? onOpenSettingsTab;

  const HomePage({
    super.key,
    required this.controller,
    required this.onOpenSubscriptionsTab,
    this.onOpenSettingsTab,
  });

  String _statusLabel(AppController ctrl) {
    final s = ctrl.strings;
    switch (ctrl.connectionState) {
      case VpnConnectionState.disconnected:
        return s.statusDisconnected;
      case VpnConnectionState.connecting:
        return s.statusConnecting;
      case VpnConnectionState.connected:
        return s.statusConnected;
      case VpnConnectionState.disconnecting:
        return s.statusDisconnecting;
      case VpnConnectionState.error:
        return s.statusError;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final s = controller.strings;
        final isFa = controller.settings.isPersian;
        final cfg = controller.selectedConfig;
        final sub = controller.selectedSubscription;
        final traffic = controller.traffic;
        final isWide = MediaQuery.of(context).size.width >= 840;

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                SizedBox(
                  width: 38,
                  height: 34,
                  child: Image.asset(
                    'assets/images/app_icon.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.shield_rounded,
                      color: AppTheme.connectedEmerald,
                      size: 24,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Flexible(
                  child: Text(
                    'ArsinFreeNet',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            actions: [
              // Quick switch back to Simple Mode
              IconButton(
                tooltip: isFa ? 'تغییر به حالت ساده' : 'Switch to Simple Mode',
                onPressed: () => controller.chooseUiMode(AppUiMode.simple),
                icon: const Icon(
                  Icons.auto_awesome_rounded,
                  size: 20,
                  color: AppTheme.connectedEmerald,
                ),
              ),
              // Quick FA/EN language switch
              TextButton.icon(
                onPressed: controller.toggleLanguage,
                icon: const Icon(Icons.translate_rounded, size: 18),
                label: Text(isFa ? 'EN' : 'فارسی'),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: FilledButton.tonalIcon(
                  onPressed: () => CatalogPickerDialog.show(context, controller),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(s.addSub),
                ),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Hero Connection Card + Telemetry Split on Wide/TV Screens
                    if (isWide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 5,
                            child: _buildConnectionHero(context, s, isFa),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 6,
                            child: Column(
                              children: [
                                _buildActiveServerCard(context, s, isFa, cfg, sub),
                                const SizedBox(height: 14),
                                _buildTrafficStatsCard(context, s, isFa, traffic),
                                const SizedBox(height: 14),
                                _buildLanShareCard(context, isFa),
                              ],
                            ),
                          ),
                        ],
                      )
                    else ...[
                      _buildConnectionHero(context, s, isFa),
                      const SizedBox(height: 14),
                      _buildActiveServerCard(context, s, isFa, cfg, sub),
                      const SizedBox(height: 14),
                      _buildLanShareCard(context, isFa),
                      const SizedBox(height: 14),
                      _buildTrafficStatsCard(context, s, isFa, traffic),
                    ],

                    const SizedBox(height: 18),

                    // Quick Subscriptions Section (clicking any sub jumps directly to its Configs page)
                    Row(
                      children: [
                        Text(
                          s.navSubscriptions,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: onOpenSubscriptionsTab,
                          child: Text(isFa ? 'مشاهده همه' : 'View All'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    if (controller.subscriptions.isEmpty)
                      TvFocusCard(
                        onTap: () => CatalogPickerDialog.show(context, controller),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.cloud_download_rounded,
                              color: AppTheme.primaryIndigo,
                              size: 28,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.addSubFromGithub,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    s.noSubsDesc,
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                      )
                    else
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final item in controller.subscriptions.take(6))
                            SizedBox(
                              width: isWide ? 305 : double.infinity,
                              child: TvFocusCard(
                                selected: sub?.id == item.id,
                                padding: const EdgeInsets.all(12),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => SubscriptionConfigsPage(
                                        controller: controller,
                                        subscriptionId: item.id,
                                      ),
                                    ),
                                  );
                                },
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: (item.operatorCategory ==
                                                    OperatorCategory.mci
                                                ? AppTheme.accentCyan
                                                : (item.operatorCategory ==
                                                        OperatorCategory.mtn
                                                    ? AppTheme.persianGold
                                                    : AppTheme.primaryIndigo))
                                            .withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        item.operatorCategory
                                            .shortBadge(isPersian: isFa),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 11,
                                          color: item.operatorCategory ==
                                                  OperatorCategory.mci
                                              ? AppTheme.accentCyan
                                              : (item.operatorCategory ==
                                                      OperatorCategory.mtn
                                                  ? AppTheme.persianGold
                                                  : AppTheme.primaryIndigo),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.displayTitle(isPersian: isFa),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${item.remoteLastUpdated ?? ''}${item.remoteLastUpdated != null && item.remoteLastUpdated!.isNotEmpty ? ' • ' : ''}${isFa ? Formatters.toPersianDigits('${item.configCount}') : item.configCount} ${s.configsCount}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(fontSize: 11.5),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildConnectionHero(BuildContext context, dynamic s, bool isFa) {
    final isConnected = controller.isConnected;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent =
        isConnected ? AppTheme.connectedEmerald : AppTheme.primaryIndigo;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  accent.withValues(alpha: isConnected ? 0.22 : 0.14),
                  AppTheme.darkCard,
                  const Color(0xFF0A1020),
                ]
              : [
                  accent.withValues(alpha: 0.12),
                  Colors.white,
                  Colors.white,
                ],
        ),
        border: Border.all(
          color: accent.withValues(alpha: isConnected ? 0.45 : 0.18),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: isConnected ? 0.18 : 0.08),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 18),
        child: Column(
          children: [
            // Status Pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: accent.withValues(alpha: 0.35)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isConnected
                          ? AppTheme.connectedEmerald
                          : (controller.isConnecting
                              ? AppTheme.warningAmber
                              : Colors.grey),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    _statusLabel(controller),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isConnected ? AppTheme.connectedEmerald : null,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            ConnectButton(
              state: controller.connectionState,
              size: controller.isTvMode ? 182 : 162,
              reduceAnimations: controller.settings.reduceAnimations,
              onPressed: controller.toggleConnection,
            ),
            const SizedBox(height: 14),
            Text(
              isConnected
                  ? Formatters.formatDuration(
                      controller.sessionDuration,
                      persian: isFa,
                    )
                  : s.tapToConnect,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: isConnected ? 1.5 : 0.2,
                    color: isConnected
                        ? AppTheme.connectedEmerald
                        : Theme.of(context).textTheme.bodySmall?.color,
                  ),
            ),
            if (isConnected && controller.externalIp != null) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.connectedEmerald.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.connectedEmerald.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.public_rounded,
                      size: 14,
                      color: AppTheme.connectedEmerald,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${controller.externalIp}${controller.externalCountry != null && controller.externalCountry!.isNotEmpty ? ' • ${controller.externalCountry}' : ''}',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.connectedEmerald,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (controller.isAnyScanRunning) ...[
              const SizedBox(height: 14),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppTheme.primaryIndigo.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppTheme.primaryIndigo.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            controller.speedTestStatus ??
                                (controller.isBatchPinging
                                    ? '${s.testingPing} (${controller.pingCompleted}/${controller.pingTotal})'
                                    : s.findingBest),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            foregroundColor: AppTheme.dangerRose,
                          ),
                          onPressed: controller.cancelSpeedTest,
                          child: Text(isFa ? 'توقف' : 'Stop'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: controller.isBatchPinging
                            ? (controller.pingTotal > 0
                                ? controller.pingCompleted / controller.pingTotal
                                : null)
                            : (controller.speedTotal > 0
                                ? controller.speedCompleted /
                                    controller.speedTotal
                                : null),
                        minHeight: 4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            // Quick Smart Actions directly on Home: Connect Fastest + Find Best Working
            Row(
              children: [
                Expanded(
                  child: TvFocusCard(
                    color: AppTheme.connectedEmerald.withValues(alpha: 0.16),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    onTap: controller.isAnyScanRunning
                        ? null
                        : () => controller.connectFastestGlobal(),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.bolt_rounded,
                          size: 18,
                          color: AppTheme.connectedEmerald,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            s.connectFastest,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TvFocusCard(
                    color: AppTheme.persianGold.withValues(alpha: 0.16),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    onTap: controller.isAnyScanRunning
                        ? null
                        : () => controller.findBestWorkingConfigs(
                              autoConnect: true,
                            ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          size: 17,
                          color: AppTheme.persianGold,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            s.findBestWorking,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (controller.lastError != null) ...[
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppTheme.dangerRose.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.dangerRose.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: AppTheme.dangerRose,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        controller.lastError!,
                        style: const TextStyle(
                          color: AppTheme.dangerRose,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildActiveServerCard(
    BuildContext context,
    dynamic s,
    bool isFa,
    dynamic cfg,
    dynamic sub,
  ) {
    final pingMs = controller.activeServerPing ?? cfg?.pingMs;
    final pingColor = pingMs == null
        ? Colors.grey
        : (pingMs < 0
            ? AppTheme.dangerRose
            : (pingMs < 220
                ? AppTheme.connectedEmerald
                : AppTheme.warningAmber));

    return TvFocusCard(
      onTap: () {
        if (sub != null) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => SubscriptionConfigsPage(
                controller: controller,
                subscriptionId: sub.id,
              ),
            ),
          );
        } else {
          CatalogPickerDialog.show(context, controller);
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                s.activeServer,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: AppTheme.accentCyan,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const Spacer(),
              // Instant Download & Upload Speed Test button on Home
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: (cfg == null || controller.isAnyScanRunning)
                    ? null
                    : controller.speedTestActiveServer,
                icon: controller.isSpeedTesting &&
                        controller.speedTestingConfigId == cfg?.id
                    ? const SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(
                        Icons.speed_rounded,
                        size: 16,
                        color: AppTheme.persianGold,
                      ),
                label: Text(
                  s.speedTest,
                  style: const TextStyle(
                    color: AppTheme.persianGold,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              // Instant Ping Check button on Home
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: (cfg == null || controller.isTestingActivePing)
                    ? null
                    : controller.pingActiveServer,
                icon: controller.isTestingActivePing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(Icons.network_ping_rounded, size: 16, color: pingColor),
                label: Text(
                  pingMs != null
                      ? Formatters.formatPing(pingMs, persian: isFa)
                      : s.checkPing,
                  style: TextStyle(
                    color: pingColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (cfg == null)
            Text(
              s.noServerSelected,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
            )
          else
            Row(
              children: [
                if (cfg.countryFlag != null) ...[
                  Text(cfg.countryFlag!, style: const TextStyle(fontSize: 22)),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cfg.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${cfg.protocol.displayName} • ${cfg.security.toUpperCase()} • ${cfg.server}:${cfg.port}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(fontSize: 12),
                      ),
                      if (cfg.hasSpeedResult) ...[
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            if (cfg.isVerifiedWorking == true)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.connectedEmerald
                                      .withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '✓ ${s.verifiedWorking}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.connectedEmerald,
                                  ),
                                ),
                              ),
                            Text(
                              '↓ ${Formatters.formatMbps(cfg.downloadMbps, persian: isFa)}',
                              textDirection: TextDirection.ltr,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.connectedEmerald,
                              ),
                            ),
                            Text(
                              '↑ ${Formatters.formatMbps(cfg.uploadMbps, persian: isFa)}',
                              textDirection: TextDirection.ltr,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.warningAmber,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildLanShareCard(BuildContext context, bool isFa) {
    final enabled = controller.settings.enableLanShare;
    final lanStats = controller.lanShareStats;
    final hasPassword = controller.settings.lanShareAuthEnabled &&
        controller.settings.lanSharePassword.isNotEmpty;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: (enabled
                            ? AppTheme.connectedEmerald
                            : AppTheme.primaryIndigo)
                        .withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.wifi_tethering_rounded,
                    size: 20,
                    color: enabled
                        ? AppTheme.connectedEmerald
                        : AppTheme.primaryIndigo,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isFa
                            ? 'اشتراک‌گذاری VPN روی شبکه داخلی'
                            : 'Share VPN on Local Network (LAN)',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      Text(
                        enabled
                            ? (controller.isConnected
                                ? (isFa
                                    ? 'فعال • آماده اتصال دستگاه‌های شبکه'
                                    : 'Active • Ready for LAN devices')
                                : (isFa
                                    ? 'آماده • پس از اتصال VPN فعال می‌شود'
                                    : 'Armed • Activates when VPN connects'))
                            : (isFa
                                ? 'دستگاه‌های وای‌فای می‌توانند از VPN شما استفاده کنند'
                                : 'Share tunnel via HTTP/SOCKS5 on your Wi-Fi'),
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                if (onOpenSettingsTab != null)
                  IconButton(
                    tooltip: isFa ? 'تنظیمات اشتراک‌گذاری' : 'LAN Settings',
                    icon: const Icon(Icons.tune_rounded, size: 18),
                    onPressed: onOpenSettingsTab,
                  ),
                Switch(
                  value: enabled,
                  onChanged: (v) => controller.toggleLanShare(v),
                ),
              ],
            ),
            if (enabled) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.lan_rounded,
                          size: 16,
                          color: AppTheme.accentCyan,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            lanStats.endpoint,
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: AppTheme.accentCyan,
                            ),
                          ),
                        ),
                        if (hasPassword)
                          const Padding(
                            padding: EdgeInsetsDirectional.only(end: 6),
                            child: Icon(
                              Icons.lock_rounded,
                              size: 15,
                              color: AppTheme.warningAmber,
                            ),
                          ),
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () {
                            Clipboard.setData(
                              ClipboardData(text: lanStats.endpoint),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  isFa
                                      ? 'آدرس اشتراک‌گذاری کپی شد: ${lanStats.endpoint}'
                                      : 'LAN proxy copied: ${lanStats.endpoint}',
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.copy_rounded, size: 14),
                                const SizedBox(width: 4),
                                Text(
                                  isFa ? 'کپی' : 'Copy',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Compact live LAN usage stats bar
                    Row(
                      children: [
                        _LanMiniStat(
                          icon: Icons.devices_rounded,
                          color: AppTheme.primaryIndigo,
                          text: isFa
                              ? 'دستگاه‌ها: ${Formatters.toPersianDigits('${lanStats.connectedClients}')}'
                              : 'Clients: ${lanStats.connectedClients}',
                        ),
                        const SizedBox(width: 10),
                        _LanMiniStat(
                          icon: Icons.arrow_downward_rounded,
                          color: AppTheme.connectedEmerald,
                          text: Formatters.formatBytes(
                            lanStats.downloadBytes,
                            persian: isFa,
                          ),
                        ),
                        const SizedBox(width: 10),
                        _LanMiniStat(
                          icon: Icons.arrow_upward_rounded,
                          color: AppTheme.warningAmber,
                          text: Formatters.formatBytes(
                            lanStats.uploadBytes,
                            persian: isFa,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTrafficStatsCard(
    BuildContext context,
    dynamic s,
    bool isFa,
    TrafficStats traffic,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _StatTile(
                    icon: Icons.arrow_downward_rounded,
                    color: AppTheme.connectedEmerald,
                    label: s.downloadSpeed,
                    value: Formatters.formatSpeed(
                      traffic.downloadSpeed,
                      persian: isFa,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatTile(
                    icon: Icons.arrow_upward_rounded,
                    color: AppTheme.primaryIndigo,
                    label: s.uploadSpeed,
                    value: Formatters.formatSpeed(
                      traffic.uploadSpeed,
                      persian: isFa,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TrafficSparkline(
              downloadSamples: traffic.downloadHistory,
              uploadSamples: traffic.uploadHistory,
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _StatTile(
                    icon: Icons.download_done_rounded,
                    color: AppTheme.accentCyan,
                    label: s.totalDownload,
                    value: Formatters.formatBytes(
                      traffic.totalDownload,
                      persian: isFa,
                    ),
                    compact: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatTile(
                    icon: Icons.upload_rounded,
                    color: AppTheme.persianGold,
                    label: s.totalUpload,
                    value: Formatters.formatBytes(
                      traffic.totalUpload,
                      persian: isFa,
                    ),
                    compact: true,
                  ),
                ),
                IconButton(
                  tooltip: isFa ? 'ریست آمار مصرف' : 'Reset Traffic Stats',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  onPressed: controller.resetTrafficStats,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final bool compact;

  const _StatTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(compact ? 7 : 9),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: compact ? 16 : 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontSize: 11.5),
              ),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: compact ? 13.5 : 15,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LanMiniStat extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _LanMiniStat({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}
