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
  final Set<int> _selectedIndices = {};
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _manualUrlCtrl = TextEditingController();
  final TextEditingController _manualNameCtrl = TextEditingController();
  bool _isAdding = false;
  String? _manualError;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    // Always fetch fresh live list from GitHub when user clicks "Add Subscription"
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.controller.fetchLiveCatalog();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    _manualUrlCtrl.dispose();
    _manualNameCtrl.dispose();
    super.dispose();
  }

  void _selectRecommended(List<CatalogSubscriptionItem> items) {
    // Picks fast, high-value Iran-friendly & SNI bypass sources
    const recommendedIds = {1, 4, 5, 11, 15, 26};
    setState(() {
      for (final item in items) {
        if (recommendedIds.contains(item.index) &&
            !widget.controller.isCatalogItemAdded(item)) {
          _selectedIndices.add(item.index);
        }
      }
    });
  }

  Future<void> _confirmAddSelected() async {
    if (_selectedIndices.isEmpty || _isAdding) return;
    setState(() => _isAdding = true);
    final chosen = widget.controller.catalogItems
        .where((e) => _selectedIndices.contains(e.index))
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
      setState(() => _manualError = e.toString().replaceFirst('Exception: ', ''));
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
        final query = _searchCtrl.text.trim().toLowerCase();
        final filtered = ctrl.catalogItems.where((item) {
          if (query.isEmpty) return true;
          return item.sourceName.toLowerCase().contains(query) ||
              item.fileName.toLowerCase().contains(query) ||
              item.lastUpdatedDate.toLowerCase().contains(query);
        }).toList();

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
                      Icons.add_link_rounded,
                      color: AppTheme.primaryIndigo,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.addSub,
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        Text(
                          '${ctrl.settings.catalogOwner}/${ctrl.settings.catalogRepo}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: AppTheme.accentCyan,
                              ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            TabBar(
              controller: _tabController,
              tabs: [
                Tab(
                  icon: const Icon(Icons.cloud_download_outlined, size: 18),
                  text: s.addSubFromGithub,
                ),
                Tab(
                  icon: const Icon(Icons.edit_note_rounded, size: 18),
                  text: s.addCustomSub,
                ),
              ],
            ),

            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildGithubTab(context, ctrl, filtered),
                  _buildManualTab(context, ctrl),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildGithubTab(
    BuildContext context,
    AppController ctrl,
    List<CatalogSubscriptionItem> items,
  ) {
    final s = ctrl.strings;
    final isFa = ctrl.settings.isPersian;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        isDense: true,
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        hintText: isFa
                            ? 'جستجو بر اساس نام گیت‌هاب یا شماره...'
                            : 'Search GitHub source or file...',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: s.refreshCatalog,
                    onPressed: ctrl.isLoadingCatalog ? null : ctrl.fetchLiveCatalog,
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.auto_awesome, size: 16),
                    label: Text(s.selectRecommended),
                    onPressed: () => _selectRecommended(ctrl.catalogItems),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.select_all_rounded, size: 16),
                    label: Text(s.selectAll),
                    onPressed: () => setState(() {
                      for (final item in items) {
                        if (!ctrl.isCatalogItemAdded(item)) {
                          _selectedIndices.add(item.index);
                        }
                      }
                    }),
                  ),
                  if (_selectedIndices.isNotEmpty)
                    ActionChip(
                      avatar: const Icon(Icons.clear_rounded, size: 16),
                      label: Text(s.clearSelection),
                      onPressed: () => setState(_selectedIndices.clear),
                    ),
                  if (ctrl.catalogRepoPushedAt != null)
                    Text(
                      '${s.lastUpdated}: ${Formatters.formatRelativeTime(ctrl.catalogRepoPushedAt, persian: isFa)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppTheme.connectedEmerald,
                          ),
                    ),
                ],
              ),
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
                            ? 'در حال دریافت لیست زنده از گیت‌هاب...'
                            : 'Fetching live list from GitHub...',
                      ),
                    ],
                  ),
                )
              : ctrl.catalogError != null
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
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final alreadyAdded = ctrl.isCatalogItemAdded(item);
                        final selected = _selectedIndices.contains(item.index);

                        return TvFocusCard(
                          selected: selected,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          onTap: alreadyAdded
                              ? null
                              : () {
                                  setState(() {
                                    if (selected) {
                                      _selectedIndices.remove(item.index);
                                    } else {
                                      _selectedIndices.add(item.index);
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
                                            _selectedIndices.add(item.index);
                                          } else {
                                            _selectedIndices.remove(item.index);
                                          }
                                        });
                                      },
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: item.isSpecialWhitelistBypass
                                      ? AppTheme.connectedEmerald
                                          .withValues(alpha: 0.2)
                                      : AppTheme.primaryIndigo
                                          .withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  item.fileName,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    color: item.isSpecialWhitelistBypass
                                        ? AppTheme.connectedEmerald
                                        : AppTheme.primaryIndigo,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.code_rounded,
                                          size: 14,
                                          color: AppTheme.accentCyan,
                                        ),
                                        const SizedBox(width: 5),
                                        Expanded(
                                          child: Text(
                                            item.isSpecialWhitelistBypass
                                                ? s.specialSniBypass
                                                : item.sourceName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.update_rounded,
                                          size: 13,
                                          color: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.color
                                              ?.withValues(alpha: 0.7),
                                        ),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            '${s.lastUpdated}: ${item.lastUpdatedLabel}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(fontSize: 11.5),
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

        // Bottom Sticky Bar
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
                      ? '${Formatters.toPersianDigits('${_selectedIndices.length}')} مورد انتخاب شده'
                      : '${_selectedIndices.length} selected',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              TextButton(
                onPressed: _isAdding ? null : () => Navigator.of(context).pop(),
                child: Text(s.cancel),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed:
                    (_selectedIndices.isEmpty || _isAdding) ? null : _confirmAddSelected,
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
                label: Text(
                  '${s.addSelected} (${_selectedIndices.length})',
                ),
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
              hintText: 'https://...  or  vless://... / vmess://... / trojan://...',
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
