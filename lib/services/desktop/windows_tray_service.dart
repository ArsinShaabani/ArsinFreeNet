import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';
import '../../core/utils/formatters.dart';
import '../../providers/app_controller.dart';

/// Manages Windows System Tray (near clock) & minimize/close-to-tray behavior.
class WindowsTrayService with TrayListener, WindowListener {
  final AppController controller;
  bool _initialized = false;
  bool _isExiting = false;
  String _lastMenuSignature = '';
  DateTime _lastTooltipUpdate = DateTime.fromMillisecondsSinceEpoch(0);

  WindowsTrayService(this.controller);

  Future<void> initialize() async {
    if (kIsWeb || !Platform.isWindows || _initialized) return;
    _initialized = true;

    try {
      await windowManager.ensureInitialized();
      const windowOptions = WindowOptions(
        size: Size(1060, 720),
        minimumSize: Size(420, 560),
        center: true,
        title: 'ArsinFreeNet',
      );
      await windowManager.waitUntilReadyToShow(windowOptions, () async {
        await windowManager.setPreventClose(true);
        if (controller.settings.startMinimized) {
          await windowManager.hide();
        } else {
          await windowManager.show();
          await windowManager.focus();
        }
      });

      windowManager.addListener(this);
      trayManager.addListener(this);

      final iconPath = _resolveTrayIconPath();
      if (iconPath != null) {
        await trayManager.setIcon(iconPath);
      }
      await _syncTrayState(forceMenu: true);

      controller.addListener(_onControllerChanged);
    } catch (_) {
      // Never block app startup if desktop shell denies tray access
    }
  }

  String? _resolveTrayIconPath() {
    final exeDir = p.dirname(Platform.resolvedExecutable);
    final candidates = [
      p.join(exeDir, 'data', 'flutter_assets', 'assets', 'images', 'app_icon.ico'),
      p.join(exeDir, 'app_icon.ico'),
      'assets/images/app_icon.ico',
    ];
    for (final path in candidates) {
      if (File(path).existsSync()) return path;
    }
    return 'assets/images/app_icon.ico';
  }

  void _onControllerChanged() {
    unawaited(_syncTrayState());
  }

  Future<void> _syncTrayState({bool forceMenu = false}) async {
    if (!_initialized || _isExiting) return;
    final isFa = controller.settings.isPersian;
    final connected = controller.isConnected;
    final connecting = controller.isConnecting;
    final sig = '$isFa|$connected|$connecting';

    if (forceMenu || sig != _lastMenuSignature) {
      _lastMenuSignature = sig;
      try {
        await trayManager.setContextMenu(
          Menu(
            items: [
              MenuItem(
                key: 'show',
                label: isFa ? 'نمایش ArsinFreeNet' : 'Show ArsinFreeNet',
              ),
              MenuItem.separator(),
              MenuItem(
                key: 'toggle',
                label: (connected || connecting)
                    ? (isFa ? 'قطع اتصال VPN' : 'Disconnect VPN')
                    : (isFa ? 'اتصال به VPN' : 'Connect VPN'),
              ),
              MenuItem(
                key: 'fastest',
                label: isFa ? 'اتصال به سریع‌ترین' : 'Connect Fastest',
              ),
              MenuItem(
                key: 'best',
                label: isFa ? 'یافتن بهترین کانفیگ سالم' : 'Find Best Working',
              ),
              MenuItem.separator(),
              MenuItem(
                key: 'exit',
                label: isFa ? 'خروج کامل' : 'Exit ArsinFreeNet',
              ),
            ],
          ),
        );
      } catch (_) {}
    }

    final now = DateTime.now();
    if (forceMenu ||
        now.difference(_lastTooltipUpdate) >= const Duration(seconds: 2)) {
      _lastTooltipUpdate = now;
      final server = controller.selectedConfig?.name ?? 'ArsinFreeNet';
      final tip = connected
          ? 'ArsinFreeNet • $server\n↓ ${Formatters.formatSpeed(controller.traffic.downloadSpeed)}  ↑ ${Formatters.formatSpeed(controller.traffic.uploadSpeed)}'
          : 'ArsinFreeNet (${isFa ? 'متصل نیست' : 'Disconnected'})';
      try {
        await trayManager.setToolTip(tip);
      } catch (_) {}
    }
  }

  Future<void> showWindow() async {
    try {
      final minimized = await windowManager.isMinimized();
      if (minimized) {
        await windowManager.restore();
      }
      await windowManager.show();
      await windowManager.focus();
    } catch (_) {}
  }

  Future<void> hideToTray() async {
    try {
      await windowManager.hide();
    } catch (_) {}
  }

  Future<void> destroyTrayOnly() async {
    if (!_initialized) return;
    _isExiting = true;
    try {
      await trayManager.destroy();
    } catch (_) {}
    try {
      await windowManager.setPreventClose(false);
    } catch (_) {}
  }

  Future<void> exitApplication() async {
    if (_isExiting) return;
    _isExiting = true;
    try {
      await controller.shutdownCleanly();
    } catch (_) {}
    try {
      await controller.onBeforeProcessExit?.call();
    } catch (_) {}
    try {
      await trayManager.destroy();
    } catch (_) {}
    try {
      await windowManager.setPreventClose(false);
      await windowManager.destroy();
    } catch (_) {
      exit(0);
    }
  }

  @override
  void onTrayIconMouseDown() {
    unawaited(_toggleWindowVisibility());
  }

  @override
  void onTrayIconRightMouseDown() {
    unawaited(trayManager.popUpContextMenu());
  }

  Future<void> _toggleWindowVisibility() async {
    try {
      final visible = await windowManager.isVisible();
      final minimized = await windowManager.isMinimized();
      if (visible && !minimized) {
        await hideToTray();
      } else {
        await showWindow();
      }
    } catch (_) {
      await showWindow();
    }
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case 'show':
        unawaited(showWindow());
        break;
      case 'toggle':
        unawaited(controller.toggleConnection());
        break;
      case 'fastest':
        unawaited(controller.connectFastestGlobal());
        break;
      case 'best':
        unawaited(controller.findBestWorkingConfigs(autoConnect: true));
        break;
      case 'exit':
        unawaited(exitApplication());
        break;
    }
  }

  @override
  void onWindowClose() {
    if (_isExiting) return;
    if (controller.settings.minimizeToTrayOnClose) {
      unawaited(hideToTray());
    } else {
      unawaited(exitApplication());
    }
  }

  @override
  void onWindowMinimize() {
    if (_isExiting) return;
    if (controller.settings.minimizeToTrayOnMinimize) {
      unawaited(hideToTray());
    }
  }

  void dispose() {
    if (!_initialized) return;
    controller.removeListener(_onControllerChanged);
    windowManager.removeListener(this);
    trayManager.removeListener(this);
    _initialized = false;
  }
}
