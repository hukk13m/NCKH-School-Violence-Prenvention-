import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_session.dart';

/// Một thông báo trong ứng dụng (ví dụ cảnh báo tức thì khi có báo cáo nguy hiểm).
class AppNotification {
  final int id;
  final int? caseId;

  /// alert_high | alert_critical | ...
  final String type;
  final String content;
  final bool isRead;
  final DateTime? createdAt;

  const AppNotification({
    required this.id,
    this.caseId,
    this.type = '',
    required this.content,
    this.isRead = false,
    this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) => AppNotification(
    id: json['id'] as int? ?? 0,
    caseId: json['case_id'] as int?,
    type: json['type'] as String? ?? '',
    content: json['content'] as String? ?? '',
    isRead: json['is_read'] as bool? ?? false,
    createdAt: DateTime.tryParse(json['created_at'] as String? ?? '')?.toLocal(),
  );

  bool get isCritical => type == 'alert_critical';
  bool get isAlert => type.startsWith('alert_');

  /// "vừa xong", "5 phút trước", "3 giờ trước", "2 ngày trước"
  String timeAgo({bool isVi = true}) {
    final t = createdAt;
    if (t == null) return '';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return isVi ? 'vừa xong' : 'just now';
    if (d.inHours < 1) return isVi ? '${d.inMinutes} phút trước' : '${d.inMinutes} min ago';
    if (d.inDays < 1) return isVi ? '${d.inHours} giờ trước' : '${d.inHours} h ago';
    return isVi ? '${d.inDays} ngày trước' : '${d.inDays} d ago';
  }
}

class NotificationFeed {
  final List<AppNotification> items;
  final int unread;
  const NotificationFeed(this.items, this.unread);
  static const empty = NotificationFeed([], 0);
}

class NotificationService {
  final ApiSession _session = ApiSession.instance;
  String get _base => '${ApiEndpoints.baseUrl}/api/notifications';

  Future<NotificationFeed> fetch() async {
    final response = await http.get(Uri.parse('$_base/'), headers: _session.headers()).timeout(ApiSession.timeout);
    _session.checkAuth(response);
    if (response.statusCode != 200) return NotificationFeed.empty;
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final items = ((data['notifications'] as List<dynamic>?) ?? [])
        .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
        .toList();
    return NotificationFeed(items, (data['unread_count'] ?? data['unread']) as int? ?? 0);
  }

  Future<void> markAllRead() async {
    final response = await http
        .post(Uri.parse('$_base/read/'), headers: _session.headers(json: true), body: jsonEncode({}))
        .timeout(ApiSession.timeout);
    _session.checkAuth(response);
  }

  /// Đánh dấu đã đọc 1 thông báo cụ thể (đồng bộ với Mobile).
  Future<void> markRead(int notificationId) async {
    final response = await http
        .post(
          Uri.parse('${ApiEndpoints.baseUrl}/api/communications/notifications/$notificationId/read/'),
          headers: _session.headers(json: true),
          body: jsonEncode({}),
        )
        .timeout(ApiSession.timeout);
    _session.checkAuth(response);
  }
}
