import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../core/constants/api_endpoints.dart';

/// Chuyên mục tin tức an toàn & phòng chống bạo lực học đường (đồng bộ với Mobile).
enum PortalNewsCategory {
  all,
  schoolViolence,
  cyberSafety,
  counselingSkills,
  school,
}

class PortalNewsItem {
  const PortalNewsItem({
    required this.id,
    required this.category,
    required this.badgeVi,
    required this.badgeEn,
    required this.titleVi,
    required this.titleEn,
    required this.summaryVi,
    required this.summaryEn,
    required this.contentVi,
    required this.contentEn,
    required this.publishedDate,
    required this.sourceName,
    required this.accentColor,
    required this.icon,
    this.imageUrl = '',
    this.assetImagePath = '',
    this.articleUrl = '',
    this.author = '',
  });

  final String id;
  final PortalNewsCategory category;
  final String badgeVi;
  final String badgeEn;
  final String titleVi;
  final String titleEn;
  final String summaryVi;
  final String summaryEn;
  final String contentVi;
  final String contentEn;
  final String publishedDate;
  final String sourceName;
  final Color accentColor;
  final IconData icon;
  final String imageUrl;
  final String assetImagePath;
  final String articleUrl;
  final String author;

  String badge(bool isVi) => isVi ? badgeVi : badgeEn;
  String title(bool isVi) => isVi ? titleVi : titleEn;
  String summary(bool isVi) => isVi ? summaryVi : summaryEn;
  String content(bool isVi) => isVi ? contentVi : contentEn;
  String get effectiveAsset =>
      assetImagePath.isNotEmpty
          ? assetImagePath
          : PortalNewsRepository.defaultAssetFor(category);
  String effectiveAuthor(bool isVi) =>
      author.trim().isNotEmpty ? author.trim() : sourceName;
}

class HeroSlideData {
  const HeroSlideData({
    required this.sourceTag,
    required this.timeLabelVi,
    required this.timeLabelEn,
    required this.titleVi,
    required this.titleEn,
    required this.subtitleVi,
    required this.subtitleEn,
    required this.primaryCtaVi,
    required this.primaryCtaEn,
    required this.accentColor,
    required this.actionKey,
  });

  final String sourceTag;
  final String timeLabelVi;
  final String timeLabelEn;
  final String titleVi;
  final String titleEn;
  final String subtitleVi;
  final String subtitleEn;
  final String primaryCtaVi;
  final String primaryCtaEn;
  final Color accentColor;
  final String actionKey;
}

class PortalNewsRepository {
  PortalNewsRepository._();

  static List<PortalNewsItem>? _cachedLiveItems;
  static String? lastFetchError;

  static List<PortalNewsItem> get cachedOrFallback =>
      _cachedLiveItems ?? items;

  static String defaultAssetFor(PortalNewsCategory category) {
    return switch (category) {
      PortalNewsCategory.cyberSafety => 'assets/images/news_cyber_safety.jpg',
      PortalNewsCategory.counselingSkills =>
        'assets/images/news_counseling_skills.jpg',
      PortalNewsCategory.school => 'assets/images/news_uel_campus.jpg',
      _ => 'assets/images/news_school_violence.jpg',
    };
  }

  /// Tải tin tức chính thống qua Django RSS proxy (`/api/cases/news/`) để tránh CORS trên Web,
  /// ghép cùng thông báo nội bộ UEL và fallback an toàn khi chưa có mạng.
  static Future<List<PortalNewsItem>> fetchLiveNews({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _cachedLiveItems != null) {
      return _cachedLiveItems!;
    }
    try {
      final uri = Uri.parse('${ApiEndpoints.baseUrl}/api/cases/news/')
          .replace(queryParameters: forceRefresh ? {'refresh': '1'} : null);
      final response = await http.get(uri).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        lastFetchError = 'HTTP ${response.statusCode} (${ApiEndpoints.baseUrl}/api/cases/news/)';
        return items;
      }
      final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final rawList = (data['items'] as List<dynamic>?) ?? const [];
      if (rawList.isEmpty) {
        lastFetchError = 'API trả về danh sách trống (${ApiEndpoints.baseUrl}/api/cases/news/)';
        return items;
      }
      lastFetchError = null;

      final liveItems = rawList.whereType<Map<String, dynamic>>().map((raw) {
        final catStr = (raw['category'] ?? '').toString();
        final cat = switch (catStr) {
          'cyberSafety' => PortalNewsCategory.cyberSafety,
          'counselingSkills' => PortalNewsCategory.counselingSkills,
          'school' => PortalNewsCategory.school,
          _ => PortalNewsCategory.schoolViolence,
        };
        final (badgeVi, badgeEn, color, icon) = switch (cat) {
          PortalNewsCategory.cyberSafety => (
              'An toàn mạng',
              'Cyber Safety',
              const Color(0xFF1565C0),
              Icons.security_rounded,
            ),
          PortalNewsCategory.counselingSkills => (
              'Tâm lý & Kỹ năng',
              'Mental Health',
              const Color(0xFF0D9488),
              Icons.psychology_rounded,
            ),
          PortalNewsCategory.school => (
              'Thông báo UEL',
              'UEL Notice',
              const Color(0xFFD97706),
              Icons.campaign_rounded,
            ),
          _ => (
              'Bạo lực học đường',
              'Campus Safety',
              const Color(0xFFD32F2F),
              Icons.shield_rounded,
            ),
        };
        final title = (raw['title'] ?? '').toString();
        final summary = (raw['summary'] ?? '').toString();
        final rawImageUrl = (raw['image_url'] ?? '').toString().trim();
        final proxiedImageUrl = rawImageUrl.isEmpty
            ? ''
            : '${ApiEndpoints.baseUrl}/api/cases/news/image/?url=${Uri.encodeComponent(rawImageUrl)}';
        final sourceName = (raw['source_name'] ?? 'Báo chính thống').toString();
        final author = (raw['author'] ?? '').toString().trim();
        return PortalNewsItem(
          id: (raw['id'] ?? title).toString(),
          category: cat,
          badgeVi: badgeVi,
          badgeEn: badgeEn,
          titleVi: title,
          titleEn: title,
          summaryVi: summary,
          summaryEn: summary,
          contentVi: summary,
          contentEn: summary,
          publishedDate: (raw['published_date'] ?? 'Hôm nay').toString(),
          sourceName: sourceName,
          author: author.isEmpty ? 'Ban Biên tập $sourceName' : author,
          accentColor: color,
          icon: icon,
          imageUrl: proxiedImageUrl,
          assetImagePath: defaultAssetFor(cat),
          articleUrl: (raw['article_url'] ?? '').toString(),
        );
      }).toList();

      // Ưu tiên 100% bài báo thật theo từ khóa từ Báo Mới (/api/cases/news/),
      // chỉ bổ sung bài dự phòng nếu 1 chủ đề có ít hơn 3 bài.
      final merged = <PortalNewsItem>[...liveItems];
      for (final cat in const [
        PortalNewsCategory.schoolViolence,
        PortalNewsCategory.cyberSafety,
        PortalNewsCategory.counselingSkills,
      ]) {
        final existingCount = merged.where((e) => e.category == cat).length;
        if (existingCount < 3) {
          final fallbacks = items
              .where((e) => e.category == cat)
              .take(3 - existingCount);
          merged.addAll(fallbacks);
        }
      }
      _cachedLiveItems = merged;
      return merged;
    } catch (e) {
      lastFetchError = '$e';
      return items;
    }
  }

  /// Tìm kiếm bài báo trực tiếp từ Báo Mới theo từ khóa người dùng nhập (`/api/cases/news/?q=...`).
  static Future<List<PortalNewsItem>> searchLiveNews(String keyword) async {
    final trimmed = keyword.trim();
    if (trimmed.isEmpty) return cachedOrFallback;
    try {
      final uri = Uri.parse('${ApiEndpoints.baseUrl}/api/cases/news/')
          .replace(queryParameters: {'q': trimmed});
      final response = await http.get(uri).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return const [];
      final data =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final rawList = (data['items'] as List<dynamic>?) ?? const [];
      return rawList.whereType<Map<String, dynamic>>().map((raw) {
        final title = (raw['title'] ?? '').toString();
        final summary = (raw['summary'] ?? '').toString();
        final rawImageUrl = (raw['image_url'] ?? '').toString().trim();
        final proxiedImageUrl = rawImageUrl.isEmpty
            ? ''
            : '${ApiEndpoints.baseUrl}/api/cases/news/image/?url=${Uri.encodeComponent(rawImageUrl)}';
        final sourceName = (raw['source_name'] ?? 'Báo Mới').toString();
        final author = (raw['author'] ?? '').toString().trim();
        return PortalNewsItem(
          id: (raw['id'] ?? title).toString(),
          category: PortalNewsCategory.schoolViolence,
          badgeVi: 'Kết quả: $trimmed',
          badgeEn: 'Search: $trimmed',
          titleVi: title,
          titleEn: title,
          summaryVi: summary,
          summaryEn: summary,
          contentVi: summary,
          contentEn: summary,
          publishedDate: (raw['published_date'] ?? 'Hôm nay').toString(),
          sourceName: sourceName,
          author: author.isEmpty ? sourceName : author,
          accentColor: const Color(0xFF145ECC),
          icon: Icons.search_rounded,
          imageUrl: proxiedImageUrl,
          assetImagePath: defaultAssetFor(PortalNewsCategory.schoolViolence),
          articleUrl: (raw['article_url'] ?? '').toString(),
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  static String categoryLabel(PortalNewsCategory cat, {required bool isVi}) {
    return switch (cat) {
      PortalNewsCategory.all => isVi ? 'Tất cả' : 'All',
      PortalNewsCategory.schoolViolence =>
        isVi ? 'Bạo lực học đường' : 'Campus Violence',
      PortalNewsCategory.cyberSafety =>
        isVi ? 'An toàn mạng' : 'Cyber Safety',
      PortalNewsCategory.counselingSkills =>
        isVi ? 'Tâm lý học đường' : 'Mental Health',
      PortalNewsCategory.school =>
        isVi ? 'Thông báo UEL' : 'UEL Notices',
    };
  }

  static const List<HeroSlideData> heroSlides = [
    HeroSlideData(
      sourceTag: 'SVPS UEL',
      timeLabelVi: 'Cổng tiếp nhận 24/7',
      timeLabelEn: '24/7 Safety Portal',
      titleVi:
          'Cổng Tiếp nhận Phản ánh & Bảo vệ An toàn Học đường Trường ĐH Kinh tế - Luật',
      titleEn:
          'Campus Safety Reporting & Student Support Portal — UEL',
      subtitleVi:
          'Kết nối trực tiếp sinh viên với Cố vấn học tập, Chuyên viên Tâm lý và Phòng CTSV theo quy trình phân tuyến thông minh 3 cấp.',
      subtitleEn:
          'Connecting students directly with Advisors, Counselors, and Student Affairs through 3-tier AI-assisted routing.',
      primaryCtaVi: 'Gửi phản ánh ẩn danh',
      primaryCtaEn: 'Submit Anonymous Report',
      accentColor: Color(0xFF033877),
      actionKey: 'report',
    ),
    HeroSlideData(
      sourceTag: 'SOS KHẨN CẤP',
      timeLabelVi: 'Phản hồi < 15 phút',
      timeLabelEn: 'Response < 15 mins',
      titleVi:
          'Kích hoạt tín hiệu SOS khẩn cấp không cần đăng nhập — Định vị & điều phối tức thì',
      titleEn:
          'One-Click Emergency SOS Without Login — Instant Dispatch & Location Support',
      subtitleVi:
          'Tín hiệu SOS được đẩy thẳng đến Tổ phản ứng nhanh tuyến 3 (Phòng CTSV, Chuyên viên Tâm lý và Ban Giám hiệu) ngay lập tức.',
      subtitleEn:
          'SOS beacons route straight to Tier 3 Rapid Response Team without intermediate delay.',
      primaryCtaVi: 'Mở SOS khẩn cấp',
      primaryCtaEn: 'Open Emergency SOS',
      accentColor: Color(0xFFB71C1C),
      actionKey: 'sos',
    ),
    HeroSlideData(
      sourceTag: 'BẢO MẬT ANON',
      timeLabelVi: 'Ẩn danh tuyệt đối',
      timeLabelEn: 'Full Anonymity',
      titleVi:
          'Theo dõi tiến độ hồ sơ & trao đổi 1-1 với chuyên viên bằng mã ANON riêng tư',
      titleEn:
          'Track Case Progress & Chat 1-on-1 Privately Using Your ANON Code',
      subtitleVi:
          'Danh tính người phản ánh ẩn danh được bảo vệ hoàn toàn trên hệ thống, vẫn nhận cập nhật tiến độ và giải pháp từ cán bộ.',
      subtitleEn:
          'Reporter identity stays strictly hidden while keeping two-way status updates and support.',
      primaryCtaVi: 'Tra cứu mã ANON',
      primaryCtaEn: 'Track ANON Code',
      accentColor: Color(0xFF0B4D9D),
      actionKey: 'track',
    ),
  ];

  static const List<PortalNewsItem> items = [
    PortalNewsItem(
      id: 'news-1',
      category: PortalNewsCategory.cyberSafety,
      badgeVi: 'An toàn mạng',
      badgeEn: 'Cyber Safety',
      titleVi:
          'Hướng dẫn nhận diện bắt nạt qua mạng (Cyberbullying) và lưu chứng cứ đúng quy chuẩn',
      titleEn:
          'How to Identify Cyberbullying Early and Preserve Digital Evidence Safely',
      summaryVi:
          'Lưu ảnh chụp màn hình rõ ngày giờ, đường dẫn gốc và gửi qua mục Phản ánh ẩn danh để Chuyên viên tuyến 2 hỗ trợ.',
      summaryEn:
          'Capture timestamped screenshots, keep original links, and submit anonymously for Tier 2 counselor review.',
      contentVi:
          'Khi phát hiện hành vi quấy rối, bôi nhọ hoặc đe dọa trên mạng xã hội:\n\n'
          '1. Không xóa đoạn hội thoại hoặc bài đăng gốc; chụp ảnh màn hình thể hiện rõ tài khoản gửi, nội dung và mốc thời gian.\n'
          '2. Sao chép liên kết bài viết/nhóm chat nếu có.\n'
          '3. Gửi báo cáo qua Cổng SVPS (có thể bật chế độ Ẩn danh để nhận mã ANON-xxxx). Mọi ca bắt nạt mạng được chuyển thẳng tới Chuyên viên Tâm lý Tuyến 2 để bảo vệ tinh thần và hướng dẫn xử lý.',
      contentEn:
          'When experiencing online harassment or threats:\n\n'
          '1. Preserve original messages and capture timestamped screenshots.\n'
          '2. Save the source URLs or group chat identifiers.\n'
          '3. Submit via SVPS Portal (Anonymous mode available with an ANON-xxxx tracking code). Cyberbullying cases route directly to Tier 2 Counselors.',
      publishedDate: '15/12/2026',
      sourceName: 'Phòng CTSV · UEL',
      accentColor: Color(0xFF1565C0),
      icon: Icons.security_rounded,
    ),
    PortalNewsItem(
      id: 'news-2',
      category: PortalNewsCategory.counselingSkills,
      badgeVi: 'Tâm lý học đường',
      badgeEn: 'Mental Health',
      titleVi:
          'Lịch trực Chuyên viên tâm lý học kỳ mới & quy trình trao đổi bảo mật 1-1',
      titleEn:
          'Counselor Duty Schedule & Confidential 1-on-1 Support Procedure',
      summaryVi:
          'Sinh viên gặp căng thẳng, lo âu hoặc bị cô lập có thể gửi yêu cầu tư vấn trực tuyến hoặc đặt lịch gặp trực tiếp tại Phòng A.104.',
      summaryEn:
          'Students experiencing stress, anxiety, or social isolation can request confidential chat or in-person counseling at Room A.104.',
      contentVi:
          'Tổ Tư vấn Tâm lý Học đường làm việc từ Thứ 2 đến Thứ 7 (08:00 – 20:00).\n\n'
          '• Hỗ trợ trực tuyến qua phòng chat bảo mật gắn theo từng hồ sơ vụ việc.\n'
          '• Hỗ trợ trực tiếp tại Phòng Tham vấn Tâm lý (Khu A, cơ sở chính).\n'
          '• Toàn bộ nội dung trao đổi được bảo mật nghiêm ngặt, chỉ chuyên viên phụ trách ca được quyền tiếp cận.',
      contentEn:
          'The Campus Counseling Team operates Monday–Saturday (08:00 – 20:00).\n\n'
          '• Online confidential 1-on-1 chat attached per case.\n'
          '• In-person sessions at Counseling Room (Building A).\n'
          '• Strict privacy enforced: only the assigned counselor can access case messages.',
      publishedDate: '14/12/2026',
      sourceName: 'Tổ Tư vấn Tâm lý',
      accentColor: Color(0xFF0D9488),
      icon: Icons.psychology_rounded,
    ),
    PortalNewsItem(
      id: 'news-3',
      category: PortalNewsCategory.schoolViolence,
      badgeVi: 'Bạo lực học đường',
      badgeEn: 'Campus Safety',
      titleVi:
          'Quy tắc phân tuyến xử lý 3 cấp & cam kết thời hạn phản hồi SOS trong 15 phút',
      titleEn:
          '3-Tier Case Routing Policy & 15-Minute Emergency SOS SLA',
      summaryVi:
          'Tìm hiểu cách AI chấm điểm RiskScore giúp đưa vụ việc đúng người có chuyên môn: Giảng viên (Tuyến 1), Tâm lý/CTSV (Tuyến 2), Phản ứng nhanh (Tuyến 3).',
      summaryEn:
          'Learn how RiskScore routing directs cases to the right responders across Tier 1 Faculty, Tier 2 Counselor/Student Affairs, and Tier 3 Rapid Response.',
      contentVi:
          'Hệ thống SVPS áp dụng cơ chế điều phối tự động theo mức độ nghiêm trọng:\n\n'
          '• Tuyến 1 (Giảng viên / Cố vấn): Các vụ việc mức Thấp – Trung bình (< 0.65) và không ẩn danh.\n'
          '• Tuyến 2 (Chuyên viên Tâm lý / Phòng CTSV): Các ca mức Cao (0.65 – 0.80), bắt nạt mạng, hoặc toàn bộ hồ sơ ẩn danh.\n'
          '• Tuyến 3 (Tổ phản ứng nhanh): Mức Khẩn cấp (>= 0.80) và tín hiệu SOS. Nếu quá 15 phút chưa tiếp nhận, hệ thống tự động cảnh báo lên Ban Giám hiệu.',
      contentEn:
          'SVPS uses a 3-tier automated dispatch framework:\n\n'
          '• Tier 1 (Faculty/Advisor): Low–Medium non-anonymous cases (< 0.65).\n'
          '• Tier 2 (Counselor/Student Affairs): High-risk (0.65–0.80), cyberbullying, and anonymous reports.\n'
          '• Tier 3 (Rapid Response): Critical (>= 0.80) and SOS beacons with a strict 15-minute SLA escalation.',
      publishedDate: '12/12/2026',
      sourceName: 'Ban Điều phối SVPS',
      accentColor: Color(0xFFD32F2F),
      icon: Icons.shield_rounded,
    ),
    PortalNewsItem(
      id: 'news-4',
      category: PortalNewsCategory.school,
      badgeVi: 'Thông báo UEL',
      badgeEn: 'UEL Notice',
      titleVi:
          'Công bố danh sách Điểm an toàn (Safe Zones) & Đường dây nóng hỗ trợ sinh viên ngoài giờ',
      titleEn:
          'Campus Safe Zones & After-Hours Student Support Hotlines',
      summaryVi:
          'Các điểm hỗ trợ trực tiếp gồm Phòng CTSV A.104, Trạm Y tế Tòa B, Chốt Bảo vệ Cổng chính và Ban Quản lý Ký túc xá.',
      summaryEn:
          'Direct physical assistance points include Student Affairs A.104, Medical Station Building B, Main Gate Security, and Dormitory Management.',
      contentVi:
          'Trong trường hợp cần hỗ trợ khẩn cấp tại khuôn viên trường, sinh viên có thể di chuyển ngay tới các Điểm an toàn (Safe Zones) gần nhất:\n\n'
          '1. Phòng Công tác Sinh viên — Phòng A.104 (giờ hành chính).\n'
          '2. Chốt An ninh Cổng chính & Khu B — Trực 24/7.\n'
          '3. Trạm Y tế Trường — Tầng trệt Tòa B.\n'
          '4. Tổng đài hỗ trợ khẩn cấp: (028) 3724 4555.',
      contentEn:
          'For immediate physical safety on campus, move to the nearest Safe Zone:\n\n'
          '1. Student Affairs Office — Room A.104 (office hours).\n'
          '2. Main Gate & Zone B Security — 24/7.\n'
          '3. Campus Medical Station — Ground Floor, Building B.\n'
          '4. 24/7 Hotline: (028) 3724 4555.',
      publishedDate: '10/12/2026',
      sourceName: 'ĐH Kinh tế - Luật',
      accentColor: Color(0xFFD97706),
      icon: Icons.campaign_rounded,
    ),
    PortalNewsItem(
      id: 'news-5',
      category: PortalNewsCategory.schoolViolence,
      badgeVi: 'Bạo lực học đường',
      badgeEn: 'Campus Safety',
      titleVi:
          'Nhận diện sớm dấu hiệu bạo lực tinh thần, cô lập tập thể và cách lên tiếng an toàn',
      titleEn:
          'Recognizing Early Signs of Emotional Bullying & Speaking Up Safely',
      summaryVi:
          'Bạo lực học đường không chỉ là xô xát thể chất mà còn bao gồm đe dọa, nói xấu, tẩy chay trong lớp học.',
      summaryEn:
          'School violence includes emotional abuse, intimidation, and social exclusion—not only physical conflict.',
      contentVi:
          'Các dấu hiệu thường gặp của bạo lực tinh thần trong môi trường đại học:\n\n'
          '• Bị cô lập cố ý trong làm việc nhóm hoặc bị chế giễu liên tục trên nhóm lớp.\n'
          '• Nhận lời đe dọa, ép buộc làm thay bài tập hoặc chi trả chi phí bất hợp lý.\n\n'
          'Sinh viên hoặc người chứng kiến có thể gửi tin báo ẩn danh kèm bằng chứng để Tổ Tư vấn & CTSV can thiệp kịp thời mà không làm lộ danh tính.',
      contentEn:
          'Common signs of emotional bullying on campus include deliberate exclusion, repeated mockery, or coercion. Witnesses and victims can report anonymously via SVPS for safe intervention.',
      publishedDate: '11/12/2026',
      sourceName: 'Phòng CTSV · UEL',
      accentColor: Color(0xFFD32F2F),
      icon: Icons.shield_rounded,
    ),
    PortalNewsItem(
      id: 'news-6',
      category: PortalNewsCategory.schoolViolence,
      badgeVi: 'Bạo lực học đường',
      badgeEn: 'Campus Safety',
      titleVi:
          'Kỹ năng can thiệp an toàn của người chứng kiến khi phát hiện xô xát trong khuôn viên',
      titleEn:
          'Safe Bystander Intervention When Witnessing Campus Conflict',
      summaryVi:
          'Giữ khoảng cách an toàn, gọi ngay chốt bảo vệ hoặc bấm SOS để Tổ phản ứng nhanh tiếp cận trong vòng 15 phút.',
      summaryEn:
          'Keep a safe distance, alert campus security or trigger SOS so rapid responders arrive within 15 minutes.',
      contentVi:
          'Khi chứng kiến xô xát hoặc đe dọa trực tiếp:\n\n'
          '1. Đảm bảo an toàn bản thân, không tự ý đối đầu khi đối phương có hung khí.\n'
          '2. Nhấn nút SOS trên Cổng SVPS hoặc gọi Hotline (028) 3724 4555 để gửi vị trí ngay lập tức.\n'
          '3. Hỗ trợ nạn nhân di chuyển tới Điểm an toàn gần nhất sau khi tình huống lắng xuống.',
      contentEn:
          'When witnessing conflict: prioritize personal safety, trigger SVPS SOS or call (028) 3724 4555 immediately, and help guide the victim to the nearest Safe Zone.',
      publishedDate: '09/12/2026',
      sourceName: 'Ban An ninh UEL',
      accentColor: Color(0xFFD32F2F),
      icon: Icons.shield_rounded,
    ),
    PortalNewsItem(
      id: 'news-7',
      category: PortalNewsCategory.cyberSafety,
      badgeVi: 'An toàn mạng',
      badgeEn: 'Cyber Safety',
      titleVi:
          'Cảnh báo thủ đoạn cắt ghép ảnh, deepfake và mạo danh tài khoản sinh viên để tống tiền',
      titleEn:
          'Warning Against Deepfake Photo Manipulation & Student Impersonation Scams',
      summaryVi:
          'Tuyệt đối không chuyển tiền theo lời đe dọa; giữ nguyên tin nhắn, tài khoản đối tượng và báo ngay cho CTSV.',
      summaryEn:
          'Never pay extortion demands; preserve messages and account IDs and report immediately to Student Affairs.',
      contentVi:
          'Thời gian gần đây xuất hiện nhiều vụ mạo danh hoặc cắt ghép hình ảnh sinh viên nhằm đe dọa tinh thần và tống tiền:\n\n'
          '• Khóa quyền xem công khai danh sách bạn bè và ảnh cá nhân trên mạng xã hội.\n'
          '• Không làm theo yêu cầu chuyển tiền hoặc gửi thêm ảnh nhạy cảm.\n'
          '• Gửi tin báo kèm ảnh chụp màn hình qua Cổng SVPS để được hỗ trợ pháp lý và tâm lý.',
      contentEn:
          'Protect your social accounts with privacy settings, never comply with extortion demands, and submit evidence via SVPS for legal and counseling assistance.',
      publishedDate: '13/12/2026',
      sourceName: 'An toàn thông tin UEL',
      accentColor: Color(0xFF1565C0),
      icon: Icons.security_rounded,
    ),
    PortalNewsItem(
      id: 'news-8',
      category: PortalNewsCategory.cyberSafety,
      badgeVi: 'An toàn mạng',
      badgeEn: 'Cyber Safety',
      titleVi:
          '5 nguyên tắc bảo vệ dữ liệu cá nhân & phòng tránh lừa đảo tuyển dụng sinh viên',
      titleEn:
          '5 Principles to Protect Personal Data & Avoid Student Job Scams',
      summaryVi:
          'Cảnh giác với các bài đăng việc nhẹ lương cao, yêu cầu nộp phí giữ chỗ hoặc cung cấp CCCD/OTP ngân hàng.',
      summaryEn:
          'Beware of high-pay part-time offers requesting upfront deposits, ID scans, or banking OTPs.',
      contentVi:
          '1. Chỉ ứng tuyển qua các kênh đối tác uy tín hoặc Cổng Việc làm UEL.\n'
          '2. Không chia sẻ mã OTP, mật khẩu hoặc ảnh chụp CCCD hai mặt qua tin nhắn lạ.\n'
          '3. Kiểm tra kỹ tên miền website trước khi đăng nhập tài khoản trường.\n'
          '4. Bật xác thực 2 lớp (2FA) cho email sinh viên và mạng xã hội.\n'
          '5. Báo ngay cho Phòng CTSV nếu nghi ngờ bị đánh cắp thông tin.',
      contentEn:
          'Use verified campus job boards, never share OTPs or ID cards with unknown recruiters, enable 2FA, and report suspicious offers to Student Affairs.',
      publishedDate: '08/12/2026',
      sourceName: 'Phòng CTSV · UEL',
      accentColor: Color(0xFF1565C0),
      icon: Icons.security_rounded,
    ),
    PortalNewsItem(
      id: 'news-9',
      category: PortalNewsCategory.counselingSkills,
      badgeVi: 'Tâm lý & Kỹ năng',
      badgeEn: 'Mental Health',
      titleVi:
          'Kỹ năng quản lý áp lực thi cử và phục hồi tinh thần sau xung đột học đường',
      titleEn:
          'Managing Exam Stress & Emotional Recovery After Campus Conflict',
      summaryVi:
          'Hướng dẫn các bài tập thở, chia nhỏ mục tiêu và nhận diện thời điểm nên tìm đến chuyên viên tâm lý.',
      summaryEn:
          'Practical breathing exercises, workload pacing, and knowing when to reach out to a counselor.',
      contentVi:
          'Áp lực học tập kéo dài hoặc trải nghiệm tiêu cực có thể gây mất ngủ và lo âu:\n\n'
          '• Chia sẻ với người thân, bạn bè tin cậy hoặc đặt lịch trò chuyện 1-1 cùng chuyên viên UEL.\n'
          '• Duy trì giấc ngủ đều đặn, vận động nhẹ 20 phút mỗi ngày.\n'
          '• Sử dụng mục Tư vấn tâm lý trên SVPS hoàn toàn miễn phí và bảo mật.',
      contentEn:
          'Prolonged stress or conflict can impact sleep and focus. Reach out early via SVPS 1-on-1 counseling—free and strictly confidential for all UEL students.',
      publishedDate: '12/12/2026',
      sourceName: 'Tổ Tư vấn Tâm lý',
      accentColor: Color(0xFF0D9488),
      icon: Icons.psychology_rounded,
    ),
    PortalNewsItem(
      id: 'news-10',
      category: PortalNewsCategory.counselingSkills,
      badgeVi: 'Tâm lý & Kỹ năng',
      badgeEn: 'Mental Health',
      titleVi:
          'Workshop kỹ năng giao tiếp không bạo lực & hóa giải mâu thuẫn trong làm việc nhóm',
      titleEn:
          'Non-Violent Communication & Conflict Resolution Workshop for Students',
      summaryVi:
          'Trang bị phương pháp lắng nghe tích cực, phản hồi tôn trọng và thiết lập ranh giới cá nhân lành mạnh.',
      summaryEn:
          'Learn active listening, respectful feedback, and healthy personal boundaries in group projects.',
      contentVi:
          'Chương trình kỹ năng mềm định kỳ do Tổ Tư vấn Tâm lý UEL tổ chức:\n\n'
          '• Thực hành mô hình giao tiếp 4 bước (Quan sát – Cảm xúc – Nhu cầu – Đề nghị).\n'
          '• Xử lý bất đồng quan điểm trong nhóm học tập mà không gây tổn thương.\n'
          '• Sinh viên tham gia được cộng điểm rèn luyện theo quy định.',
      contentEn:
          'Regular campus workshops cover 4-step non-violent communication and constructive conflict resolution for student teams.',
      publishedDate: '07/12/2026',
      sourceName: 'Tổ Tư vấn Tâm lý',
      accentColor: Color(0xFF0D9488),
      icon: Icons.psychology_rounded,
    ),
    PortalNewsItem(
      id: 'news-11',
      category: PortalNewsCategory.school,
      badgeVi: 'Thông báo UEL',
      badgeEn: 'UEL Notice',
      titleVi:
          'Triển khai Cổng tiếp nhận phản ánh ẩn danh SVPS kết nối trực tiếp Phòng CTSV & Cố vấn',
      titleEn:
          'Launch of SVPS Anonymous Reporting Portal Connected to Student Affairs',
      summaryVi:
          'Sinh viên có thể gửi tin báo kèm ảnh/video/vị trí và theo dõi tiến độ xử lý trực tuyến bằng mã ANON-xxxx.',
      summaryEn:
          'Submit reports with media/location and track progress online using a private ANON-xxxx code.',
      contentVi:
          'Trường Đại học Kinh tế - Luật chính thức vận hành Cổng SVPS phiên bản mới:\n\n'
          '• Hỗ trợ gửi tin báo nhanh không cần đăng nhập.\n'
          '• AI phân tích mức độ rủi ro tự động để điều phối đúng cán bộ chuyên môn.\n'
          '• Bảo mật tuyệt đối danh tính người cung cấp thông tin.',
      contentEn:
          'UEL launches the upgraded SVPS portal with anonymous submission, AI-assisted risk triage, and private ANON tracking.',
      publishedDate: '06/12/2026',
      sourceName: 'ĐH Kinh tế - Luật',
      accentColor: Color(0xFFD97706),
      icon: Icons.campaign_rounded,
    ),
    PortalNewsItem(
      id: 'news-12',
      category: PortalNewsCategory.school,
      badgeVi: 'Thông báo UEL',
      badgeEn: 'UEL Notice',
      titleVi:
          'Lịch trực an ninh khuôn viên & hướng dẫn cài đặt ứng dụng SOS Học đường trên di động',
      titleEn:
          'Campus Security Schedule & Mobile SOS App Installation Guide',
      summaryVi:
          'Đồng bộ tài khoản giữa Web và ứng dụng di động để nhận thông báo xử lý hồ sơ và kích hoạt SOS nhanh.',
      summaryEn:
          'Sync your account between Web and Mobile for real-time case alerts and quick SOS activation.',
      contentVi:
          'Nhà trường khuyến khích sinh viên sử dụng đồng bộ Cổng Web SVPS và ứng dụng di động:\n\n'
          '• Nhận thông báo tức thì khi cán bộ tiếp nhận hoặc cập nhật kết quả xử lý.\n'
          '• Định vị chính xác vị trí sự việc trong khuôn viên Khu A, Khu B và Ký túc xá.\n'
          '• Hỗ trợ kích hoạt SOS nhanh trong tình huống khẩn cấp.',
      contentEn:
          'Students are encouraged to use both the SVPS Web Portal and mobile app for instant notifications, campus GPS accuracy, and quick SOS.',
      publishedDate: '05/12/2026',
      sourceName: 'ĐH Kinh tế - Luật',
      accentColor: Color(0xFFD97706),
      icon: Icons.campaign_rounded,
    ),
  ];
}
