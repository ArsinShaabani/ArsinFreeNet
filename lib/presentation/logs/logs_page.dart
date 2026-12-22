import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../providers/app_controller.dart';

class LogsPage extends StatelessWidget {
  final AppController controller;

  const LogsPage({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final s = controller.strings;
        final logs = controller.logs;

        return Scaffold(
          appBar: AppBar(
            title: Text(s.navLogs),
            actions: [
              IconButton(
                tooltip: s.copyLogs,
                icon: const Icon(Icons.copy_all_rounded),
                onPressed: logs.isEmpty
                    ? null
                    : () {
                        Clipboard.setData(ClipboardData(text: logs.join('\n')));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(s.copyLogs)),
                        );
                      },
              ),
              IconButton(
                tooltip: s.clearLogs,
                icon: const Icon(Icons.delete_sweep_rounded),
                onPressed: logs.isEmpty ? null : controller.clearLogs,
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: Padding(
            padding: const EdgeInsets.all(14),
            child: Card(
              child: logs.isEmpty
                  ? Center(
                      child: Text(
                        controller.settings.isPersian
                            ? 'گزارشی ثبت نشده است'
                            : 'No logs yet',
                      ),
                    )
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(14),
                      itemCount: logs.length,
                      itemBuilder: (context, index) {
                        final line = logs[logs.length - 1 - index];
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: SelectableText(
                            line,
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        );
      },
    );
  }
}
