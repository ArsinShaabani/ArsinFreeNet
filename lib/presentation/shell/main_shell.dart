import 'package:flutter/material.dart';
import '../../providers/app_controller.dart';
import '../home/home_page.dart';
import '../logs/logs_page.dart';
import '../settings/settings_page.dart';
import '../subscriptions/subscriptions_page.dart';

class MainShell extends StatefulWidget {
  final AppController controller;

  const MainShell({super.key, required this.controller});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final s = widget.controller.strings;
        final width = MediaQuery.of(context).size.width;
        final useRail = width >= 720 || widget.controller.isTvMode;

        final pages = [
          HomePage(
            controller: widget.controller,
            onOpenSubscriptionsTab: () => setState(() => _index = 1),
          ),
          SubscriptionsPage(controller: widget.controller),
          SettingsPage(controller: widget.controller),
          LogsPage(controller: widget.controller),
        ];

        final destinations = [
          (Icons.shield_outlined, Icons.shield_rounded, s.navHome),
          (Icons.rss_feed_outlined, Icons.rss_feed_rounded, s.navSubscriptions),
          (Icons.settings_outlined, Icons.settings_rounded, s.navSettings),
          (Icons.terminal_outlined, Icons.terminal_rounded, s.navLogs),
        ];

        if (useRail) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: (i) => setState(() => _index = i),
                  extended: width >= 1060,
                  labelType: width >= 1060
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.all,
                  destinations: [
                    for (final d in destinations)
                      NavigationRailDestination(
                        icon: Icon(d.$1),
                        selectedIcon: Icon(d.$2),
                        label: Text(d.$3),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: IndexedStack(index: _index, children: pages),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          body: IndexedStack(index: _index, children: pages),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: [
              for (final d in destinations)
                NavigationDestination(
                  icon: Icon(d.$1),
                  selectedIcon: Icon(d.$2),
                  label: d.$3,
                ),
            ],
          ),
        );
      },
    );
  }
}
