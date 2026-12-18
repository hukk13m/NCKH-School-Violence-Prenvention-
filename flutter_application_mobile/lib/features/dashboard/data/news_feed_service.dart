import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Chuyên mục tin tức an toàn & phòng chống bạo lực học đường (sắp xếp theo từ khóa).
enum AnnouncementCategory {
  all,
  schoolViolence, // Bạo lực học đường & ứng xử
  cyberSafety, // An toàn mạng & phòng chống lừa đảo
  counselingSkills, // Tâm lý học đường & kỹ năng bảo vệ
  school, // Thông báo Nhà trường UEL
}

/// Dữ liệu bài thông báo / tin tức an toàn học đường và báo chính thống.
class AnnouncementItem {
  const AnnouncementItem({
    required this.id,
    required this.category,
    required this.badgeLabel,
    required this.title,
    required this.summary,
    required this.content,
    required this.publishedDate,
    required this.accentColor,
    required this.icon,
    this.imageUrl,
    this.assetImagePath,
    this.articleUrl,
    this.sourceName,
    this.occasionTag,
    this.relevanceScore = 0,
    this.matchedKeywords = const [],
  });

  final String id;
  final AnnouncementCategory category;
  final String badgeLabel;
  final String title;
  final String summary;
  final String content;
  final String publishedDate;
  final Color accentColor;
  final IconData icon;
  final String? imageUrl;
  final String? assetImagePath;
  final String? articleUrl;
  final String? sourceName;
  final String? occasionTag;
  final int relevanceScore;
  final List<String> matchedKeywords;

  AnnouncementItem copyWith({String? imageUrl}) {
    return AnnouncementItem(
      id: id,
      category: category,
      badgeLabel: badgeLabel,
      title: title,
      summary: summary,
      content: content,
      publishedDate: publishedDate,
      accentColor: accentColor,
      icon: icon,
      imageUrl: imageUrl ?? this.imageUrl,
      assetImagePath: assetImagePath,
      articleUrl: articleUrl,
      sourceName: sourceName,
      occasionTag: occasionTag,
      relevanceScore: relevanceScore,
      matchedKeywords: matchedKeywords,
    );
  }
}

class _RssFeedSource {
  const _RssFeedSource({
    required this.url,
    required this.defaultCategory,
    required this.sourceName,
  });

  final String url;
  final AnnouncementCategory defaultCategory;
  final String sourceName;
}

class _KeywordRule {
  const _KeywordRule(this.keyword, this.weight);

  final String keyword;
  final int weight;
}

class _CategoryMeta {
  const _CategoryMeta({
    required this.badgeLabel,
    required this.accentColor,
    required this.icon,
    required this.assetImagePath,
  });

  final String badgeLabel;
  final Color accentColor;
  final IconData icon;
  final String assetImagePath;
}

/// Dịch vụ lấy tin tức chính thống từ các đầu báo Việt Nam uy tín,
/// tự động phân nhóm & sắp xếp theo từ khóa liên quan đến bạo lực học đường,
/// đồng thời đảm bảo mỗi bài viết đều có ảnh hiển thị (RSS / og:image / asset).
class NewsFeedService {
  NewsFeedService({this.client});

  final http.Client? client;

  static List<AnnouncementItem>? _cachedItems;
  static DateTime? _lastFetchedAt;
  static const Duration _cacheTtl = Duration(minutes: 10);

  static const List<_RssFeedSource> _sources = [
    _RssFeedSource(
      url: 'https://vnexpress.net/rss/giao-duc.rss',
      defaultCategory: AnnouncementCategory.schoolViolence,
      sourceName: 'vnexpress.net',
    ),
    _RssFeedSource(
      url: 'https://vnexpress.net/rss/phap-luat.rss',
      defaultCategory: AnnouncementCategory.cyberSafety,
      sourceName: 'vnexpress.net',
    ),
    _RssFeedSource(
      url: 'https://tuoitre.vn/rss/giao-duc.rss',
      defaultCategory: AnnouncementCategory.schoolViolence,
      sourceName: 'tuoitre.vn',
    ),
    _RssFeedSource(
      url: 'https://thanhnien.vn/rss/giao-duc.rss',
      defaultCategory: AnnouncementCategory.counselingSkills,
      sourceName: 'thanhnien.vn',
    ),
    _RssFeedSource(
      url: 'https://baochinhphu.vn/giao-duc.rss',
      defaultCategory: AnnouncementCategory.schoolViolence,
      sourceName: 'baochinhphu.vn',
    ),
    _RssFeedSource(
      url: 'https://baochinhphu.vn/xa-hoi.rss',
      defaultCategory: AnnouncementCategory.counselingSkills,
      sourceName: 'baochinhphu.vn',
    ),
  ];

  static const Map<AnnouncementCategory, List<_KeywordRule>> _keywordRules = {
    AnnouncementCategory.schoolViolence: [
      _KeywordRule('bạo lực học đường', 10),
      _KeywordRule('đánh bạn', 8),
      _KeywordRule('đánh nhau', 8),
      _KeywordRule('hành hung', 7),
      _KeywordRule('xô xát', 7),
      _KeywordRule('bắt nạt', 7),
      _KeywordRule('cô lập', 6),
      _KeywordRule('đe dọa', 6),
      _KeywordRule('ép buộc', 5),
      _KeywordRule('tệ nạn học đường', 7),
      _KeywordRule('kỷ luật', 4),
      _KeywordRule('đình chỉ học', 5),
      _KeywordRule('nữ sinh', 4),
      _KeywordRule('nam sinh', 4),
      _KeywordRule('bạo lực', 5),
      _KeywordRule('học đường', 4),
      _KeywordRule('trường học', 2),
      _KeywordRule('học sinh', 2),
      _KeywordRule('sinh viên', 2),
    ],
    AnnouncementCategory.cyberSafety: [
      _KeywordRule('bắt nạt mạng', 10),
      _KeywordRule('không gian mạng', 8),
      _KeywordRule('an ninh mạng', 8),
      _KeywordRule('lừa đảo', 7),
      _KeywordRule('tống tiền', 7),
      _KeywordRule('cắt ghép', 7),
      _KeywordRule('deepfake', 7),
      _KeywordRule('xâm hại', 7),
      _KeywordRule('dữ liệu cá nhân', 6),
      _KeywordRule('công nghệ cao', 5),
      _KeywordRule('mạng xã hội', 5),
      _KeywordRule('mạo danh', 5),
      _KeywordRule('trực tuyến', 4),
      _KeywordRule('tiktok', 4),
      _KeywordRule('facebook', 4),
      _KeywordRule('zalo', 4),
      _KeywordRule('bảo mật', 3),
    ],
    AnnouncementCategory.counselingSkills: [
      _KeywordRule('tâm lý học đường', 10),
      _KeywordRule('tư vấn tâm lý', 9),
      _KeywordRule('sức khỏe tâm thần', 8),
      _KeywordRule('trầm cảm', 7),
      _KeywordRule('ma túy', 7),
      _KeywordRule('thuốc lá điện tử', 7),
      _KeywordRule('bảo vệ trẻ em', 7),
      _KeywordRule('kỹ năng sống', 6),
      _KeywordRule('phòng ngừa', 5),
      _KeywordRule('phòng chống', 5),
      _KeywordRule('tâm lý', 4),
      _KeywordRule('tư vấn', 4),
      _KeywordRule('áp lực', 4),
      _KeywordRule('kỹ năng', 4),
      _KeywordRule('an toàn', 3),
      _KeywordRule('khẩn cấp', 3),
      _KeywordRule('tổn thương', 4),
      _KeywordRule('hỗ trợ', 2),
    ],
  };

  static const Map<AnnouncementCategory, _CategoryMeta> _categoryMeta = {
    AnnouncementCategory.schoolViolence: _CategoryMeta(
      badgeLabel: 'Bạo lực học đường',
      accentColor: Color(0xFFC62828),
      icon: Icons.shield_rounded,
      assetImagePath: 'assets/images/news_school_violence.jpg',
    ),
    AnnouncementCategory.cyberSafety: _CategoryMeta(
      badgeLabel: 'An toàn mạng',
      accentColor: Color(0xFF0B6EDB),
      icon: Icons.security_rounded,
      assetImagePath: 'assets/images/news_cyber_safety.jpg',
    ),
    AnnouncementCategory.counselingSkills: _CategoryMeta(
      badgeLabel: 'Tâm lý & Kỹ năng',
      accentColor: Color(0xFF1AA06A),
      icon: Icons.psychology_rounded,
      assetImagePath: 'assets/images/news_counseling_skills.jpg',
    ),
    AnnouncementCategory.school: _CategoryMeta(
      badgeLabel: 'Nhà trường UEL',
      accentColor: Color(0xFF0D4D8A),
      icon: Icons.school_rounded,
      assetImagePath: 'assets/images/news_uel_campus.jpg',
    ),
  };

  static String defaultAssetFor(AnnouncementCategory category) {
    return _categoryMeta[category]?.assetImagePath ??
        'assets/images/news_school_violence.jpg';
  }

  static List<AnnouncementItem> get cachedOrFallback =>
      _cachedItems ?? fallbackItems;

  /// Tải tin tức từ các nguồn RSS chính thống, lọc/chấm điểm theo từ khóa
  /// bạo lực học đường và bổ sung ảnh đại diện (`og:image`) nếu RSS thiếu ảnh.
  Future<List<AnnouncementItem>> fetchOfficialNews({
    bool forceRefresh = false,
  }) async {
    final now = DateTime.now();
    if (!forceRefresh &&
        _cachedItems != null &&
        _lastFetchedAt != null &&
        now.difference(_lastFetchedAt!) < _cacheTtl) {
      return _cachedItems!;
    }

    final ownsClient = this.client == null;
    final client = this.client ?? http.Client();
    try {
      final results = await Future.wait(
        _sources.map((src) => _fetchSingleSource(client, src)),
      );

      final rawArticles = results.expand((list) => list).toList();
      if (rawArticles.isEmpty) {
        return _cachedItems ?? fallbackItems;
      }

      // Loại trùng theo tiêu đề chuẩn hóa hoặc URL.
      final seenKeys = <String>{};
      final deduped = <AnnouncementItem>[];
      for (final item in rawArticles) {
        final key = item.title.toLowerCase().trim();
        final urlKey = (item.articleUrl ?? '').trim();
        if (seenKeys.contains(key) ||
            (urlKey.isNotEmpty && seenKeys.contains(urlKey))) {
          continue;
        }
        seenKeys.add(key);
        if (urlKey.isNotEmpty) seenKeys.add(urlKey);
        deduped.add(item);
      }

      // Cân bằng theo chuyên mục từ tất cả bài RSS trước khi cắt danh sách và lấy og:image.
      final balancedLive = _pickBalancedLiveArticles(deduped, perCategory: 8);
      final enriched = await _enrichMissingImages(client, balancedLive);

      // Gắn các thông báo chính thức của UEL + bài chuyên đề dự phòng (chỉ khi thiếu bài live).
      final combined = _mergeAndBalanceSections(enriched);

      _cachedItems = combined;
      _lastFetchedAt = now;
      return combined;
    } catch (_) {
      return _cachedItems ?? fallbackItems;
    } finally {
      if (ownsClient) {
        client.close();
      }
    }
  }

  /// Chọn tối đa [perCategory] bài live tốt nhất cho mỗi chuyên mục từ khóa
  /// để chuyên mục nào cũng có bài báo chính thống kèm ảnh thật.
  static List<AnnouncementItem> _pickBalancedLiveArticles(
    List<AnnouncementItem> deduped, {
    int perCategory = 8,
  }) {
    int cmpArticle(AnnouncementItem a, AnnouncementItem b) {
      final scoreCmp = b.relevanceScore.compareTo(a.relevanceScore);
      if (scoreCmp != 0) return scoreCmp;
      final aHasImg = (a.imageUrl?.isNotEmpty ?? false) ? 1 : 0;
      final bHasImg = (b.imageUrl?.isNotEmpty ?? false) ? 1 : 0;
      return bHasImg.compareTo(aHasImg);
    }

    final picked = <AnnouncementItem>[];
    final seenIds = <String>{};
    for (final cat in const [
      AnnouncementCategory.schoolViolence,
      AnnouncementCategory.cyberSafety,
      AnnouncementCategory.counselingSkills,
    ]) {
      final catItems = deduped.where((e) => e.category == cat).toList()
        ..sort(cmpArticle);
      for (final item in catItems.take(perCategory)) {
        if (seenIds.add(item.id)) {
          picked.add(item);
        }
      }
    }
    return picked;
  }

  /// Trộn bài live với thông báo Nhà trường UEL và chỉ bổ sung bài dự phòng
  /// khi một chuyên mục không đủ bài viết từ nguồn báo chính thống.
  static List<AnnouncementItem> _mergeAndBalanceSections(
    List<AnnouncementItem> liveArticles,
  ) {
    final result = <AnnouncementItem>[...liveArticles];

    // Luôn có các tin Nhà trường UEL (có sẵn ảnh asset).
    final schoolFallbacks = fallbackItems
        .where((e) => e.category == AnnouncementCategory.school)
        .toList();
    result.addAll(schoolFallbacks);

    // Chỉ bổ sung từ fallbackItems nếu chuyên mục có ít hơn 2 bài từ RSS.
    for (final cat in const [
      AnnouncementCategory.schoolViolence,
      AnnouncementCategory.cyberSafety,
      AnnouncementCategory.counselingSkills,
    ]) {
      final count = result.where((e) => e.category == cat).length;
      if (count < 2) {
        final extras = fallbackItems.where((e) => e.category == cat).take(2 - count);
        result.addAll(extras);
      }
    }

    // Ưu tiên bài báo live (có ảnh thật trên báo) trước bài dự phòng cục bộ.
    result.sort((a, b) {
      final aLive = !a.id.startsWith('ann_') ? 1 : 0;
      final bLive = !b.id.startsWith('ann_') ? 1 : 0;
      if (aLive != bLive) return bLive.compareTo(aLive);
      final aImg = (a.imageUrl?.isNotEmpty ?? false) ? 1 : 0;
      final bImg = (b.imageUrl?.isNotEmpty ?? false) ? 1 : 0;
      if (aImg != bImg) return bImg.compareTo(aImg);
      return b.relevanceScore.compareTo(a.relevanceScore);
    });
    return result;
  }

  Future<List<AnnouncementItem>> _enrichMissingImages(
    http.Client client,
    List<AnnouncementItem> items,
  ) async {
    final futures = <Future<AnnouncementItem>>[];
    var ogFetchCount = 0;
    for (final item in items) {
      final hasUrl = item.imageUrl != null && item.imageUrl!.isNotEmpty;
      if (!hasUrl &&
          item.articleUrl != null &&
          item.articleUrl!.isNotEmpty &&
          ogFetchCount < 24) {
        ogFetchCount++;
        futures.add(_attachOgImage(client, item));
      } else {
        futures.add(Future.value(item));
      }
    }
    return Future.wait(futures);
  }

  Future<AnnouncementItem> _attachOgImage(
    http.Client client,
    AnnouncementItem item,
  ) async {
    try {
      final response = await client
          .get(
            Uri.parse(item.articleUrl!),
            headers: const {
              'User-Agent':
                  'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/124.0.0.0 Mobile Safari/537.36',
              'Accept': 'text/html,application/xhtml+xml',
            },
          )
          .timeout(const Duration(milliseconds: 4000));
      if (response.statusCode != 200) return item;
      final html = utf8.decode(response.bodyBytes, allowMalformed: true);
      final ogUrl = extractOgImageFromHtml(html);
      if (ogUrl != null) {
        return item.copyWith(imageUrl: ogUrl);
      }
    } catch (_) {}
    return item;
  }

  /// Trích xuất URL ảnh đại diện (`og:image`, `twitter:image`, JSON-LD, thẻ ảnh chính) từ HTML bài báo.
  @visibleForTesting
  static String? extractOgImageFromHtml(String html) {
    final metaPatterns = [
      RegExp(
        r'''<meta[^>]+(?:property|name)\s*=\s*["'](?:og:image:secure_url|og:image:url|og:image|twitter:image:src|twitter:image)["'][^>]+content\s*=\s*["']([^"']+)["']''',
        caseSensitive: false,
      ),
      RegExp(
        r'''<meta[^>]+content\s*=\s*["']([^"']+)["'][^>]+(?:property|name)\s*=\s*["'](?:og:image:secure_url|og:image:url|og:image|twitter:image:src|twitter:image)["']''',
        caseSensitive: false,
      ),
      RegExp(
        r'''<meta[^>]+itemprop\s*=\s*["']image["'][^>]+content\s*=\s*["']([^"']+)["']''',
        caseSensitive: false,
      ),
      RegExp(
        r'''<link[^>]+rel\s*=\s*["']image_src["'][^>]+href\s*=\s*["']([^"']+)["']''',
        caseSensitive: false,
      ),
      RegExp(
        r'''"image"\s*:\s*(?:\{\s*"url"\s*:\s*|\[?\s*)["'](https?://[^"']+\.(?:jpg|jpeg|png|webp)[^"']*)["']''',
        caseSensitive: false,
      ),
    ];
    for (final p in metaPatterns) {
      final raw = p.firstMatch(html)?.group(1);
      final normalized = _normalizeImageUrl(raw ?? '');
      if (normalized != null) return normalized;
    }

    // Fallback: tìm ảnh trong phần bài viết nếu thiếu thẻ meta.
    final imgPattern = RegExp(
      r'''<img[^>]+(?:data-original|data-src|data-lazy-src|src)\s*=\s*["']([^"']+)["']''',
      caseSensitive: false,
    );
    for (final m in imgPattern.allMatches(html)) {
      final normalized = _normalizeImageUrl(m.group(1) ?? '');
      if (normalized == null) continue;
      final lower = normalized.toLowerCase();
      if (lower.contains('logo') ||
          lower.contains('favicon') ||
          lower.contains('avatar') ||
          lower.contains('icon')) {
        continue;
      }
      return normalized;
    }
    return null;
  }

  Future<List<AnnouncementItem>> _fetchSingleSource(
    http.Client client,
    _RssFeedSource source,
  ) async {
    try {
      final response = await client
          .get(
            Uri.parse(source.url),
            headers: const {
              'Accept': 'application/rss+xml, application/xml, text/xml',
              'User-Agent': 'Mozilla/5.0 (compatible; UEL-SVPS-Mobile/1.0)',
            },
          )
          .timeout(const Duration(seconds: 6));

      if (response.statusCode != 200) {
        return const [];
      }
      final xmlText = utf8.decode(response.bodyBytes, allowMalformed: true);
      return _parseRssItems(xmlText, source, limit: 15);
    } catch (_) {
      return const [];
    }
  }

  /// Phân tích RSS 2.0 XML thành danh sách [AnnouncementItem], phân loại & chấm điểm
  /// theo từ khóa liên quan đến bạo lực học đường.
  static List<AnnouncementItem> _parseRssItems(
    String xmlText,
    _RssFeedSource source, {
    int limit = 15,
  }) {
    final itemMatches = RegExp(
      r'<item\b[^>]*>([\s\S]*?)</item>',
      caseSensitive: false,
    ).allMatches(xmlText);

    final parsed = <AnnouncementItem>[];
    var index = 0;
    for (final match in itemMatches) {
      if (parsed.length >= limit) break;
      final block = match.group(1) ?? '';

      final rawTitle = _extractTagText(block, 'title');
      final rawLink = _extractTagText(block, 'link');
      final rawDesc = _extractTagText(block, 'description');
      final rawContent = _extractTagText(block, 'content:encoded');
      final rawPubDate = _extractTagText(block, 'pubDate');

      final title = _cleanText(rawTitle);
      final link = _cleanUrl(rawLink);
      if (title.isEmpty || link.isEmpty) continue;

      final imageUrl = _extractImageUrl(block, '$rawDesc\n$rawContent');
      final summary = _cleanText(rawDesc);
      final classified = classifyByKeywords(
        title: title,
        summary: summary,
        fallbackCategory: source.defaultCategory,
      );
      final meta = _categoryMeta[classified.category]!;

      parsed.add(
        AnnouncementItem(
          id: '${source.sourceName}_${classified.category.name}_$index',
          category: classified.category,
          badgeLabel: meta.badgeLabel,
          title: title,
          summary: summary.isNotEmpty ? summary : title,
          content: summary.isNotEmpty ? summary : title,
          publishedDate: _formatPubDate(rawPubDate),
          accentColor: meta.accentColor,
          icon: meta.icon,
          imageUrl: imageUrl,
          assetImagePath: meta.assetImagePath,
          articleUrl: link,
          sourceName: source.sourceName,
          relevanceScore: classified.score,
          matchedKeywords: classified.matchedKeywords,
        ),
      );
      index++;
    }
    return parsed;
  }

  /// Chấm điểm và phân nhóm bài viết theo từ khóa liên quan đến bạo lực học đường.
  @visibleForTesting
  static ({
    AnnouncementCategory category,
    int score,
    List<String> matchedKeywords,
  })
  classifyByKeywords({
    required String title,
    required String summary,
    AnnouncementCategory fallbackCategory = AnnouncementCategory.schoolViolence,
  }) {
    final lowerTitle = title.toLowerCase();
    final lowerSummary = summary.toLowerCase();

    var bestCategory = fallbackCategory;
    var bestScore = 0;
    var totalScore = 0;
    final matched = <String>[];

    for (final entry in _keywordRules.entries) {
      var catScore = 0;
      for (final rule in entry.value) {
        final kw = rule.keyword;
        final inTitle = lowerTitle.contains(kw);
        final inSummary = lowerSummary.contains(kw);
        if (inTitle || inSummary) {
          if (!matched.contains(kw)) matched.add(kw);
          // Tiêu đề khớp từ khóa được tính điểm gấp đôi phần mô tả.
          catScore += (inTitle ? rule.weight * 2 : 0) + (inSummary ? rule.weight : 0);
        }
      }
      totalScore += catScore;
      if (catScore > bestScore) {
        bestScore = catScore;
        bestCategory = entry.key;
      }
    }

    return (
      category: bestCategory,
      score: totalScore,
      matchedKeywords: matched,
    );
  }

  /// Hàm public hỗ trợ unit test kiểm tra parse RSS từ nguồn Chính phủ / Giáo dục.
  @visibleForTesting
  static List<AnnouncementItem> parseRssForTest(
    String xmlText, {
    AnnouncementCategory category = AnnouncementCategory.schoolViolence,
    String sourceName = 'baochinhphu.vn',
  }) {
    return _parseRssItems(
      xmlText,
      _RssFeedSource(
        url: 'https://baochinhphu.vn/giao-duc.rss',
        defaultCategory: category,
        sourceName: sourceName,
      ),
    );
  }

  static String _extractTagText(String block, String tag) {
    final match = RegExp(
      '<${RegExp.escape(tag)}\\b[^>]*>([\\s\\S]*?)</${RegExp.escape(tag)}>',
      caseSensitive: false,
    ).firstMatch(block);
    return match?.group(1) ?? '';
  }

  static String _unescapeHtmlForTagSearch(String raw) {
    return raw
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&amp;', '&');
  }

  static String? _extractImageUrl(String block, String rawDescription) {
    final decodedBlock = _unescapeHtmlForTagSearch(block);
    final decodedDesc = _unescapeHtmlForTagSearch(rawDescription);

    final attrPatterns = [
      RegExp(
        r'''<enclosure[^>]+url\s*=\s*["']([^"']+)["']''',
        caseSensitive: false,
      ),
      RegExp(
        r'''<media:content[^>]+url\s*=\s*["']([^"']+)["']''',
        caseSensitive: false,
      ),
      RegExp(
        r'''<media:thumbnail[^>]+url\s*=\s*["']([^"']+)["']''',
        caseSensitive: false,
      ),
      RegExp(
        r'''<itunes:image[^>]+href\s*=\s*["']([^"']+)["']''',
        caseSensitive: false,
      ),
      RegExp(
        r'''<img[^>]+(?:data-original|data-src|data-lazy-src|src)\s*=\s*["']([^"']+)["']''',
        caseSensitive: false,
      ),
    ];

    for (final haystack in [block, rawDescription, decodedBlock, decodedDesc]) {
      for (final pattern in attrPatterns) {
        final matches = pattern.allMatches(haystack);
        for (final m in matches) {
          final normalized = _normalizeImageUrl(m.group(1) ?? '');
          if (normalized != null) return normalized;
        }
      }
    }

    for (final tag in const ['thumb', 'image']) {
      final tagVal = _normalizeImageUrl(_extractTagText(block, tag));
      if (tagVal != null) return tagVal;
    }
    return null;
  }

  static String? _normalizeImageUrl(String raw) {
    var cleaned = _cleanUrl(raw);
    if (cleaned.isEmpty) return null;
    if (cleaned.startsWith('//')) {
      cleaned = 'https:$cleaned';
    }
    if (!cleaned.startsWith('http://') && !cleaned.startsWith('https://')) {
      return null;
    }
    final lower = cleaned.toLowerCase();
    if (lower.contains('1x1') ||
        lower.contains('spacer') ||
        lower.contains('blank.gif') ||
        lower.contains('pixel.gif')) {
      return null;
    }
    return cleaned;
  }

  static String _stripCdata(String input) {
    var out = input.trim();
    const startCdata = '<![CDATA[';
    const endCdata = ']]>';
    if (out.startsWith(startCdata)) {
      out = out.substring(startCdata.length);
    }
    if (out.endsWith(endCdata)) {
      out = out.substring(0, out.length - endCdata.length);
    }
    return out.trim();
  }

  static String _cleanUrl(String input) {
    return _stripCdata(input).replaceAll('&amp;', '&').trim();
  }

  static const Map<String, String> _namedHtmlEntities = {
    '&amp;': '&',
    '&quot;': '"',
    '&#39;': "'",
    '&apos;': "'",
    '&lt;': '<',
    '&gt;': '>',
    '&nbsp;': ' ',
    '&ndash;': '–',
    '&mdash;': '—',
    '&lsquo;': '‘',
    '&rsquo;': '’',
    '&ldquo;': '“',
    '&rdquo;': '”',
    '&hellip;': '…',
    '&aacute;': 'á',
    '&agrave;': 'à',
    '&acirc;': 'â',
    '&atilde;': 'ã',
    '&Aacute;': 'Á',
    '&Agrave;': 'À',
    '&Acirc;': 'Â',
    '&Atilde;': 'Ã',
    '&eacute;': 'é',
    '&egrave;': 'è',
    '&ecirc;': 'ê',
    '&Eacute;': 'É',
    '&Egrave;': 'È',
    '&Ecirc;': 'Ê',
    '&iacute;': 'í',
    '&igrave;': 'ì',
    '&Iacute;': 'Í',
    '&Igrave;': 'Ì',
    '&oacute;': 'ó',
    '&ograve;': 'ò',
    '&ocirc;': 'ô',
    '&otilde;': 'õ',
    '&Oacute;': 'Ó',
    '&Ograve;': 'Ò',
    '&Ocirc;': 'Ô',
    '&Otilde;': 'Õ',
    '&uacute;': 'ú',
    '&ugrave;': 'ù',
    '&Uacute;': 'Ú',
    '&Ugrave;': 'Ù',
    '&yacute;': 'ý',
    '&Yacute;': 'Ý',
  };

  static String _cleanText(String input) {
    var text = _stripCdata(input);
    text = text.replaceAll(RegExp(r'<[^>]*>'), ' ');
    for (final entry in _namedHtmlEntities.entries) {
      text = text.replaceAll(entry.key, entry.value);
    }
    text = text.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
      final code = int.tryParse(m.group(1) ?? '');
      return code != null ? String.fromCharCode(code) : m.group(0)!;
    });
    text = text.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
      final code = int.tryParse(m.group(1) ?? '', radix: 16);
      return code != null ? String.fromCharCode(code) : m.group(0)!;
    });
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _formatPubDate(String raw) {
    final cleaned = _stripCdata(raw);
    if (cleaned.isEmpty) return 'Mới cập nhật';

    final usMatch = RegExp(
      r'^(\d{1,2})/(\d{1,2})/(\d{4})',
    ).firstMatch(cleaned);
    if (usMatch != null) {
      final month = usMatch.group(1)!.padLeft(2, '0');
      final day = usMatch.group(2)!.padLeft(2, '0');
      final year = usMatch.group(3)!;
      return '$day/$month/$year';
    }

    final rfcMatch = RegExp(
      r'\b(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})\b',
    ).firstMatch(cleaned);
    if (rfcMatch != null) {
      final day = rfcMatch.group(1)!.padLeft(2, '0');
      final monthAbbr = rfcMatch.group(2)!.toLowerCase();
      final year = rfcMatch.group(3)!;
      const months = {
        'jan': '01',
        'feb': '02',
        'mar': '03',
        'apr': '04',
        'may': '05',
        'jun': '06',
        'jul': '07',
        'aug': '08',
        'sep': '09',
        'oct': '10',
        'nov': '11',
        'dec': '12',
      };
      final mm = months[monthAbbr];
      if (mm != null) return '$day/$mm/$year';
    }

    return cleaned.split(' ').first;
  }

  static String categoryLabel(AnnouncementCategory cat, {bool isEn = false}) {
    switch (cat) {
      case AnnouncementCategory.all:
        return isEn ? 'All' : 'Tất cả';
      case AnnouncementCategory.schoolViolence:
        return isEn ? 'School Violence Prevention' : 'Bạo lực học đường';
      case AnnouncementCategory.cyberSafety:
        return isEn ? 'Cyber Safety & Anti-Scam' : 'An toàn mạng & Lừa đảo';
      case AnnouncementCategory.counselingSkills:
        return isEn ? 'Psychology & Protection' : 'Tâm lý & Kỹ năng bảo vệ';
      case AnnouncementCategory.school:
        return isEn ? 'UEL Notices' : 'Nhà trường UEL';
    }
  }

  /// Danh sách chuyên đề dự phòng khi ngoại tuyến — đầy đủ ảnh minh họa cho từng nhóm từ khóa.
  static const List<AnnouncementItem> fallbackItems = [
    AnnouncementItem(
      id: 'ann_sv_1',
      category: AnnouncementCategory.schoolViolence,
      badgeLabel: 'Bạo lực học đường',
      title: 'Tăng cường công tác phòng ngừa bạo lực học đường tại cơ sở giáo dục',
      summary:
          'Thiết lập kênh tiếp nhận phản ánh khẩn cấp, bảo mật danh tính học sinh/sinh viên khi phát hiện dấu hiệu đe dọa hoặc hành hung.',
      content:
          'Bộ Giáo dục & Đào tạo phối hợp cùng các cơ sở giáo dục triển khai đường dây nóng, hộp thư phản ánh ẩn danh và quy trình can thiệp sớm nhằm ngăn chặn bạo lực học đường, xô xát và cô lập bạn học.',
      publishedDate: '12/12/2026',
      accentColor: Color(0xFFC62828),
      icon: Icons.shield_rounded,
      assetImagePath: 'assets/images/news_school_violence.jpg',
      articleUrl: 'https://baochinhphu.vn/giao-duc.htm',
      sourceName: 'baochinhphu.vn',
      occasionTag: 'Trọng tâm',
      relevanceScore: 20,
      matchedKeywords: ['bạo lực học đường', 'đe dọa', 'hành hung'],
    ),
    AnnouncementItem(
      id: 'ann_sv_2',
      category: AnnouncementCategory.schoolViolence,
      badgeLabel: 'Bạo lực học đường',
      title: 'Nhận diện sớm dấu hiệu bắt nạt, cô lập và quy trình bảo vệ người báo tin',
      summary:
          'Hướng dẫn sinh viên lưu giữ bằng chứng ghi âm, hình ảnh và kích hoạt hỗ trợ khẩn cấp khi gặp tình huống bị đe dọa.',
      content:
          'Khi phát hiện bạn học bị đe dọa hoặc có nguy cơ xảy ra đánh nhau, người chứng kiến cần giữ khoảng cách an toàn, thu thập chứng cứ hợp pháp và báo ngay cho đội phản ứng nhanh của nhà trường.',
      publishedDate: '10/12/2026',
      accentColor: Color(0xFFC62828),
      icon: Icons.shield_rounded,
      assetImagePath: 'assets/images/news_school_violence.jpg',
      articleUrl: 'https://vnexpress.net/giao-duc',
      sourceName: 'vnexpress.net',
      relevanceScore: 16,
      matchedKeywords: ['bắt nạt', 'cô lập', 'đe dọa', 'đánh nhau'],
    ),
    AnnouncementItem(
      id: 'ann_cs_1',
      category: AnnouncementCategory.cyberSafety,
      badgeLabel: 'An toàn mạng',
      title: 'Cảnh giác bắt nạt trên không gian mạng, cắt ghép ảnh AI và tống tiền sinh viên',
      summary:
          'Khuyến cáo sinh viên không chuyển tiền theo yêu cầu đe dọa trực tuyến và lưu lại toàn bộ tin nhắn, tài khoản đối tượng.',
      content:
          'Lực lượng an ninh mạng cảnh báo thủ đoạn sử dụng mạng xã hội mạo danh, cắt ghép hình ảnh nhạy cảm để đe dọa, tống tiền sinh viên. Cần bật bảo mật 2 lớp và trình báo ngay cho cơ quan chức năng hoặc nhà trường.',
      publishedDate: '11/12/2026',
      accentColor: Color(0xFF0B6EDB),
      icon: Icons.security_rounded,
      assetImagePath: 'assets/images/news_cyber_safety.jpg',
      articleUrl: 'https://vnexpress.net/phap-luat',
      sourceName: 'vnexpress.net',
      relevanceScore: 18,
      matchedKeywords: ['không gian mạng', 'cắt ghép', 'tống tiền', 'an ninh mạng'],
    ),
    AnnouncementItem(
      id: 'ann_cs_2',
      category: AnnouncementCategory.cyberSafety,
      badgeLabel: 'An toàn mạng',
      title: 'Phòng chống lừa đảo trực tuyến nhắm vào tân sinh viên qua mạng xã hội',
      summary:
          'Nhận diện các chiêu trò giả danh cán bộ, tin nhắn mạo danh học bổng và cách bảo vệ dữ liệu cá nhân.',
      content:
          'Sinh viên cần kiểm chứng thông tin qua cổng chính thức của trường trước khi cung cấp giấy tờ tùy thân, mã OTP hoặc thực hiện giao dịch chuyển khoản.',
      publishedDate: '09/12/2026',
      accentColor: Color(0xFF0B6EDB),
      icon: Icons.security_rounded,
      assetImagePath: 'assets/images/news_cyber_safety.jpg',
      articleUrl: 'https://baochinhphu.vn/xa-hoi.htm',
      sourceName: 'baochinhphu.vn',
      relevanceScore: 14,
      matchedKeywords: ['lừa đảo', 'mạng xã hội', 'dữ liệu cá nhân'],
    ),
    AnnouncementItem(
      id: 'ann_ck_1',
      category: AnnouncementCategory.counselingSkills,
      badgeLabel: 'Tâm lý & Kỹ năng',
      title: 'Chăm sóc sức khỏe tâm thần và tư vấn tâm lý học đường cho sinh viên chịu áp lực',
      summary:
          'Nhận biết dấu hiệu trầm cảm, tổn thương tâm lý sau xung đột và cách tiếp cận chuyên gia tư vấn an toàn.',
      content:
          'Áp lực học tập và mâu thuẫn bạn bè kéo dài dễ dẫn tới tổn thương tâm lý. Chủ động chia sẻ với Phòng Tư vấn tâm lý giúp sinh viên được lắng nghe và tháo gỡ kịp thời.',
      publishedDate: '08/12/2026',
      accentColor: Color(0xFF1AA06A),
      icon: Icons.psychology_rounded,
      assetImagePath: 'assets/images/news_counseling_skills.jpg',
      articleUrl: 'https://tuoitre.vn/giao-duc.htm',
      sourceName: 'tuoitre.vn',
      relevanceScore: 15,
      matchedKeywords: ['tâm lý học đường', 'tư vấn tâm lý', 'trầm cảm'],
    ),
    AnnouncementItem(
      id: 'ann_ck_2',
      category: AnnouncementCategory.counselingSkills,
      badgeLabel: 'Tâm lý & Kỹ năng',
      title: 'Kỹ năng thoát hiểm, phòng ngừa tệ nạn và sử dụng nút SOS khẩn cấp trong khuôn viên',
      summary:
          'Quy trình 3 bước kích hoạt SOS, gửi định vị GPS và kết nối bảo vệ nhà trường trong 5 phút đầu.',
      content:
          'Khi gặp tình huống đe dọa an toàn cá nhân, sinh viên bấm nút SOS hoặc lắc máy để hệ thống tự động phát tín hiệu cảnh báo kèm tọa độ GPS cho bộ phận an ninh.',
      publishedDate: '06/12/2026',
      accentColor: Color(0xFF1AA06A),
      icon: Icons.psychology_rounded,
      assetImagePath: 'assets/images/news_counseling_skills.jpg',
      articleUrl: 'https://thanhnien.vn/giao-duc.htm',
      sourceName: 'thanhnien.vn',
      relevanceScore: 12,
      matchedKeywords: ['kỹ năng', 'phòng ngừa', 'an toàn', 'khẩn cấp'],
    ),
    AnnouncementItem(
      id: 'ann_uel_1',
      category: AnnouncementCategory.school,
      badgeLabel: 'Nhà trường UEL',
      title: 'Lịch trực Phòng Tư vấn tâm lý & Hỗ trợ sinh viên UEL (Học kỳ I)',
      summary:
          'Mở cửa từ 07:30 - 17:00 (Thứ 2 - Thứ 7) tại Tòa A và hỗ trợ nhắn tin ẩn danh trực tuyến 24/7.',
      content:
          'Sinh viên ĐH Kinh tế - Luật (UEL) gặp áp lực tâm lý, xung đột bạn bè hoặc bị đe dọa có thể đặt lịch gặp trực tiếp tại Phòng Tư vấn (P.A104) hoặc sử dụng tính năng "Tư vấn tâm lý" ngay trên ứng dụng với mã ẩn danh ANON-XXXX.',
      publishedDate: '10/12/2026',
      accentColor: Color(0xFF0D4D8A),
      icon: Icons.school_rounded,
      assetImagePath: 'assets/images/news_uel_campus.jpg',
      articleUrl: 'https://www.uel.edu.vn/',
      sourceName: 'uel.edu.vn',
      relevanceScore: 11,
      matchedKeywords: ['tâm lý', 'tư vấn', 'đe dọa'],
    ),
    AnnouncementItem(
      id: 'ann_uel_2',
      category: AnnouncementCategory.school,
      badgeLabel: 'Nhà trường UEL',
      title: 'Cổng thông tin Phòng Công tác Sinh viên & An ninh Khuôn viên UEL',
      summary:
          'Liên hệ trực ban bảo vệ UEL 24/7 và hướng dẫn sinh viên di chuyển an toàn tại Khu phố 3, Linh Xuân.',
      content:
          'Đội bảo vệ ĐH Kinh tế - Luật (669 Quốc lộ 1A, P. Linh Xuân, TP. Thủ Đức) trực 24/24 hỗ trợ tiếp nhận phản ánh và điều phối xử lý sự cố an toàn trong khuôn viên trường.',
      publishedDate: '05/12/2026',
      accentColor: Color(0xFF0D4D8A),
      icon: Icons.school_rounded,
      assetImagePath: 'assets/images/news_uel_campus.jpg',
      articleUrl: 'https://www.uel.edu.vn/',
      sourceName: 'uel.edu.vn',
      relevanceScore: 9,
      matchedKeywords: ['an toàn', 'sinh viên'],
    ),
  ];
}
