import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/subscription.dart';
import '../../providers/app_controller.dart';
import '../widgets/tv_focus_card.dart';

class CatalogPickerDialog extends StatefulWidget {
  final AppController controller;

  const CatalogPickerDialog({super.key, required this.controller});

  static Future<void> show(BuildContext context, AppController controller) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760, maxHeight: 680),
          child: CatalogPickerDialog(controller: controller),
        ),
      ),
    );
  }

  @override
  State<CatalogPickerDialog> createState() => _CatalogPickerDialogState();
}

class _CatalogPickerDialogState extends State<CatalogPickerDialog>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final Set<String> _selectedKeys = {};
  final TextEditingController _manualUrlCtrl = TextEditingController();
  final TextEditingController _manualNameCtrl = TextEditingController();
  bool _isAdding = false;
  String? _manualError;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.controller.fetchLiveCatalog();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _manualUrlCtrl.dispose();
    _manualNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmAddSelected() async {
    if (_selectedKeys.isEmpty || _isAdding) return;
    setState(() => _isAdding = true);
    final chosen = widget.controller.catalogItems
        .where((e) => _selectedKeys.contains(e.uniqueKey))
        .toList();
    try {
      await widget.controller.addCatalogSubscriptions(chosen);
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _isAdding = false);
    }
  }

  Future<void> _importManual() async {
    final text = _manualUrlCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _isAdding = true;
      _manualError = null;
    });
    try {
      await widget.controller.addManualSubscription(
        name: _manualNameCtrl.text.trim(),
        input: text,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      setState(
        () => _manualError = e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) setState(() => _isAdding = false);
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
        final mciItems = ctrl.catalogItems
            .where((e) => e.operatorCategory == OperatorCategory.mci)
            .toList();
        final mtnItems = ctrl.catalogItems
            .where((e) => e.operatorCategory == OperatorCategory.mtn)
            .toList();

        return Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 6),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryIndigo.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.cell_tower_rounded,
                      color: AppTheme.accentCyan,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.addSub,
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        Text(
                          s.githubCatalogTitle,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: AppTheme.accentCyan,
                                  ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: s.refreshCatalog,
                    onPressed:
                        ctrl.isLoadingCatalog ? null : ctrl.fetchLiveCatalog,
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // 3 Tabs: Hamrah-e Aval (MCI) | Irancell (MTN) | Custom URL
            TabBar(
              controller: _tabController,
              tabs: [
                Tab(
                  icon: const Icon(
                    Icons.sim_card_rounded,
                    size: 18,
                    color: AppTheme.accentCyan,
                  ),
                  text: isFa ? 'همراه اول (MCI)' : 'MCI',
                ),
                Tab(
                  icon: const Icon(
                    Icons.sim_card_rounded,
                    size: 18,
                    color: AppTheme.persianGold,
                  ),
                  text: isFa ? 'ایرانسل (MTN)' : 'Irancell',
                ),
                Tab(
                  icon: const Icon(Icons.edit_note_rounded, size: 18),
                  text: isFa ? 'لینک دلخواه' : 'Custom',
                ),
              ],
            ),

            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildOperatorTab(
                    context,
                    ctrl: ctrl,
                    category: OperatorCategory.mci,
                    items: mciItems,
                    accentColor: AppTheme.accentCyan,
                  ),
                  _buildOperatorTab(
                    context,
                    ctrl: ctrl,
                    category: OperatorCategory.mtn,
                    items: mtnItems,
                    accentColor: AppTheme.persianGold,
                  ),
                  _buildManualTab(context, ctrl),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildOperatorTab(
    BuildContext context, {
    required AppController ctrl,
    required OperatorCategory category,
    required List<CatalogSubscriptionItem> items,
    required Color accentColor,
  }) {
    final s = ctrl.strings;
    final isFa = ctrl.settings.isPersian;
    final opLabel = category.displayName(isPersian: isFa);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accentColor.withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.signal_cellular_alt_rounded,
                        size: 15, color: accentColor),
                    const SizedBox(width: 5),
                    Text(
                      opLabel,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                        color: accentColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (ctrl.catalogRepoPushedAt != null)
                Expanded(
                  child: Text(
                    '${s.lastUpdated}: ${Formatters.formatRelativeTime(ctrl.catalogRepoPushedAt, persian: isFa)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppTheme.connectedEmerald,
                          fontSize: 11.5,
                        ),
                  ),
                )
              else
                const Spacer(),
              ActionChip(
                avatar: const Icon(Icons.select_all_rounded, size: 15),
                label: Text(
                  isFa ? 'انتخاب همه' : 'Select All',
                  style: const TextStyle(fontSize: 12),
                ),
                onPressed: items.isEmpty
                    ? null
                    : () => setState(() {
                          for (final item in items) {
                            if (!ctrl.isCatalogItemAdded(item)) {
                              _selectedKeys.add(item.uniqueKey);
                            }
                          }
                        }),
              ),
              if (_selectedKeys.isNotEmpty) ...[
                const SizedBox(width: 6),
                ActionChip(
                  avatar: const Icon(Icons.clear_rounded, size: 15),
                  label: Text(
                    s.clearSelection,
                    style: const TextStyle(fontSize: 12),
                  ),
                  onPressed: () => setState(_selectedKeys.clear),
                ),
              ],
            ],
          ),
        ),

        Expanded(
          child: ctrl.isLoadingCatalog
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 12),
                      Text(
                        isFa
                            ? 'در حال دریافت لیست زنده $opLabel...'
                            : 'Fetching live $opLabel subscriptions...',
                      ),
                    ],
                  ),
                )
              : ctrl.catalogError != null && items.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.cloud_off_rounded,
                              size: 44,
                              color: AppTheme.dangerRose,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              ctrl.catalogError!,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: ctrl.fetchLiveCatalog,
                              icon: const Icon(Icons.refresh_rounded),
                              label: Text(s.retry),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final alreadyAdded = ctrl.isCatalogItemAdded(item);
                        final selected = _selectedKeys.contains(item.uniqueKey);

                        return TvFocusCard(
                          selected: selected,
                          selectedBorderColor: accentColor,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          onTap: alreadyAdded
                              ? null
                              : () {
                                  setState(() {
                                    if (selected) {
                                      _selectedKeys.remove(item.uniqueKey);
                                    } else {
                                      _selectedKeys.add(item.uniqueKey);
                                    }
                                  });
                                },
                          child: Row(
                            children: [
                              Checkbox(
                                value: alreadyAdded ? true : selected,
                                onChanged: alreadyAdded
                                    ? null
                                    : (v) {
                                        setState(() {
                                          if (v == true) {
                                            _selectedKeys.add(item.uniqueKey);
                                          } else {
                                            _selectedKeys
                                                .remove(item.uniqueKey);
                                          }
                                        });
                                      },
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: accentColor.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  item.fileName,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                    color: accentColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.displayConfigTitle(isPersian: isFa),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.update_rounded,
                                          size: 14,
                                          color: accentColor
                                              .withValues(alpha: 0.9),
                                        ),
                                        const SizedBox(width: 5),
                                        Expanded(
                                          child: Text(
                                            item.lastUpdatedLabel.isNotEmpty
                                                ? '${s.lastUpdated}: ${item.lastUpdatedLabel}'
                                                : (isFa
                                                    ? 'بروزرسانی خودکار زنده'
                                                    : 'Live Auto-Updated'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(fontSize: 12),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              if (alreadyAdded)
                                Chip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(
                                    s.alreadyAdded,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
        ),

        // Bottom Sticky Action Bar (shared count across MCI + MTN)
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: Theme.of(context).dividerColor.withValues(alpha: 0.2),
              ),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  isFa
                      ? '${Formatters.toPersianDigits('${_selectedKeys.length}')} اشتراک انتخاب شده'
                      : '${_selectedKeys.length} selected',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              TextButton(
                onPressed: _isAdding ? null : () => Navigator.of(context).pop(),
                child: Text(s.cancel),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: (_selectedKeys.isEmpty || _isAdding)
                    ? null
                    : _confirmAddSelected,
                icon: _isAdding
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.download_done_rounded),
                label: Text('${s.addSelected} (${_selectedKeys.length})'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildManualTab(BuildContext context, AppController ctrl) {
    final s = ctrl.strings;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _manualNameCtrl,
            decoration: InputDecoration(
              labelText: s.manualNameLabel,
              prefixIcon: const Icon(Icons.label_outline_rounded),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _manualUrlCtrl,
            maxLines: 5,
            decoration: InputDecoration(
              labelText: s.manualUrlLabel,
              hintText:
                  'https://...  or  vless://... / vmess://... / trojan://...',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 12),
          if (_manualError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                _manualError!,
                style: const TextStyle(color: AppTheme.dangerRose),
              ),
            ),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () async {
                  final clip = await Clipboard.getData(Clipboard.kTextPlain);
                  if (clip?.text != null) {
                    _manualUrlCtrl.text = clip!.text!;
                  }
                },
                icon: const Icon(Icons.content_paste_rounded),
                label: Text(s.pasteFromClipboard),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: _isAdding ? null : _importManual,
                icon: _isAdding
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text(s.importNow),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
