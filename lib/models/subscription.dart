import '../core/utils/formatters.dart';

class CatalogSubscriptionItem {
  final int index;
  final String fileName;
  final String mirrorUrl;
  final String sourceName; // Kept internally only; UI displays config name & update date
  final String sourceUrl;
  final String lastUpdatedTime; // e.g., 18:06 (МСК)
  final String lastUpdatedDate; // e.g., 22.12.2026
  final bool isSpecialWhitelistBypass;

  const CatalogSubscriptionItem({
    required this.index,
    required this.fileName,
    required this.mirrorUrl,
    required this.sourceName,
    required this.sourceUrl,
    required this.lastUpdatedTime,
    required this.lastUpdatedDate,
    this.isSpecialWhitelistBypass = false,
  });

  String displayConfigTitle({required bool isPersian}) {
    if (isSpecialWhitelistBypass) {
      return isPersian
          ? 'کانفیگ ${Formatters.toPersianDigits('$index')} • ویژه عبور SNI/CIDR'
          : 'Config #$index • SNI/CIDR Bypass';
    }
    return isPersian
        ? 'کانفیگ ${Formatters.toPersianDigits('$index')} ($fileName)'
        : 'Config #$index ($fileName)';
  }

  String get lastUpdatedLabel {
    final cleanTime = lastUpdatedTime.replaceAll('(МСК)', 'MSK').trim();
    if (lastUpdatedDate.isEmpty && cleanTime.isEmpty) return '';
    if (lastUpdatedDate.isEmpty) return cleanTime;
    if (cleanTime.isEmpty) return lastUpdatedDate;
    return '$lastUpdatedDate • $cleanTime';
  }
}

class SubscriptionItem {
  final String id;
  final String name;
  final String url;
  final String githubSource;
  final String? sourcePageUrl;
  final String? remoteLastUpdated; // e.g., 22.12.2026 • 18:06 MSK
  final DateTime? lastSyncedAt;
  final int configCount;
  final int? catalogIndex;
  final String? fileName;
  final bool autoUpdate;

  const SubscriptionItem({
    required this.id,
    required this.name,
    required this.url,
    required this.githubSource,
    this.sourcePageUrl,
    this.remoteLastUpdated,
    this.lastSyncedAt,
    this.configCount = 0,
    this.catalogIndex,
    this.fileName,
    this.autoUpdate = true,
  });

  /// Localized clean display title showing config name only (never GitHub repo owner/name).
  String displayTitle({required bool isPersian}) {
    if (catalogIndex != null) {
      if (catalogIndex == 26) {
        return isPersian
            ? 'کانفیگ ۲۶ • ویژه عبور SNI/CIDR'
            : 'Config #26 • SNI/CIDR Bypass';
      }
      final fn = fileName ?? '$catalogIndex.txt';
      return isPersian
          ? 'کانفیگ ${Formatters.toPersianDigits('$catalogIndex')} ($fn)'
          : 'Config #$catalogIndex ($fn)';
    }
    return name;
  }

  SubscriptionItem copyWith({
    String? id,
    String? name,
    String? url,
    String? githubSource,
    String? sourcePageUrl,
    String? remoteLastUpdated,
    DateTime? lastSyncedAt,
    int? configCount,
    int? catalogIndex,
    String? fileName,
    bool? autoUpdate,
  }) {
    return SubscriptionItem(
      id: id ?? this.id,
      name: name ?? this.name,
      url: url ?? this.url,
      githubSource: githubSource ?? this.githubSource,
      sourcePageUrl: sourcePageUrl ?? this.sourcePageUrl,
      remoteLastUpdated: remoteLastUpdated ?? this.remoteLastUpdated,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      configCount: configCount ?? this.configCount,
      catalogIndex: catalogIndex ?? this.catalogIndex,
      fileName: fileName ?? this.fileName,
      autoUpdate: autoUpdate ?? this.autoUpdate,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'githubSource': githubSource,
        'sourcePageUrl': sourcePageUrl,
        'remoteLastUpdated': remoteLastUpdated,
        'lastSyncedAt': lastSyncedAt?.toIso8601String(),
        'configCount': configCount,
        'catalogIndex': catalogIndex,
        'fileName': fileName,
        'autoUpdate': autoUpdate,
      };

  factory SubscriptionItem.fromJson(Map<String, dynamic> json) =>
      SubscriptionItem(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? 'Subscription',
        url: json['url'] as String? ?? '',
        githubSource: json['githubSource'] as String? ?? '',
        sourcePageUrl: json['sourcePageUrl'] as String?,
        remoteLastUpdated: json['remoteLastUpdated'] as String?,
        lastSyncedAt: json['lastSyncedAt'] != null
            ? DateTime.tryParse(json['lastSyncedAt'] as String)
            : null,
        configCount: (json['configCount'] as num?)?.toInt() ?? 0,
        catalogIndex: (json['catalogIndex'] as num?)?.toInt(),
        fileName: json['fileName'] as String?,
        autoUpdate: json['autoUpdate'] as bool? ?? true,
      );
}
