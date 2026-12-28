import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/app_settings.dart';
import '../../models/subscription.dart';
import '../../providers/app_controller.dart';
import '../widgets/connect_button.dart';
import '../widgets/tv_focus_card.dart';

class SimpleModePage extends StatefulWidget {
  final AppController controller;

  const SimpleModePage({super.key, required this.controller});

  @override
  State<SimpleModePage> createState() => _SimpleModePageState();
}

class _SimpleModePageState extends State<SimpleModePage> {
  final TextEditingController _personalUrlCtrl = TextEditingController();
  bool _isAddingPersonal = false;
  String? _personalError;

  @override
  void dispose() {
    _personalUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _addPersonalSub() async {
    final text = _personalUrlCtrl.text.trim();
    if (text.isEmpty || _isAddingPersonal) return;
    setState(() {
      _isAddingPersonal = true;
      _personalError = null;
    });
    try {
      final sub = await widget.controller.addManualSubscription(
        name: widget.controller.settings.isPersian ? 'ساب شخصی' : 'Personal Sub',
        input: text,
      );
      _personalUrlCtrl.clear();
      if (sub != null) {
        await widget.controller.connectFastestInSubscription(sub.id);
      }
    } catch (e) {
      setState(
        () => _personalError = e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) setState(() => _isAddingPersonal = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final isFa = ctrl.settings.isPersian;
        final selectedOp = ctrl.simpleOperator;

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                SizedBox(
                  width: 36,
                  height: 32,
                  child: Image.asset(
                    'assets/images/app_icon.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.shield_rounded,
                      color: AppTheme.connectedEmerald,
                      size: 22,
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
              TextButton.icon(
                onPressed: ctrl.toggleLanguage,
                icon: const Icon(Icons.translate_rounded, size: 17),
                label: Text(isFa ? 'EN' : 'فارسی'),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 10),
                child: FilledButton.tonalIcon(
                  onPressed: () => ctrl.chooseUiMode(AppUiMode.advanced),
                  icon: const Icon(Icons.tune_rounded, size: 17),
                  label: Text(isFa ? 'حالت پیشرفته' : 'Advanced'),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Three Simple Mode Source Choices: Free MCI | Free Irancell | Personal Sub
                      Text(
                        isFa
                            ? 'سرویس مورد نظر خود را انتخاب کنید'
                            : 'Choose Your Connection Source',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _SimpleSourceTile(
                              selected: selectedOp == OperatorCategory.mci,
                              accent: const Color(0xFF4AC3D3),
                              logoAsset: 'assets/images/logo_mci_badge.png',
                              title: isFa ? 'رایگان همراه اول' : 'Free MCI',
                              onTap: ctrl.isSimpleSearching
                                  ? null
                                  : () => ctrl.startSimpleOperatorFlow(
                                        OperatorCategory.mci,
                                      ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _SimpleSourceTile(
                              selected: selectedOp == OperatorCategory.mtn,
                              accent: const Color(0xFFFFCC00),
                              logoAsset: 'assets/images/logo_mtn_badge.png',
                              title: isFa ? 'رایگان ایرانسل' : 'Free Irancell',
                              onTap: ctrl.isSimpleSearching
                                  ? null
                                  : () => ctrl.startSimpleOperatorFlow(
                                        OperatorCategory.mtn,
                                      ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _SimpleSourceTile(
                              selected: selectedOp == OperatorCategory.custom,
                              accent: AppTheme.primaryIndigo,
                              icon: Icons.vpn_key_rounded,
                              title: isFa ? 'ساب شخصی' : 'Personal Sub',
                              onTap: ctrl.isSimpleSearching
                                  ? null
                                  : () => ctrl.selectSimpleOperator(
                                        OperatorCategory.custom,
                                      ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),

                      // 2. Animated Branded Search Card when scanning MCI or MTN
                      if (ctrl.isSimpleSearching &&
                          (selectedOp == OperatorCategory.mci ||
                              selectedOp == OperatorCategory.mtn))
                        _OperatorSearchAnimationCard(
                          operatorCategory: selectedOp!,
                          progress: ctrl.simpleSearchProgress,
                          stageText: ctrl.simpleSearchStage,
                          isPersian: isFa,
                          onCancel: ctrl.cancelSimpleSearch,
                        )

                      // 3. Refresh Subs Prompt if all Top-10 servers failed
                      else if (ctrl.simpleNeedsSubRefresh &&
                          (selectedOp == OperatorCategory.mci ||
                              selectedOp == OperatorCategory.mtn))
                        _NeedsRefreshCard(
                          operatorCategory: selectedOp!,
                          message: ctrl.simpleStatusNote ??
                              (isFa
                                  ? 'کانفیگ سالمی پیدا نشد. لطفاً ساب‌ها را بروزرسانی کنید.'
                                  : 'No working server found. Please refresh subscriptions.'),
                          isPersian: isFa,
                          onRefresh: () => ctrl.startSimpleOperatorFlow(
                            selectedOp,
                            forceRefresh: true,
                          ),
                        )

                      // 4. Personal Subscription Simple Area
                      else if (selectedOp == OperatorCategory.custom)
                        _buildPersonalSubCard(context, ctrl, isFa)

                      // 5. Simple Connected / Ready Dashboard (MCI / MTN / Default)
                      else
                        _buildSimpleConnectDashboard(
                          context,
                          ctrl,
                          isFa,
                          selectedOp,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSimpleConnectDashboard(
    BuildContext context,
    AppController ctrl,
    bool isFa,
    OperatorCategory? op,
  ) {
    final isConnected = ctrl.isConnected;
    final traffic = ctrl.traffic;
    final cfg = ctrl.selectedConfig;
    final opColor = op == OperatorCategory.mci
        ? const Color(0xFF4AC3D3)
        : (op == OperatorCategory.mtn
            ? const Color(0xFFFFCC00)
            : AppTheme.connectedEmerald);
    final pool = (op == OperatorCategory.mci || op == OperatorCategory.mtn)
        ? ctrl.simplePoolFor(op!)
        : const [];
    final currIdx = (op == OperatorCategory.mci || op == OperatorCategory.mtn)
        ? ctrl.simpleCurrentIndexFor(op!)
        : 0;
    final opName = op == OperatorCategory.mtn
        ? (isFa ? 'ایرانسل' : 'Irancell')
        : (isFa ? 'همراه اول' : 'Hamrah-e Aval');

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: (isConnected ? AppTheme.connectedEmerald : opColor)
              .withValues(alpha: 0.35),
          width: 1.2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          children: [
            // Operator Brand Header if MCI or MTN selected
            if (op == OperatorCategory.mci || op == OperatorCategory.mtn) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 34,
                    height: 34,
                    child: Image.asset(
                      op == OperatorCategory.mci
                          ? 'assets/images/logo_mci_badge.png'
                          : 'assets/images/logo_mtn_badge.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isFa ? 'سرویس رایگان $opName' : 'Free $opName Service',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: opColor,
                    ),
                  ),
                  if (pool.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: opColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        isFa
                            ? 'سرور ${Formatters.toPersianDigits('${currIdx + 1}')} از ${Formatters.toPersianDigits('${pool.length}')}'
                            : '#${currIdx + 1}/${pool.length}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: opColor,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
            ],

            ConnectButton(
              state: ctrl.connectionState,
              size: ctrl.isTvMode ? 176 : 158,
              reduceAnimations: ctrl.settings.reduceAnimations,
              onPressed: () {
                if (ctrl.isConnected || ctrl.isConnecting) {
                  ctrl.disconnect();
                } else if (cfg != null) {
                  ctrl.connect(cfg);
                } else if (op == OperatorCategory.mci ||
                    op == OperatorCategory.mtn) {
                  ctrl.startSimpleOperatorFlow(op!);
                } else {
                  ctrl.startSimpleOperatorFlow(OperatorCategory.mci);
                }
              },
            ),

            const SizedBox(height: 14),

            Text(
              isConnected
                  ? Formatters.formatDuration(
                      ctrl.sessionDuration,
                      persian: isFa,
                    )
                  : (op == null
                      ? (isFa
                          ? 'بالا همراه اول، ایرانسل یا ساب شخصی را انتخاب کنید'
                          : 'Select Free MCI, Free Irancell, or Personal Sub above')
                      : ctrl.strings.tapToConnect),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: isConnected ? AppTheme.connectedEmerald : null,
                  ),
            ),

            if (cfg != null) ...[
              const SizedBox(height: 8),
              Text(
                '${cfg.countryFlag ?? ''} ${cfg.name}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  if (ctrl.activeServerPing != null && ctrl.activeServerPing! > 0)
                    _SimpleStatChip(
                      icon: Icons.network_ping_rounded,
                      color: AppTheme.accentCyan,
                      text: Formatters.formatPing(
                        ctrl.activeServerPing,
                        persian: isFa,
                      ),
                    ),
                  if (isConnected) ...[
                    _SimpleStatChip(
                      icon: Icons.arrow_downward_rounded,
                      color: AppTheme.connectedEmerald,
                      text: Formatters.formatSpeed(
                        traffic.downloadSpeed,
                        persian: isFa,
                      ),
                    ),
                    _SimpleStatChip(
                      icon: Icons.arrow_upward_rounded,
                      color: AppTheme.warningAmber,
                      text: Formatters.formatSpeed(
                        traffic.uploadSpeed,
                        persian: isFa,
                      ),
                    ),
                  ],
                ],
              ),
            ],

            if (ctrl.simpleStatusNote != null &&
                ctrl.simpleStatusNote!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                ctrl.simpleStatusNote!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppTheme.accentCyan,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],

            const SizedBox(height: 18),

            // Dedicated "تغییر سرور / Change Server" + "بروزرسانی ساب‌ها" buttons!
            if (op == OperatorCategory.mci || op == OperatorCategory.mtn)
              Row(
                children: [
                  Expanded(
                    child: TvFocusCard(
                      color: AppTheme.primaryIndigo.withValues(alpha: 0.18),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      onTap: ctrl.switchSimpleToNextServer,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.swap_horiz_rounded,
                            color: AppTheme.accentCyan,
                            size: 20,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              isFa ? 'تغییر سرور' : 'Change Server',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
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
                      color: opColor.withValues(alpha: 0.16),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => ctrl.startSimpleOperatorFlow(
                        op!,
                        forceRefresh: true,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.refresh_rounded,
                            color: opColor,
                            size: 20,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              isFa
                                  ? 'بروزرسانی ساب‌های $opName'
                                  : 'Refresh $opName Subs',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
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

            // Non-intrusive live Background Speed-Test Progress Pill (while already connected!)
            if (ctrl.isSimpleBgTesting && ctrl.simpleBgOperator == op) ...[
              const SizedBox(height: 14),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: opColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: opColor.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(opColor),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isFa
                                ? 'تست سرعت باقی کانفیگ‌ها در پس‌زمینه (بدون تداخل با VPN)... ${Formatters.toPersianDigits('${pool.length}')} از ۱۰ آماده'
                                : 'Background speed-testing remaining servers (isolated)... ${pool.length}/10 ready',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: opColor,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: isFa ? 'توقف تست پس‌زمینه' : 'Stop background test',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: AppTheme.dangerRose,
                          ),
                          onPressed: ctrl.cancelSimpleBgTest,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: (pool.length / 10.0).clamp(0.1, 1.0),
                        minHeight: 4,
                        valueColor: AlwaysStoppedAnimation<Color>(opColor),
                        backgroundColor: opColor.withValues(alpha: 0.16),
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

  Widget _buildPersonalSubCard(
    BuildContext context,
    AppController ctrl,
    bool isFa,
  ) {
    final customSubs = ctrl.subscriptions
        .where((s) => s.operatorCategory == OperatorCategory.custom)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isFa ? 'افزودن ساب یا کانفیگ شخصی' : 'Add Personal Subscription',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _personalUrlCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: isFa
                        ? 'لینک اشتراک (https://...) یا کانفیگ (vless://...)'
                        : 'Subscription URL (https://...) or Config URI',
                    prefixIcon: const Icon(Icons.link_rounded),
                  ),
                ),
                if (_personalError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _personalError!,
                    style: const TextStyle(
                      color: AppTheme.dangerRose,
                      fontSize: 12.5,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        final clip =
                            await Clipboard.getData(Clipboard.kTextPlain);
                        if (clip?.text != null) {
                          _personalUrlCtrl.text = clip!.text!;
                        }
                      },
                      icon: const Icon(Icons.content_paste_rounded, size: 18),
                      label: Text(isFa ? 'جای‌گذاری' : 'Paste'),
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: _isAddingPersonal ? null : _addPersonalSub,
                      icon: _isAddingPersonal
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.bolt_rounded, size: 18),
                      label: Text(
                        isFa ? 'افزودن و اتصال' : 'Add & Connect',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (customSubs.isNotEmpty) ...[
          const SizedBox(height: 14),
          _buildSimpleConnectDashboard(
            context,
            ctrl,
            isFa,
            OperatorCategory.custom,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TvFocusCard(
                  color: AppTheme.primaryIndigo.withValues(alpha: 0.16),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  borderRadius: BorderRadius.circular(14),
                  onTap: ctrl.switchSimpleToNextServer,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.swap_horiz_rounded,
                        color: AppTheme.accentCyan,
                        size: 20,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isFa ? 'تغییر سرور' : 'Change Server',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TvFocusCard(
                  color: AppTheme.connectedEmerald.withValues(alpha: 0.16),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => ctrl.connectFastestInSubscription(
                    customSubs.first.id,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.bolt_rounded,
                        color: AppTheme.connectedEmerald,
                        size: 20,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isFa ? 'اتصال به سریع‌ترین' : 'Connect Fastest',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _SimpleSourceTile extends StatelessWidget {
  final bool selected;
  final Color accent;
  final String? logoAsset;
  final IconData? icon;
  final String title;
  final VoidCallback? onTap;

  const _SimpleSourceTile({
    required this.selected,
    required this.accent,
    required this.title,
    this.logoAsset,
    this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TvFocusCard(
      selected: selected,
      selectedBorderColor: accent,
      color: selected ? accent.withValues(alpha: 0.16) : null,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (logoAsset != null)
            SizedBox(
              width: 52,
              height: 52,
              child: Image.asset(logoAsset!, fit: BoxFit.contain),
            )
          else
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(icon ?? Icons.vpn_key_rounded, color: accent, size: 28),
            ),
          const SizedBox(height: 8),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12.5,
              color: selected ? accent : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// Branded animated searching card with pulsing radar rings around the cropped
/// MCI (Hamrah-e Aval) or MTN (Irancell) logo + live Progress Bar!
class _OperatorSearchAnimationCard extends StatefulWidget {
  final OperatorCategory operatorCategory;
  final double progress;
  final String stageText;
  final bool isPersian;
  final VoidCallback onCancel;

  const _OperatorSearchAnimationCard({
    required this.operatorCategory,
    required this.progress,
    required this.stageText,
    required this.isPersian,
    required this.onCancel,
  });

  @override
  State<_OperatorSearchAnimationCard> createState() =>
      _OperatorSearchAnimationCardState();
}

class _OperatorSearchAnimationCardState
    extends State<_OperatorSearchAnimationCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMtn = widget.operatorCategory == OperatorCategory.mtn;
    final accent =
        isMtn ? const Color(0xFFFFCC00) : const Color(0xFF4AC3D3);
    final logoPath = isMtn
        ? 'assets/images/logo_mtn_badge.png'
        : 'assets/images/logo_mci_badge.png';
    final headline = widget.isPersian
        ? (isMtn
            ? 'در حال یافتن بهترین کانفیگ برای ایرانسل...'
            : 'در حال یافتن بهترین کانفیگ برای همراه اول...')
        : (isMtn
            ? 'Finding the Best Config for Irancell...'
            : 'Finding the Best Config for Hamrah-e Aval...');
    final pct = (widget.progress.clamp(0.0, 1.0) * 100).round();

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: accent.withValues(alpha: 0.45), width: 1.4),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
        child: Column(
          children: [
            // Animated Pulsing + Orbiting Operator Emblem
            SizedBox(
              width: 156,
              height: 156,
              child: AnimatedBuilder(
                animation: _anim,
                builder: (context, child) {
                  final t = _anim.value;
                  final pulse1 = 1.0 + 0.45 * t;
                  final opacity1 = (1.0 - t).clamp(0.0, 1.0) * 0.55;
                  final t2 = (t + 0.5) % 1.0;
                  final pulse2 = 1.0 + 0.45 * t2;
                  final opacity2 = (1.0 - t2).clamp(0.0, 1.0) * 0.45;
                  final breathe = 1.0 + 0.04 * math.sin(t * 2 * math.pi);

                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      Transform.scale(
                        scale: pulse1,
                        child: Container(
                          width: 102,
                          height: 102,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: accent.withValues(alpha: opacity1),
                              width: 3,
                            ),
                          ),
                        ),
                      ),
                      Transform.scale(
                        scale: pulse2,
                        child: Container(
                          width: 102,
                          height: 102,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: accent.withValues(alpha: opacity2),
                              width: 2.5,
                            ),
                          ),
                        ),
                      ),
                      Transform.rotate(
                        angle: t * 2 * math.pi,
                        child: SizedBox(
                          width: 124,
                          height: 124,
                          child: CircularProgressIndicator(
                            strokeWidth: 3.2,
                            valueColor: AlwaysStoppedAnimation<Color>(accent),
                            backgroundColor: accent.withValues(alpha: 0.14),
                          ),
                        ),
                      ),
                      Transform.scale(
                        scale: breathe,
                        child: Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: accent.withValues(alpha: 0.4),
                                blurRadius: 22,
                              ),
                            ],
                          ),
                          child: child,
                        ),
                      ),
                    ],
                  );
                },
                child: Image.asset(logoPath, fit: BoxFit.contain),
              ),
            ),

            const SizedBox(height: 20),

            Text(
              headline,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
            ),

            const SizedBox(height: 10),

            Text(
              widget.stageText,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
            ),

            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: widget.progress.clamp(0.02, 1.0),
                      minHeight: 9,
                      valueColor: AlwaysStoppedAnimation<Color>(accent),
                      backgroundColor: accent.withValues(alpha: 0.16),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  widget.isPersian
                      ? '${Formatters.toPersianDigits('$pct')}٪'
                      : '$pct%',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            OutlinedButton.icon(
              onPressed: widget.onCancel,
              icon: const Icon(Icons.stop_rounded, size: 18),
              label: Text(widget.isPersian ? 'توقف جستجو' : 'Stop Search'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.dangerRose,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NeedsRefreshCard extends StatelessWidget {
  final OperatorCategory operatorCategory;
  final String message;
  final bool isPersian;
  final VoidCallback onRefresh;

  const _NeedsRefreshCard({
    required this.operatorCategory,
    required this.message,
    required this.isPersian,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final isMtn = operatorCategory == OperatorCategory.mtn;
    final accent =
        isMtn ? const Color(0xFFFFCC00) : const Color(0xFF4AC3D3);
    final opName = isMtn
        ? (isPersian ? 'ایرانسل' : 'Irancell')
        : (isPersian ? 'همراه اول' : 'Hamrah-e Aval');

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: AppTheme.warningAmber.withValues(alpha: 0.45),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          children: [
            SizedBox(
              width: 68,
              height: 68,
              child: Image.asset(
                isMtn
                    ? 'assets/images/logo_mtn_badge.png'
                    : 'assets/images/logo_mci_badge.png',
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.55,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onRefresh,
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.black,
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              ),
              icon: const Icon(Icons.sync_rounded),
              label: Text(
                isPersian
                    ? 'بروزرسانی ساب‌های $opName'
                    : 'Refresh $opName Subscriptions',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SimpleStatChip extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _SimpleStatChip({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
