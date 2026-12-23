import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/vpn_config.dart';
import '../../providers/app_controller.dart';
import '../widgets/tv_focus_card.dart';

class SubscriptionConfigsPage extends StatefulWidget {
  final AppController controller;
  final String subscriptionId;

  const SubscriptionConfigsPage({
    super.key,
    required this.controller,
    required this.subscriptionId,
  });

  @override
  State<SubscriptionConfigsPage> createState() =>
      _SubscriptionConfigsPageState();
}

class _SubscriptionConfigsPageState extends State<SubscriptionConfigsPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  VpnProtocol? _selectedProtocol;
  bool _showSearch = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Color _pingColor(int? ms) {
    if (ms == null) return Colors.grey;
    if (ms < 0) return AppTheme.dangerRose;
    if (ms < 450) return AppTheme.connectedEmerald;
    if (ms < 1200) return AppTheme.warningAmber;
    return AppTheme.dangerRose;
  }

  Color _protocolColor(VpnProtocol protocol) {
    switch (protocol) {
      case VpnProtocol.vless:
        return AppTheme.primaryIndigo;
      case VpnProtocol.vmess:
        return const Color(0xFF8B5CF6);
      case VpnProtocol.trojan:
        return const Color(0xFFEC4899);
      case VpnProtocol.shadowsocks:
        return AppTheme.accentCyan;
      case VpnProtocol.hysteria2:
      case VpnProtocol.hysteria:
        return AppTheme.connectedEmerald;
      case VpnProtocol.tuic:
        return AppTheme.warningAmber;
      case VpnProtocol.wireguard:
        return const Color(0xFF14B8A6);
      default:
        return Colors.blueGrey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final s = ctrl.strings;
        final isFa = ctrl.settings.isPersian;
        final sub = ctrl.subscriptionById(widget.subscriptionId);
        final allConfigs = ctrl.configsForSubscription(widget.subscriptionId);

        final availableProtocols = <VpnProtocol>{};
        for (final c in allConfigs) {
          availableProtocols.add(c.protocol);
        }

        final query = _searchCtrl.text.trim().toLowerCase();
        final filtered = allConfigs.where((c) {
          if (_selectedProtocol != null && c.protocol != _selectedProtocol) {
            return false;
          }
          if (query.isEmpty) return true;
          return c.name.toLowerCase().contains(query) ||
              c.server.toLowerCase().contains(query) ||
              c.protocol.displayName.toLowerCase().contains(query) ||
              c.transport.toLowerCase().contains(query) ||
              c.security.toLowerCase().contains(query);
        }).toList();

        final isSyncing = ctrl.isSyncingSub(widget.subscriptionId);

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sub?.displayTitle(isPersian: isFa) ?? s.configsTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (sub != null &&
                    sub.remoteLastUpdated != null &&
                    sub.remoteLastUpdated!.isNotEmpty)
                  Text(
                    '${s.lastUpdated}: ${sub.remoteLastUpdated}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppTheme.accentCyan,
                          fontSize: 11.5,
                        ),
                  ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: isFa ? 'جستجو' : 'Search',
                onPressed: () => setState(() {
                  _showSearch = !_showSearch;
                  if (!_showSearch) _searchCtrl.clear();
                }),
                icon: Icon(
                  _showSearch ? Icons.search_off_rounded : Icons.search_rounded,
                ),
              ),
              IconButton(
                tooltip: s.updateSub,
                onPressed: isSyncing
                    ? null
                    : () => ctrl.refreshSubscription(widget.subscriptionId),
                icon: isSyncing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync_rounded),
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: FocusTraversalGroup(
            policy: OrderedTraversalPolicy(),
            child: Column(
              children: [
                // Dedicated D-Pad & Touch Friendly Action Row (Ping, Sort, Connect Fastest)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Column(
                    children: [
                      FocusTraversalGroup(
                        policy: OrderedTraversalPolicy(),
                        child: Row(
                          children: [
                            Expanded(
                              child: TvFocusCard(
                                autofocus: ctrl.isTvMode,
                                color: ctrl.isBatchPinging
                                    ? AppTheme.dangerRose.withValues(alpha: 0.22)
                                    : AppTheme.primaryIndigo
                                        .withValues(alpha: 0.22),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 11,
                                ),
                                borderRadius: BorderRadius.circular(14),
                                onTap: allConfigs.isEmpty
                                    ? null
                                    : (ctrl.isBatchPinging
                                        ? ctrl.cancelBatchPing
                                        : () => ctrl.pingSubscriptionConfigs(
                                              widget.subscriptionId,
                                            )),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      ctrl.isBatchPinging
                                          ? Icons.stop_rounded
                                          : Icons.speed_rounded,
                                      size: 18,
                                      color: ctrl.isBatchPinging
                                          ? AppTheme.dangerRose
                                          : AppTheme.accentCyan,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        ctrl.isBatchPinging
                                            ? '${ctrl.pingCompleted}/${ctrl.pingTotal}'
                                            : s.pingAll,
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
                            const SizedBox(width: 8),
                            Expanded(
                              child: TvFocusCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 11,
                                ),
                                borderRadius: BorderRadius.circular(14),
                                onTap: allConfigs.isEmpty
                                    ? null
                                    : () => ctrl.sortConfigsByPing(
                                          widget.subscriptionId,
                                        ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.sort_rounded,
                                      size: 18,
                                      color: AppTheme.persianGold,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        s.sortByPing,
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
                            const SizedBox(width: 8),
                            Expanded(
                              child: TvFocusCard(
                                color: AppTheme.connectedEmerald
                                    .withValues(alpha: 0.2),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 11,
                                ),
                                borderRadius: BorderRadius.circular(14),
                                onTap: allConfigs.isEmpty
                                    ? null
                                    : () async {
                                        await ctrl.connectFastestInSubscription(
                                          widget.subscriptionId,
                                        );
                                        if (context.mounted) {
                                          Navigator.of(context).pop();
                                        }
                                      },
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
                          ],
                        ),
                      ),
                      if (ctrl.isBatchPinging && ctrl.pingTotal > 0) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: ctrl.pingCompleted / ctrl.pingTotal,
                            minHeight: 5,
                          ),
                        ),
                      ],
                      if (_showSearch) ...[
                        const SizedBox(height: 10),
                        TextField(
                          controller: _searchCtrl,
                          autofocus: !ctrl.isTvMode,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            isDense: true,
                            prefixIcon:
                                const Icon(Icons.search_rounded, size: 20),
                            hintText: s.searchConfigs,
                            suffixText: isFa
                                ? '${Formatters.toPersianDigits('${filtered.length}')} ${s.configsCount}'
                                : '${filtered.length} ${s.configsCount}',
                          ),
                        ),
                      ],
                      if (availableProtocols.length > 1) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 36,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsetsDirectional.only(end: 6),
                                child: TvFocusCard(
                                  selected: _selectedProtocol == null,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () =>
                                      setState(() => _selectedProtocol = null),
                                  child: Text(
                                    '${s.allProtocols} (${isFa ? Formatters.toPersianDigits('${allConfigs.length}') : allConfigs.length})',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              for (final proto in availableProtocols)
                                Padding(
                                  padding:
                                      const EdgeInsetsDirectional.only(end: 6),
                                  child: TvFocusCard(
                                    selected: _selectedProtocol == proto,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () => setState(() {
                                      _selectedProtocol =
                                          _selectedProtocol == proto
                                              ? null
                                              : proto;
                                    }),
                                    child: Text(
                                      proto.displayName,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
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

                // Configs List
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.dns_outlined,
                                size: 48,
                                color: Theme.of(context)
                                    .iconTheme
                                    .color
                                    ?.withValues(alpha: 0.4),
                              ),
                              const SizedBox(height: 10),
                              Text(s.noConfigsFound),
                            ],
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final cfg = filtered[index];
                            final isSelected =
                                ctrl.selectedConfig?.id == cfg.id;
                            final isActiveConnected =
                                isSelected && ctrl.isConnected;
                            final pColor = _protocolColor(cfg.protocol);
                            final pingClr = _pingColor(cfg.pingMs);

                            return TvFocusCard(
                              selected: isSelected,
                              selectedBorderColor: isActiveConnected
                                  ? AppTheme.connectedEmerald
                                  : AppTheme.primaryIndigo,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              onTap: () async {
                                await ctrl.connect(cfg);
                                if (context.mounted) {
                                  Navigator.of(context).pop();
                                }
                              },
                              child: Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: pColor.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      cfg.countryFlag ??
                                          cfg.protocol.displayName
                                              .substring(0, 2)
                                              .toUpperCase(),
                                      style: TextStyle(
                                        fontSize:
                                            cfg.countryFlag != null ? 20 : 13,
                                        fontWeight: FontWeight.w800,
                                        color: pColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          cfg.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            _MiniTag(
                                              label: cfg.protocol.displayName,
                                              color: pColor,
                                            ),
                                            if (cfg.security != 'none')
                                              _MiniTag(
                                                label:
                                                    cfg.security.toUpperCase(),
                                                color:
                                                    AppTheme.connectedEmerald,
                                              ),
                                            if (cfg.transport != 'tcp')
                                              _MiniTag(
                                                label:
                                                    cfg.transport.toUpperCase(),
                                                color: AppTheme.accentCyan,
                                              ),
                                            Text(
                                              '${cfg.server}:${cfg.port}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(fontSize: 11),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () => ctrl.pingSingleConfig(cfg),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: pingClr.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: pingClr.withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Text(
                                        Formatters.formatPing(
                                          cfg.pingMs,
                                          persian: isFa,
                                        ),
                                        style: TextStyle(
                                          color: pingClr,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (!ctrl.isTvMode) ...[
                                    const SizedBox(width: 4),
                                    IconButton(
                                      tooltip: 'Copy URI',
                                      icon: const Icon(
                                        Icons.copy_rounded,
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        Clipboard.setData(
                                          ClipboardData(text: cfg.rawUri),
                                        );
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(s.copiedUri),
                                            duration:
                                                const Duration(seconds: 1),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MiniTag extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniTag({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
