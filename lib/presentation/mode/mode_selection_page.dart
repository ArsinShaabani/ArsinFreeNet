import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../models/app_settings.dart';
import '../../providers/app_controller.dart';
import '../widgets/tv_focus_card.dart';

class ModeSelectionPage extends StatefulWidget {
  final AppController controller;

  const ModeSelectionPage({super.key, required this.controller});

  @override
  State<ModeSelectionPage> createState() => _ModeSelectionPageState();
}

class _ModeSelectionPageState extends State<ModeSelectionPage> {
  late bool _rememberChoice;

  @override
  void initState() {
    super.initState();
    _rememberChoice = widget.controller.settings.rememberModeOnStart;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final isFa = ctrl.settings.isPersian;
        final isWide = MediaQuery.of(context).size.width >= 720;

        return Scaffold(
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            actions: [
              TextButton.icon(
                onPressed: ctrl.toggleLanguage,
                icon: const Icon(Icons.translate_rounded, size: 18),
                label: Text(isFa ? 'EN' : 'فارسی'),
              ),
              const SizedBox(width: 10),
            ],
          ),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 780),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Floating transparent Persian winged emblem
                      SizedBox(
                        width: 96,
                        height: 82,
                        child: Image.asset(
                          'assets/images/app_icon.png',
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.shield_rounded,
                            size: 64,
                            color: AppTheme.connectedEmerald,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'ArsinFreeNet',
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isFa
                            ? 'حالت کاربری نرم‌افزار را انتخاب کنید'
                            : 'Choose Your Preferred App Mode',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: AppTheme.accentCyan,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(height: 26),

                      // Two big mode cards (Simple vs Advanced)
                      if (isWide)
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _ModeCard(
                                  autofocus: true,
                                  accent: AppTheme.connectedEmerald,
                                  icon: Icons.auto_awesome_rounded,
                                  badgeText: isFa ? 'پیشنهادی' : 'Recommended',
                                  title: isFa ? 'حالت ساده' : 'Simple Mode',
                                  subtitle: isFa
                                      ? 'مخصوص استفاده سریع و راحت؛ انتخاب همراه اول، ایرانسل یا ساب شخصی با یافتن و اتصال خودکار به بهترین سرورها'
                                      : 'Clean 1-tap experience for Free MCI, Free Irancell, or Personal sub with automatic top-10 server discovery & failover',
                                  chips: isFa
                                      ? const [
                                          'همراه اول',
                                          'ایرانسل',
                                          'ساب شخصی',
                                          'تغییر سرور خودکار',
                                        ]
                                      : const [
                                          'Free MCI',
                                          'Free Irancell',
                                          'Personal Sub',
                                          'Auto Failover',
                                        ],
                                  onTap: () => ctrl.chooseUiMode(
                                    AppUiMode.simple,
                                    remember: _rememberChoice,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: _ModeCard(
                                  accent: AppTheme.primaryIndigo,
                                  icon: Icons.tune_rounded,
                                  badgeText: isFa ? 'حرفه‌ای' : 'Pro',
                                  title: isFa ? 'حالت پیشرفته' : 'Advanced Mode',
                                  subtitle: isFa
                                      ? 'امکانات کامل مدیریت اشتراک‌ها، تست سرعت گروهی، تنظیمات DNS، مسیریابی، اشتراک شبکه داخلی و گزارش‌های زنده'
                                      : 'Full control over subscriptions, batch speed tests, DNS, routing rules, LAN VPN share & live core logs',
                                  chips: isFa
                                      ? const [
                                          'تنظیمات کامل',
                                          'تست سرعت گروهی',
                                          'اشتراک LAN',
                                          'گزارش زنده',
                                        ]
                                      : const [
                                          'Full Settings',
                                          'Batch Speed Test',
                                          'LAN Share',
                                          'Live Logs',
                                        ],
                                  onTap: () => ctrl.chooseUiMode(
                                    AppUiMode.advanced,
                                    remember: _rememberChoice,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else ...[
                        _ModeCard(
                          autofocus: true,
                          accent: AppTheme.connectedEmerald,
                          icon: Icons.auto_awesome_rounded,
                          badgeText: isFa ? 'پیشنهادی' : 'Recommended',
                          title: isFa ? 'حالت ساده' : 'Simple Mode',
                          subtitle: isFa
                              ? 'انتخاب همراه اول، ایرانسل یا ساب شخصی با یافتن خودکار ۱۰ سرور برتر و اتصال هوشمند'
                              : 'One-tap Free MCI, Free Irancell, or Personal sub with automatic top-10 server discovery',
                          chips: isFa
                              ? const ['همراه اول', 'ایرانسل', 'ساب شخصی']
                              : const ['Free MCI', 'Free Irancell', 'Personal Sub'],
                          onTap: () => ctrl.chooseUiMode(
                            AppUiMode.simple,
                            remember: _rememberChoice,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _ModeCard(
                          accent: AppTheme.primaryIndigo,
                          icon: Icons.tune_rounded,
                          badgeText: isFa ? 'حرفه‌ای' : 'Pro',
                          title: isFa ? 'حالت پیشرفته' : 'Advanced Mode',
                          subtitle: isFa
                              ? 'مدیریت کامل ساب‌ها، تست سرعت، تنظیمات DNS، مسیریابی، اشتراک شبکه داخلی و گزارش‌ها'
                              : 'Full control over subscriptions, speed tests, DNS, routing, LAN share & logs',
                          chips: isFa
                              ? const ['تنظیمات کامل', 'اشتراک LAN', 'گزارش زنده']
                              : const ['Full Settings', 'LAN Share', 'Live Logs'],
                          onTap: () => ctrl.chooseUiMode(
                            AppUiMode.advanced,
                            remember: _rememberChoice,
                          ),
                        ),
                      ],

                      const SizedBox(height: 18),

                      // Optional "Remember my choice" checkbox
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () =>
                            setState(() => _rememberChoice = !_rememberChoice),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Checkbox(
                                value: _rememberChoice,
                                onChanged: (v) => setState(
                                  () => _rememberChoice = v ?? false,
                                ),
                              ),
                              Flexible(
                                child: Text(
                                  isFa
                                      ? 'دفعه بعد مستقیم وارد همین حالت شو (هر زمان قابل تغییر است)'
                                      : 'Skip this screen next time (can switch anytime)',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ),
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
}

class _ModeCard extends StatelessWidget {
  final Color accent;
  final IconData icon;
  final String badgeText;
  final String title;
  final String subtitle;
  final List<String> chips;
  final VoidCallback onTap;
  final bool autofocus;

  const _ModeCard({
    required this.accent,
    required this.icon,
    required this.badgeText,
    required this.title,
    required this.subtitle,
    required this.chips,
    required this.onTap,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    return TvFocusCard(
      autofocus: autofocus,
      selectedBorderColor: accent,
      padding: const EdgeInsets.all(20),
      borderRadius: BorderRadius.circular(22),
      color: accent.withValues(alpha: 0.09),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: accent, size: 28),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: accent.withValues(alpha: 0.45)),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    color: accent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 13,
                  height: 1.5,
                ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in chips)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: accent.withValues(alpha: 0.25)),
                  ),
                  child: Text(
                    c,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
