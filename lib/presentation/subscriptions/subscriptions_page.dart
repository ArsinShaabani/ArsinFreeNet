import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/app_controller.dart';
import '../configs/subscription_configs_page.dart';
import '../widgets/tv_focus_card.dart';
import 'catalog_picker_dialog.dart';

class SubscriptionsPage extends StatelessWidget {
  final AppController controller;

  const SubscriptionsPage({super.key, required this.controller});

  void _openConfigs(BuildContext context, String subId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SubscriptionConfigsPage(
          controller: controller,
          subscriptionId: subId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final s = controller.strings;
        final isFa = controller.settings.isPersian;
        final subs = controller.subscriptions;

        return Scaffold(
          appBar: AppBar(
            title: Text(s.navSubscriptions),
            actions: [
              if (subs.isNotEmpty)
                TextButton.icon(
                  onPressed: controller.refreshAllSubscriptions,
                  icon: const Icon(Icons.sync_rounded, size: 18),
                  label: Text(s.updateAllSubs),
                ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: FilledButton.icon(
                  onPressed: () => CatalogPickerDialog.show(context, controller),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: Text(s.addSub),
                ),
              ),
            ],
          ),
          body: subs.isEmpty
              ? Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryIndigo.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.rss_feed_rounded,
                              size: 48,
                              color: AppTheme.primaryIndigo,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            s.noSubsTitle,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            s.noSubsDesc,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.color,
                                ),
                          ),
                          const SizedBox(height: 22),
                          FilledButton.icon(
                            onPressed: () =>
                                CatalogPickerDialog.show(context, controller),
                            icon: const Icon(Icons.cloud_download_rounded),
                            label: Text(s.addSub),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: subs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final sub = subs[index];
                    final isSelectedSub =
                        controller.selectedSubscription?.id == sub.id;
                    final isSyncing = controller.isSyncingSub(sub.id);

                    return TvFocusCard(
                      selected: isSelectedSub,
                      onTap: () => _openConfigs(context, sub.id),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: (sub.catalogIndex == 26
                                          ? AppTheme.connectedEmerald
                                          : AppTheme.primaryIndigo)
                                      .withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  sub.catalogIndex == 26
                                      ? Icons.verified_user_rounded
                                      : Icons.public_rounded,
                                  color: sub.catalogIndex == 26
                                      ? AppTheme.connectedEmerald
                                      : AppTheme.primaryIndigo,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        if (sub.fileName != null) ...[
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppTheme.accentCyan
                                                  .withValues(alpha: 0.16),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              sub.fileName!,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: AppTheme.accentCyan,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                        ],
                                        Expanded(
                                          child: Text(
                                            sub.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    // GitHub source & Last update shown right next to it
                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.code_rounded,
                                              size: 14,
                                              color: AppTheme.accentCyan,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              sub.githubSource,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppTheme.accentCyan,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (sub.remoteLastUpdated != null &&
                                            sub.remoteLastUpdated!.isNotEmpty)
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.update_rounded,
                                                size: 14,
                                                color: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall
                                                    ?.color,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                '${s.lastUpdated}: ${sub.remoteLastUpdated}',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall
                                                    ?.copyWith(fontSize: 12),
                                              ),
                                            ],
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: s.updateSub,
                                onPressed: isSyncing
                                    ? null
                                    : () => controller.refreshSubscription(sub.id),
                                icon: isSyncing
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.refresh_rounded),
                              ),
                              IconButton(
                                tooltip: s.deleteSub,
                                onPressed: () =>
                                    controller.deleteSubscription(sub.id),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: AppTheme.dangerRose,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.connectedEmerald
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  isFa
                                      ? '${Formatters.toPersianDigits('${sub.configCount}')} ${s.configsCount}'
                                      : '${sub.configCount} ${s.configsCount}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.connectedEmerald,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              if (sub.lastSyncedAt != null)
                                Text(
                                  '${s.syncedAt}: ${Formatters.formatRelativeTime(sub.lastSyncedAt, persian: isFa)}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(fontSize: 11.5),
                                ),
                              const Spacer(),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    s.tapSubToViewConfigs,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.primaryIndigo,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                    color: AppTheme.primaryIndigo,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}
