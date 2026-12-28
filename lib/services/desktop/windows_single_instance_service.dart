import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';

/// Guarantees ArsinFreeNet runs as a strict SINGLE INSTANCE on Windows.
/// - First instance atomically binds an exclusive loopback IPC port (`shared: false`).
/// - Any subsequent launch detects the existing instance, sends a wake/show command
///   (even if the running instance is hidden inside the Windows System Tray), and
///   returns `false` so `main()` exits immediately with zero duplicate window!
class WindowsSingleInstanceService {
  static const List<int> _ipcPorts = [47391, 47392];
  static const String _showCommand = 'ARSIN_SHOW_WINDOW';
  static const String _ackReply = 'ARSIN_OK';

  ServerSocket? _server;
  Future<void> Function()? _onFocusRequested;

  /// Attempts to claim the single-instance lock on Windows.
  /// Returns `true` if this is the primary instance, or `false` if an existing
  /// instance was found and signaled to come to the foreground.
  Future<bool> acquireOrActivateExisting({
    Future<void> Function()? onFocusRequested,
  }) async {
    if (kIsWeb || !Platform.isWindows) return true;
    _onFocusRequested = onFocusRequested;

    for (final port in _ipcPorts) {
      try {
        final server = await ServerSocket.bind(
          InternetAddress.loopbackIPv4,
          port,
          shared: false,
        );
        _server = server;
        server.listen(_handleIncomingConnection);
        return true;
      } on SocketException {
        // Port is occupied — check if it's our own running ArsinFreeNet instance!
        final activated = await _signalExistingInstance(port);
        if (activated) {
          return false;
        }
        // Otherwise an unrelated app occupies this port; try the next fallback port.
      } catch (_) {
        return true;
      }
    }
    return true;
  }

  void setFocusHandler(Future<void> Function() handler) {
    _onFocusRequested = handler;
  }

  Future<bool> _signalExistingInstance(int port) async {
    Socket? socket;
    try {
      socket = await Socket.connect(
        InternetAddress.loopbackIPv4,
        port,
        timeout: const Duration(milliseconds: 500),
      );
      socket.writeln(_showCommand);
      await socket.flush();

      final completer = Completer<bool>();
      final buffer = StringBuffer();
      late StreamSubscription<List<int>> sub;
      sub = socket.listen(
        (chunk) {
          buffer.write(utf8.decode(chunk, allowMalformed: true));
          if (buffer.toString().contains(_ackReply) && !completer.isCompleted) {
            completer.complete(true);
            unawaited(sub.cancel());
          }
        },
        onError: (_) {
          if (!completer.isCompleted) completer.complete(false);
        },
        onDone: () {
          if (!completer.isCompleted) {
            completer.complete(buffer.toString().contains(_ackReply));
          }
        },
      );

      return await completer.future.timeout(
        const Duration(milliseconds: 700),
        onTimeout: () => false,
      );
    } catch (_) {
      return false;
    } finally {
      try {
        socket?.destroy();
      } catch (_) {}
    }
  }

  void _handleIncomingConnection(Socket client) {
    final buffer = StringBuffer();
    client.listen(
      (chunk) {
        buffer.write(utf8.decode(chunk, allowMalformed: true));
        if (buffer.toString().contains(_showCommand)) {
          try {
            client.writeln(_ackReply);
            unawaited(client.flush().then((_) => client.close()));
          } catch (_) {}
          final handler = _onFocusRequested;
          if (handler != null) {
            unawaited(handler());
          }
        }
      },
      onError: (_) {
        try {
          client.destroy();
        } catch (_) {}
      },
    );
  }

  Future<void> dispose() async {
    final s = _server;
    _server = null;
    if (s != null) {
      try {
        await s.close();
      } catch (_) {}
    }
  }
}
