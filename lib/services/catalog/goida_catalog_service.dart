import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../core/constants/app_constants.dart';
import '../../models/subscription.dart';

class CatalogFetchResult {
  final List<CatalogSubscriptionItem> items;
  final String repoFullName;
  final DateTime? repoLastPushedAt;

  const CatalogFetchResult({
    required this.items,
    required this.repoFullName,
    this.repoLastPushedAt,
  });
}

class GoidaCatalogService {
  final http.Client _client;

  GoidaCatalogService({http.Client? client}) : _client = client ?? http.Client();

  /// Fetches live README table + repo metadata from GitHub (default: aneek0/goida-vpn-configs).
  Future<CatalogFetchResult> fetchCatalog({
    String owner = AppConstants.defaultCatalogOwner,
    String repo = AppConstants.defaultCatalogRepo,
    String branch = AppConstants.defaultCatalogBranch,
  }) async {
    final readmeUrl =
        'https://raw.githubusercontent.com/$owner/$repo/$branch/README.md';
    final apiUrl = 'https://api.github.com/repos/$owner/$repo';

    final headers = <String, String>{
      'User-Agent': '${AppConstants.appName}/${AppConstants.appVersion}',
      'Accept': 'text/plain',
    };

    final readmeResponse = await _client
        .get(Uri.parse(readmeUrl), headers: headers)
        .timeout(const Duration(seconds: 15));

    if (readmeResponse.statusCode != 200) {
      throw Exception(
        'Failed to fetch GitHub catalog (HTTP ${readmeResponse.statusCode})',
      );
    }

    final readmeText = utf8.decode(readmeResponse.bodyBytes, allowMalformed: true);
    final items = parseReadmeCatalog(
      readmeText,
      owner: owner,
      repo: repo,
      branch: branch,
    );

    DateTime? pushedAt;
    try {
      final apiRes = await _client
          .get(
            Uri.parse(apiUrl),
            headers: {
              'User-Agent': '${AppConstants.appName}/${AppConstants.appVersion}',
              'Accept': 'application/vnd.github+json',
            },
          )
          .timeout(const Duration(seconds: 8));
      if (apiRes.statusCode == 200) {
        final data = jsonDecode(apiRes.body) as Map<String, dynamic>;
        final pushedRaw = data['pushed_at'] as String?;
        if (pushedRaw != null) {
          pushedAt = DateTime.tryParse(pushedRaw)?.toLocal();
        }
      }
    } catch (_) {
      // Non-fatal if GitHub API rate-limits unauthenticated requests.
    }

    return CatalogFetchResult(
      items: items,
      repoFullName: '$owner/$repo',
      repoLastPushedAt: pushedAt,
    );
  }

  /// Parses the Markdown status table from goida-vpn-configs README.md.
  /// Expected row format:
  /// | 1 | [`1.txt`](https://github.com/.../1.txt) | [sakha1370/OpenRay](https://...) | 22:18 (МСК) | 17.12.2026 |
  static List<CatalogSubscriptionItem> parseReadmeCatalog(
    String markdown, {
    String owner = AppConstants.defaultCatalogOwner,
    String repo = AppConstants.defaultCatalogRepo,
    String branch = AppConstants.defaultCatalogBranch,
  }) {
    final items = <CatalogSubscriptionItem>[];
    final rowRegex = RegExp(
      r'^\|\s*(\d+)\s*\|\s*\[`?([^\]`]+)`?\]\(([^)]+)\)\s*\|\s*\[([^\]]+)\]\(([^)]+)\)\s*\|\s*([^|]+)\|\s*([^|]+)\|',
      multiLine: true,
    );

    for (final match in rowRegex.allMatches(markdown)) {
      final idx = int.tryParse(match.group(1)?.trim() ?? '') ?? 0;
      final fileName = match.group(2)?.trim() ?? '$idx.txt';
      final rawLink = match.group(3)?.trim() ?? '';
      final sourceName = match.group(4)?.trim() ?? 'Unknown';
      final sourceUrl = match.group(5)?.trim() ?? '';
      final timeStr = match.group(6)?.trim() ?? '';
      final dateStr = match.group(7)?.trim() ?? '';

      final normalizedMirrorUrl = _normalizeRawGithubUrl(
        rawLink,
        owner: owner,
        repo: repo,
        branch: branch,
        fileName: fileName,
      );

      final isSpecial = idx == 26 ||
          sourceName.toLowerCase().contains('sni') ||
          sourceName.toLowerCase().contains('cidr') ||
          sourceName.contains('белых списков');

      items.add(
        CatalogSubscriptionItem(
          index: idx,
          fileName: fileName,
          mirrorUrl: normalizedMirrorUrl,
          sourceName: sourceName,
          sourceUrl: sourceUrl,
          lastUpdatedTime: timeStr,
          lastUpdatedDate: dateStr,
          isSpecialWhitelistBypass: isSpecial,
        ),
      );
    }

    items.sort((a, b) => a.index.compareTo(b.index));
    return items;
  }

  /// Streams a subscription URL with a hard byte ceiling so gigantic lists (e.g. 100MB)
  /// never exhaust memory on Android TV or budget phones.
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

  static String _normalizeRawGithubUrl(
    String url, {
    required String owner,
    required String repo,
    required String branch,
    required String fileName,
  }) {
    if (url.contains('github.com/$owner/$repo/raw/refs/heads/$branch/')) {
      final tail = url.split('raw/refs/heads/$branch/').last;
      return 'https://raw.githubusercontent.com/$owner/$repo/$branch/$tail';
    }
    if (url.contains('github.com/$owner/$repo/raw/$branch/')) {
      final tail = url.split('raw/$branch/').last;
      return 'https://raw.githubusercontent.com/$owner/$repo/$branch/$tail';
    }
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }
    return 'https://raw.githubusercontent.com/$owner/$repo/$branch/githubmirror/$fileName';
  }
}
