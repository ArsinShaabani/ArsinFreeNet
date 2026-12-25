import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../core/constants/app_constants.dart';
import '../../models/subscription.dart';

class CatalogFetchResult {
  final List<CatalogSubscriptionItem> items;
  final String repoFullName;
  final DateTime? mciLastUpdatedAt;
  final DateTime? mtnLastUpdatedAt;

  const CatalogFetchResult({
    required this.items,
    required this.repoFullName,
    this.mciLastUpdatedAt,
    this.mtnLastUpdatedAt,
  });

  List<CatalogSubscriptionItem> get mciItems =>
      items.where((e) => e.operatorCategory == OperatorCategory.mci).toList();

  List<CatalogSubscriptionItem> get mtnItems =>
      items.where((e) => e.operatorCategory == OperatorCategory.mtn).toList();

  DateTime? get latestPushedAt {
    if (mciLastUpdatedAt == null) return mtnLastUpdatedAt;
    if (mtnLastUpdatedAt == null) return mciLastUpdatedAt;
    return mciLastUpdatedAt!.isAfter(mtnLastUpdatedAt!)
        ? mciLastUpdatedAt
        : mtnLastUpdatedAt;
  }
}

/// Fetches live free VPN subscription lists from `mahsanet/MahsaFreeConfig`,
/// cleanly separated into two Iranian operator categories:
/// - **همراه اول (MCI)**: `mci/sub_*.txt`
/// - **ایرانسل (MTN)**: `mtn/sub_*.txt`
class MahsaCatalogService {
  final http.Client _client;

  MahsaCatalogService({http.Client? client})
      : _client = client ?? http.Client();

  Future<CatalogFetchResult> fetchCatalog({
    String owner = AppConstants.defaultCatalogOwner,
    String repo = AppConstants.defaultCatalogRepo,
    String branch = AppConstants.defaultCatalogBranch,
  }) async {
    final results = await Future.wait([
      _fetchOperatorFolder(
        owner: owner,
        repo: repo,
        branch: branch,
        folder: AppConstants.mciCatalogPath,
        category: OperatorCategory.mci,
      ),
      _fetchOperatorFolder(
        owner: owner,
        repo: repo,
        branch: branch,
        folder: AppConstants.mtnCatalogPath,
        category: OperatorCategory.mtn,
      ),
    ]);

    final mci = results[0];
    final mtn = results[1];

    return CatalogFetchResult(
      items: [...mci.items, ...mtn.items],
      repoFullName: '$owner/$repo',
      mciLastUpdatedAt: mci.updatedAt,
      mtnLastUpdatedAt: mtn.updatedAt,
    );
  }

  Future<({List<CatalogSubscriptionItem> items, DateTime? updatedAt})>
      _fetchOperatorFolder({
    required String owner,
    required String repo,
    required String branch,
    required String folder,
    required OperatorCategory category,
  }) async {
    final headers = <String, String>{
      'User-Agent': '${AppConstants.appName}/${AppConstants.appVersion}',
      'Accept': 'application/vnd.github+json',
    };

    // Fetch latest commit timestamp for this operator folder in parallel
    final commitFuture = _fetchLatestCommitTime(
      owner: owner,
      repo: repo,
      branch: branch,
      folder: folder,
      headers: headers,
    );

    List<Map<String, dynamic>>? apiEntries;
    try {
      final contentsUrl =
          'https://api.github.com/repos/$owner/$repo/contents/$folder?ref=$branch';
      final res = await _client
          .get(Uri.parse(contentsUrl), headers: headers)
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is List) {
          apiEntries = decoded.whereType<Map<String, dynamic>>().toList();
        }
      }
    } catch (_) {
      // Fall back gracefully to direct raw.githubusercontent.com entries below
    }

    final updatedAt = await commitFuture;
    final dateStr = _formatDate(updatedAt);
    final timeStr = _formatTime(updatedAt);

    if (apiEntries != null && apiEntries.isNotEmpty) {
      final items = parseDirectoryContentsJson(
        apiEntries,
        owner: owner,
        repo: repo,
        branch: branch,
        folder: folder,
        category: category,
        lastUpdatedDate: dateStr,
        lastUpdatedTime: timeStr,
      );
      if (items.isNotEmpty) {
        return (items: items, updatedAt: updatedAt);
      }
    }

    // Resilient fallback if GitHub API is rate-limited on user's IP (still fetches live raw configs!)
    final fallbackItems = <CatalogSubscriptionItem>[];
    for (var i = 1; i <= 4; i++) {
      final fileName = 'sub_$i.txt';
      fallbackItems.add(
        CatalogSubscriptionItem(
          uniqueKey: '${category.name}:$fileName',
          operatorCategory: category,
          index: i,
          fileName: fileName,
          mirrorUrl:
              'https://raw.githubusercontent.com/$owner/$repo/$branch/$folder/$fileName',
          sourceUrl:
              'https://github.com/$owner/$repo/blob/$branch/$folder/$fileName',
          lastUpdatedDate: dateStr.isEmpty ? 'Live' : dateStr,
          lastUpdatedTime: timeStr,
        ),
      );
    }
    return (items: fallbackItems, updatedAt: updatedAt);
  }

  /// Parses GitHub Contents API JSON list for an operator folder (`mci` or `mtn`).
  static List<CatalogSubscriptionItem> parseDirectoryContentsJson(
    List<Map<String, dynamic>> entries, {
    required String owner,
    required String repo,
    required String branch,
    required String folder,
    required OperatorCategory category,
    String lastUpdatedDate = '',
    String lastUpdatedTime = '',
  }) {
    final items = <CatalogSubscriptionItem>[];

    for (final entry in entries) {
      if ((entry['type'] ?? '').toString() != 'file') continue;
      final name = (entry['name'] ?? '').toString().trim();
      if (name.isEmpty) continue;
      final lower = name.toLowerCase();
      if (!lower.endsWith('.txt') && !lower.endsWith('.sub') && !lower.endsWith('.conf')) {
        continue;
      }

      final numMatch = RegExp(r'(\d+)').firstMatch(name);
      final idx = numMatch != null
          ? (int.tryParse(numMatch.group(1)!) ?? (items.length + 1))
          : (items.length + 1);

      final rawUrl = (entry['download_url'] ?? '').toString().trim();
      final resolvedUrl = rawUrl.isNotEmpty
          ? rawUrl
          : 'https://raw.githubusercontent.com/$owner/$repo/$branch/$folder/$name';
      final htmlUrl = (entry['html_url'] ?? '').toString().trim();
      final sizeBytes = (entry['size'] as num?)?.toInt();

      items.add(
        CatalogSubscriptionItem(
          uniqueKey: '${category.name}:$name',
          operatorCategory: category,
          index: idx,
          fileName: name,
          mirrorUrl: resolvedUrl,
          sourceUrl: htmlUrl.isNotEmpty
              ? htmlUrl
              : 'https://github.com/$owner/$repo/blob/$branch/$folder/$name',
          lastUpdatedDate: lastUpdatedDate,
          lastUpdatedTime: lastUpdatedTime,
          sizeBytes: sizeBytes,
        ),
      );
    }

    items.sort((a, b) => a.index.compareTo(b.index));
    return items;
  }

  Future<DateTime?> _fetchLatestCommitTime({
    required String owner,
    required String repo,
    required String branch,
    required String folder,
    required Map<String, String> headers,
  }) async {
    try {
      final url =
          'https://api.github.com/repos/$owner/$repo/commits?sha=$branch&path=$folder&per_page=1';
      final res = await _client
          .get(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is List && decoded.isNotEmpty) {
          final first = decoded.first as Map<String, dynamic>;
          final commit = first['commit'] as Map<String, dynamic>?;
          final committer = commit?['committer'] as Map<String, dynamic>?;
          final dateRaw = committer?['date'] as String?;
          if (dateRaw != null) {
            return DateTime.tryParse(dateRaw)?.toLocal();
          }
        }
      }
    } catch (_) {}
    return null;
  }

  static String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  static String _formatTime(DateTime? dt) {
    if (dt == null) return '';
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  /// Streams a subscription URL with a hard byte cap to keep memory light on Android TV.
  Future<String> fetchSubscriptionContent(
    String url, {
    int maxBytes = AppConstants.defaultMaxDownloadBytes,
  }) async {
    final request = http.Request('GET', Uri.parse(url));
    request.headers['User-Agent'] =
        '${AppConstants.appName}/${AppConstants.appVersion}';
    request.headers['Accept'] = '*/*';

    final streamed = await _client
        .send(request)
        .timeout(const Duration(seconds: 20));

    if (streamed.statusCode != 200) {
      throw Exception('HTTP ${streamed.statusCode} while fetching $url');
    }

    final buffer = <int>[];
    await for (final chunk in streamed.stream) {
      final remaining = maxBytes - buffer.length;
      if (remaining <= 0) break;
      if (chunk.length <= remaining) {
        buffer.addAll(chunk);
      } else {
        buffer.addAll(chunk.sublist(0, remaining));
        break;
      }
    }

    return utf8.decode(buffer, allowMalformed: true);
  }
}
