import 'package:flutter_application_mobile/features/dashboard/data/news_feed_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('NewsFeedService.parseRssForTest extracts title, link, image and formatted date', () {
    const sampleRss = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0">
  <channel>
    <item>
      <title><![CDATA[Phòng ngừa bạo lực học đường tại trường THPT]]></title>
      <description><![CDATA[(Chinhphu.vn) - Nâng cao an toàn và hỗ trợ học sinh &amp; sinh viên.]]></description>
      <link><![CDATA[https://baochinhphu.vn/phong-ngua-bao-luc-102.htm]]></link>
      <enclosure url="https://bcp.cdnchinhphu.vn/sample.jpg" length="0" type="image/jpeg" />
      <pubDate>12/12/2026 5:11:00 PM</pubDate>
    </item>
  </channel>
</rss>
''';

    final items = NewsFeedService.parseRssForTest(sampleRss);
    expect(items, hasLength(1));
    expect(items.first.title, 'Phòng ngừa bạo lực học đường tại trường THPT');
    expect(
      items.first.summary,
      '(Chinhphu.vn) - Nâng cao an toàn và hỗ trợ học sinh & sinh viên.',
    );
    expect(items.first.articleUrl, 'https://baochinhphu.vn/phong-ngua-bao-luc-102.htm');
    expect(items.first.imageUrl, 'https://bcp.cdnchinhphu.vn/sample.jpg');
    expect(items.first.publishedDate, '12/12/2026');
    expect(items.first.category, AnnouncementCategory.schoolViolence);
    expect(items.first.relevanceScore, greaterThan(0));
  });

  test('NewsFeedService extracts HTML-escaped and data-src images plus og:image', () {
    const escapedRss = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0">
  <channel>
    <item>
      <title>Cảnh giác lừa đảo trên mạng xã hội</title>
      <description>&lt;a href="https://vnexpress.net/a.html"&gt;&lt;img data-src="//i1-vnexpress.vnecdn.net/thumb.jpg" /&gt;&lt;/a&gt; Thủ đoạn mới.</description>
      <link>https://vnexpress.net/a.html</link>
      <pubDate>Sat, 12 Dec 2026 10:00:00 +0700</pubDate>
    </item>
  </channel>
</rss>
''';

    final items = NewsFeedService.parseRssForTest(escapedRss);
    expect(items, hasLength(1));
    expect(items.first.imageUrl, 'https://i1-vnexpress.vnecdn.net/thumb.jpg');
    expect(items.first.category, AnnouncementCategory.cyberSafety);

    const html = '''
<html><head>
<meta property="og:image" content="https://cdn.example.com/cover.jpg" />
</head></html>
''';
    expect(
      NewsFeedService.extractOgImageFromHtml(html),
      'https://cdn.example.com/cover.jpg',
    );
  });

  test('NewsFeedService.classifyByKeywords ranks school violence and counseling topics', () {
    final sv = NewsFeedService.classifyByKeywords(
      title: 'Xử lý vụ đánh bạn và bạo lực học đường',
      summary: 'Nhà trường kỷ luật và bảo vệ học sinh bị bắt nạt.',
    );
    expect(sv.category, AnnouncementCategory.schoolViolence);
    expect(sv.score, greaterThan(20));

    final cs = NewsFeedService.classifyByKeywords(
      title: 'Tư vấn tâm lý học đường giảm áp lực trầm cảm',
      summary: 'Kỹ năng bảo vệ sức khỏe tâm thần cho sinh viên.',
    );
    expect(cs.category, AnnouncementCategory.counselingSkills);
    expect(cs.score, greaterThan(15));
  });

  test('NewsFeedService decodes named Vietnamese HTML entities and fallback article images', () {
    const entityRss = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0">
  <channel>
    <item>
      <title><![CDATA[Bộ GD-ĐT xử l&yacute; bạo lực học đường c&aacute;c trường]]></title>
      <description><![CDATA[Học sinh v&agrave; sinh vi&ecirc;n cần bảo vệ an to&agrave;n.]]></description>
      <link>https://thanhnien.vn/bai-bao-1.htm</link>
      <pubDate>Tue, 15 Dec 2026 20:00:00 +0700</pubDate>
    </item>
  </channel>
</rss>
''';
    final items = NewsFeedService.parseRssForTest(entityRss, sourceName: 'thanhnien.vn');
    expect(items, hasLength(1));
    expect(items.first.title, 'Bộ GD-ĐT xử lý bạo lực học đường các trường');
    expect(items.first.summary, 'Học sinh và sinh viên cần bảo vệ an toàn.');

    const articleHtml = '''
<html><body>
  <img src="https://cdn.example.com/site-logo.png" />
  <article><img data-src="https://cdn.example.com/photos/news-hero.jpg" /></article>
</body></html>
''';
    expect(
      NewsFeedService.extractOgImageFromHtml(articleHtml),
      'https://cdn.example.com/photos/news-hero.jpg',
    );
  });
}
