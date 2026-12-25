import '../core/utils/formatters.dart';

enum OperatorCategory {
  mci,
  mtn,
  custom;

  String displayName({required bool isPersian}) {
    switch (this) {
      case OperatorCategory.mci:
        return isPersian ? 'همراه اول' : 'MCI (Hamrah-e Aval)';
      case OperatorCategory.mtn:
        return isPersian ? 'ایرانسل' : 'Irancell (MTN)';
      case OperatorCategory.custom:
        return isPersian ? 'دلخواه' : 'Custom';
    }
  }

  String shortBadge({required bool isPersian}) {
    switch (this) {
      case OperatorCategory.mci:
        return isPersian ? 'همراه اول' : 'MCI';
      case OperatorCategory.mtn:
        return isPersian ? 'ایرانسل' : 'MTN';
      case OperatorCategory.custom:
        return isPersian ? 'دلخواه' : 'SUB';
    }
  }

  static OperatorCategory fromString(String? value, {String? urlHint}) {
    final normalized = (value ?? '').toLowerCase().trim();
    if (normalized == 'mci') return OperatorCategory.mci;
    if (normalized == 'mtn') return OperatorCategory.mtn;
    if (normalized == 'custom') return OperatorCategory.custom;
    final u = (urlHint ?? '').toLowerCase();
    if (u.contains('/mci/')) return OperatorCategory.mci;
    if (u.contains('/mtn/')) return OperatorCategory.mtn;
    return OperatorCategory.custom;
  }
}

class CatalogSubscriptionItem {
  final String uniqueKey; // e.g., 'mci:sub_1.txt'
  final OperatorCategory operatorCategory;
  final int index;
  final String fileName;
  final String mirrorUrl;
  final String sourceUrl;
  final String lastUpdatedDate;
  final String lastUpdatedTime;
  final int? sizeBytes;

  const CatalogSubscriptionItem({
    required this.uniqueKey,
    required this.operatorCategory,
    required this.index,
    required this.fileName,
    required this.mirrorUrl,
    required this.sourceUrl,
    required this.lastUpdatedDate,
    required this.lastUpdatedTime,
    this.sizeBytes,
  });

  String displayConfigTitle({required bool isPersian}) {
    final op = operatorCategory.shortBadge(isPersian: isPersian);
    final numLabel =
        isPersian ? Formatters.toPersianDigits('$index') : '$index';
    return isPersian
        ? '$op • اشتراک $numLabel ($fileName)'
        : '$op • Sub #$numLabel ($fileName)';
  }

  String get lastUpdatedLabel {
    if (lastUpdatedDate.isEmpty && lastUpdatedTime.isEmpty) return '';
    if (lastUpdatedDate.isEmpty) return lastUpdatedTime;
    if (lastUpdatedTime.isEmpty) return lastUpdatedDate;
    return '$lastUpdatedDate • $lastUpdatedTime';
  }
}

class SubscriptionItem {
  final String id;
  final String name;
  final String url;
  final OperatorCategory operatorCategory;
  final String githubSource;
  final String? sourcePageUrl;
  final String? remoteLastUpdated;
  final DateTime? lastSyncedAt;
  final int configCount;
  final int? catalogIndex;
  final String? fileName;
  final bool autoUpdate;

  const SubscriptionItem({
    required this.id,
    required this.name,
    required this.url,
    this.operatorCategory = OperatorCategory.custom,
    this.githubSource = '',
    this.sourcePageUrl,
    this.remoteLastUpdated,
    this.lastSyncedAt,
    this.configCount = 0,
    this.catalogIndex,
    this.fileName,
    this.autoUpdate = true,
  });

  /// Clean localized title showing operator category & subscription number.
  String displayTitle({required bool isPersian}) {
    if (operatorCategory != OperatorCategory.custom && catalogIndex != null) {
      final op = operatorCategory.shortBadge(isPersian: isPersian);
      final fn = fileName ?? 'sub_$catalogIndex.txt';
      final numLabel = isPersian
          ? Formatters.toPersianDigits('$catalogIndex')
          : '$catalogIndex';
      return isPersian
          ? '$op • اشتراک $numLabel ($fn)'
          : '$op • Sub #$numLabel ($fn)';
    }
    return name;
  }

  SubscriptionItem copyWith({
    String? id,
    String? name,
    String? url,
    OperatorCategory? operatorCategory,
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
      operatorCategory: operatorCategory ?? this.operatorCategory,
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
        'operatorCategory': operatorCategory.name,
        'githubSource': githubSource,
        'sourcePageUrl': sourcePageUrl,
        'remoteLastUpdated': remoteLastUpdated,
        'lastSyncedAt': lastSyncedAt?.toIso8601String(),
        'configCount': configCount,
        'catalogIndex': catalogIndex,
        'fileName': fileName,
        'autoUpdate': autoUpdate,
      };

  factory SubscriptionItem.fromJson(Map<String, dynamic> json) {
    final url = json['url'] as String? ?? '';
    return SubscriptionItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Subscription',
      url: url,
      operatorCategory: OperatorCategory.fromString(
        json['operatorCategory'] as String?,
        urlHint: url,
      ),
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
}
