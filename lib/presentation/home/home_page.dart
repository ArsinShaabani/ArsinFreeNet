import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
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

  const HomePage({
    super.key,
    required this.controller,
    required this.onOpenSubscriptionsTab,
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
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppTheme.primaryIndigo, AppTheme.connectedEmerald],
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.shield_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Text('ArsinFreeNet'),
              ],
            ),
            actions: [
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
                                        color: AppTheme.primaryIndigo
                                            .withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        item.fileName ?? 'SUB',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 11,
                                          color: AppTheme.primaryIndigo,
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 18),
        child: Column(
          children: [
            ConnectButton(
              state: controller.connectionState,
              size: controller.isTvMode ? 182 : 162,
              onPressed: controller.toggleConnection,
            ),
            const SizedBox(height: 12),
            Text(
              _statusLabel(controller),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: isConnected ? AppTheme.connectedEmerald : null,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              isConnected
                  ? '${s.sessionDuration}: ${Formatters.formatDuration(controller.sessionDuration, persian: isFa)}'
                  : s.tapToConnect,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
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
            const SizedBox(height: 12),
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
                const SizedBox(width: 10),
                Expanded(
                  child: _StatTile(
                    icon: Icons.upload_rounded,
                    color: AppTheme.warningAmber,
                    label: s.totalUpload,
                    value: Formatters.formatBytes(
                      traffic.totalUpload,
                      persian: isFa,
                    ),
                    compact: true,
                  ),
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
