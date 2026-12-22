enum VpnConnectionState {
  disconnected,
  connecting,
  connected,
  disconnecting,
  error,
}

class LanShareStats {
  final String localIp;
  final int port;
  final int connectedClients;
  final int activeConnections;
  final int uploadBytes;
  final int downloadBytes;

  const LanShareStats({
    this.localIp = '',
    this.port = 12338,
    this.connectedClients = 0,
    this.activeConnections = 0,
    this.uploadBytes = 0,
    this.downloadBytes = 0,
  });

  static const LanShareStats empty = LanShareStats();

  String get endpoint => localIp.isNotEmpty ? '$localIp:$port' : '0.0.0.0:$port';

  LanShareStats copyWith({
    String? localIp,
    int? port,
    int? connectedClients,
    int? activeConnections,
    int? uploadBytes,
    int? downloadBytes,
  }) {
    return LanShareStats(
      localIp: localIp ?? this.localIp,
      port: port ?? this.port,
      connectedClients: connectedClients ?? this.connectedClients,
      activeConnections: activeConnections ?? this.activeConnections,
      uploadBytes: uploadBytes ?? this.uploadBytes,
      downloadBytes: downloadBytes ?? this.downloadBytes,
    );
  }
}

class TrafficStats {
  final int uploadSpeed; // bytes/sec
  final int downloadSpeed; // bytes/sec
  final int sessionUpload; // bytes in current session
  final int sessionDownload; // bytes in current session
  final int totalUpload; // lifetime + session bytes
  final int totalDownload; // lifetime + session bytes
  final List<int> downloadHistory; // recent samples for sparkline
  final List<int> uploadHistory;

  const TrafficStats({
    this.uploadSpeed = 0,
    this.downloadSpeed = 0,
    this.sessionUpload = 0,
    this.sessionDownload = 0,
    this.totalUpload = 0,
    this.totalDownload = 0,
    this.downloadHistory = const [],
    this.uploadHistory = const [],
  });

  static const TrafficStats zero = TrafficStats();

  TrafficStats copyWith({
    int? uploadSpeed,
    int? downloadSpeed,
    int? sessionUpload,
    int? sessionDownload,
    int? totalUpload,
    int? totalDownload,
    List<int>? downloadHistory,
    List<int>? uploadHistory,
  }) {
    return TrafficStats(
      uploadSpeed: uploadSpeed ?? this.uploadSpeed,
      downloadSpeed: downloadSpeed ?? this.downloadSpeed,
      sessionUpload: sessionUpload ?? this.sessionUpload,
      sessionDownload: sessionDownload ?? this.sessionDownload,
      totalUpload: totalUpload ?? this.totalUpload,
      totalDownload: totalDownload ?? this.totalDownload,
      downloadHistory: downloadHistory ?? this.downloadHistory,
      uploadHistory: uploadHistory ?? this.uploadHistory,
    );
  }
}
