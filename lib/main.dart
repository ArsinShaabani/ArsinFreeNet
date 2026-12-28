import 'dart:io';
import 'dart:ui' show AppExitResponse;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'presentation/shell/main_shell.dart';
import 'providers/app_controller.dart';
import 'services/desktop/windows_single_instance_service.dart';
import 'services/desktop/windows_tray_service.dart';

WindowsTrayService? _windowsTrayService;
WindowsSingleInstanceService? _singleInstanceService;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Strict Windows Single-Instance Guard: if already running (even hidden in
  // System Tray), bring the existing window to front and exit immediately!
  if (!kIsWeb && Platform.isWindows) {
    _singleInstanceService = WindowsSingleInstanceService();
    final isPrimary = await _singleInstanceService!.acquireOrActivateExisting();
    if (!isPrimary) {
      exit(0);
    }
  }

  final controller = AppController();
  await controller.initialize();
  if (!kIsWeb && Platform.isWindows) {
    _windowsTrayService = WindowsTrayService(controller);
    _singleInstanceService?.setFocusHandler(
      () => _windowsTrayService!.showWindow(),
    );
    controller.onBeforeProcessExit = () async {
      await _singleInstanceService?.dispose();
      await _windowsTrayService?.destroyTrayOnly();
    };
    await _windowsTrayService!.initialize();
  }
  runApp(ArsinFreeNetApp(controller: controller));
}

class ArsinFreeNetApp extends StatefulWidget {
  final AppController controller;
  final bool checkUpdateOnStart;

  const ArsinFreeNetApp({
    super.key,
    required this.controller,
    this.checkUpdateOnStart = true,
  });

  @override
  State<ArsinFreeNetApp> createState() => _ArsinFreeNetAppState();
}

class _ArsinFreeNetAppState extends State<ArsinFreeNetApp> {
  AppLifecycleListener? _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onExitRequested: () async {
        // Guaranteed cleanup on Windows/OS exit: disconnect VPN, restore Internet Proxy, kill sing-box!
        await widget.controller.shutdownCleanly();
        return AppExitResponse.exit;
      },
    );
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final settings = controller.settings;
        final isPersian = settings.isPersian;
        final platformBrightness =
            WidgetsBinding.instance.platformDispatcher.platformBrightness;

        return Shortcuts(
          shortcuts: const <ShortcutActivator, Intent>{
            // Ensure Android TV remote Select/DPAD Center activates focused widgets globally
            SingleActivator(LogicalKeyboardKey.select): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.gameButtonA): ActivateIntent(),
          },
          child: MaterialApp(
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            locale: Locale(settings.languageCode),
            supportedLocales: const [Locale('fa'), Locale('en')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: AppTheme.buildTheme(
              option: settings.themeMode,
              platformBrightness: platformBrightness,
              isPersian: isPersian,
            ),
            builder: (context, child) {
              return Directionality(
                textDirection:
                    isPersian ? TextDirection.rtl : TextDirection.ltr,
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: MainShell(
              controller: controller,
              checkUpdateOnStart: widget.checkUpdateOnStart,
            ),
          ),
        );
      },
    );
  }
}
