import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../core/config/api_config.dart';

String _getDefaultCaseBaseUrl() => '${resolveApiBaseUrl()}/api/cases';

class PersonRef {
  final int id;
  final String name;
  final String className;
  final String role;

  const PersonRef({
    required this.id,
    required this.name,
    this.className = '',
    this.role = '',
  });

  factory PersonRef.fromJson(Map<String, dynamic> json) => PersonRef(
    id: json['id'] as int? ?? 0,
    name: json['name'] as String? ?? '',
    className: json['class_name'] as String? ?? '',
    role: json['role'] as String? ?? '',
  );

  /// "Nguyễn Văn A (K24-B)"
  String get label => className.isEmpty ? name : '$name ($className)';

  @override
  bool operator ==(Object other) => other is PersonRef && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class CaseHistoryModel {
  final int id;
  final String action;
  final String oldStatus;
  final String newStatus;
  final String description;
  final String? actorName;
  final String createdAt;

  CaseHistoryModel({
    required this.id,
    required this.action,
    required this.oldStatus,
    required this.newStatus,
    required this.description,
    this.actorName,
    required this.createdAt,
  });

  factory CaseHistoryModel.fromJson(Map<String, dynamic> json) {
    return CaseHistoryModel(
      id: json['id'] as int? ?? 0,
      action: json['action'] as String? ?? '',
      oldStatus: json['old_status'] as String? ?? '',
      newStatus: json['new_status'] as String? ?? '',
      description: json['description'] as String? ?? '',
      actorName: json['actor_name'] as String?,
      createdAt: json['created_at'] as String? ?? '',
    );
  }
}

class NotificationModel {
  final int id;
  final int? caseId;
  final String type;
  final String content;
  final bool isRead;
  final String createdAt;
  final double? riskscore;
  final List<String> alertLabels;

  NotificationModel({
    required this.id,
    this.caseId,
    required this.type,
    required this.content,
    required this.isRead,
    required this.createdAt,
    this.riskscore,
    this.alertLabels = const [],
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'] as int? ?? 0,
      caseId: json['case_id'] as int?,
      type: json['type'] as String? ?? '',
      content: json['content'] as String? ?? '',
      isRead: json['is_read'] as bool? ?? false,
      createdAt: json['created_at'] as String? ?? '',
      riskscore: (json['riskscore'] as num?)?.toDouble(),
      alertLabels:
          (json['alert_labels'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }
}

class CaseModel {
  final int id;
  final bool isAnonymous;
  final String? anonymousCode;
  final String reportType;
  final String incidentType;
  final String priority;
  final String location;
  final double? latitude;
  final double? longitude;
  final String description;
  final String solution;
  final String status;
  final double? riskscore;
  final String aiStatus;
  final List<String> alertLabels;
  final String createdAt;
  final List<EvidenceModel> evidences;
  final List<CaseHistoryModel> history;

  CaseModel({
    required this.id,
    this.isAnonymous = false,
    this.anonymousCode,
    required this.reportType,
    required this.incidentType,
    required this.priority,
    required this.location,
    this.latitude,
    this.longitude,
    required this.description,
    this.solution = '',
    required this.status,
    this.riskscore,
    this.aiStatus = 'pending',
    this.alertLabels = const [],
    required this.createdAt,
    required this.evidences,
    this.history = const [],
  });

  bool get hasAcousticAlert =>
      evidences.any((e) => e.aiMeta['acoustic_alert'] == true);

  bool get needsManualReview =>
      evidences.any((e) => e.aiMeta['needs_manual_review'] == true);

  String riskLevelLabel({bool isEnglish = false}) {
    final score = riskscore;
    if (score == null) {
      if (aiStatus == 'failed') {
        return isEnglish ? 'AI Failed' : 'AI lỗi';
      }
      return isEnglish ? 'Analyzing...' : 'Đang phân tích';
    }
    if (score >= 0.80) return isEnglish ? 'Critical' : 'Khẩn cấp';
    if (score >= 0.65) return isEnglish ? 'High' : 'Cao';
    if (score >= 0.35) return isEnglish ? 'Medium' : 'Trung bình';
    return isEnglish ? 'Low' : 'Thấp';
  }

  /// Nhãn thân thiện cho học sinh/sinh viên (không hiển thị điểm nguy cơ thô).
  String studentFriendlyStatus({bool isEnglish = false}) {
    return switch (status) {
      'In Progress' =>
        isEnglish ? 'Received · Being handled' : 'Đã tiếp nhận · Đang xử lý',
      'Escalated' =>
        isEnglish
            ? 'Prioritized · Assigned to specialist'
            : 'Đang ưu tiên hỗ trợ',
      'Resolved' => isEnglish ? 'Resolved' : 'Đã xử lý xong',
      'Closed' => isEnglish ? 'Closed' : 'Đã đóng hồ sơ',
      _ =>
        isEnglish
            ? 'Submitted · Awaiting review'
            : 'Đã ghi nhận · Chờ tiếp nhận',
    };
  }

  factory CaseModel.fromJson(Map<String, dynamic> json) {
    return CaseModel(
      id: json['id'] as int? ?? 0,
      isAnonymous: json['is_anonymous'] as bool? ?? false,
      anonymousCode: json['anonymous_code'] as String?,
      reportType: json['report_type'] as String? ?? 'Report',
      incidentType: json['incident_type'] as String? ?? 'General',
      priority: json['priority'] as String? ?? 'Normal',
      location: json['location'] as String? ?? '',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      description: json['description'] as String? ?? '',
      solution: json['solution'] as String? ?? '',
      status: json['status'] as String? ?? 'New',
      riskscore: (json['riskscore'] as num?)?.toDouble(),
      aiStatus: json['ai_status'] as String? ?? 'pending',
      alertLabels:
          (json['alert_labels'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      createdAt: json['created_at'] as String? ?? '',
      evidences:
          (json['evidences'] as List<dynamic>?)
              ?.map((e) => EvidenceModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      history:
          (json['history'] as List<dynamic>?)
              ?.map((e) => CaseHistoryModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }
}

class EvidenceModel {
  final int id;
  final String fileName;
  final String fileType;
  final String fileUrl;
  final String transcript;
  final String ocrText;
  final Map<String, dynamic> aiMeta;

  EvidenceModel({
    required this.id,
    required this.fileName,
    required this.fileType,
    required this.fileUrl,
    this.transcript = '',
    this.ocrText = '',
    this.aiMeta = const {},
  });

  String get extractedText {
    if (ocrText.trim().isNotEmpty) return ocrText.trim();
    if (transcript.trim().isNotEmpty) return transcript.trim();
    return '';
  }

  factory EvidenceModel.fromJson(Map<String, dynamic> json) {
    final rawMeta = json['ai_meta'];
    final meta = rawMeta is Map
        ? Map<String, dynamic>.from(rawMeta)
        : const <String, dynamic>{};
    final rawOcr = json['ocr_text'] as String?;
    final metaOcr = meta['ocr_text'] as String?;
    return EvidenceModel(
      id: json['id'] as int? ?? 0,
      fileName: json['file_name'] as String? ?? '',
      fileType: json['file_type'] as String? ?? '',
      fileUrl: json['file_url'] as String? ?? '',
      transcript: json['transcript'] as String? ?? '',
      ocrText: (rawOcr != null && rawOcr.isNotEmpty) ? rawOcr : (metaOcr ?? ''),
      aiMeta: meta,
    );
  }
}

class CaseService {
  /// Video bằng chứng có thể nặng vài chục MB, nên cần thời gian tải lên
  /// lâu hơn nhiều so với báo cáo chỉ có chữ.
  static const Duration uploadTimeout = Duration(seconds: 120);

  final String baseUrl;

  CaseService({String? baseUrl})
    : baseUrl = baseUrl ?? _getDefaultCaseBaseUrl();

  /// URL sẽ thử cho [suffix]. Khi `baseUrl` còn là mặc định thì dùng thêm
  /// phương án dự phòng của emulator; nếu nơi gọi tự truyền `baseUrl` thì
  /// tôn trọng đúng giá trị đó.
  List<String> _urlsFor(String suffix) {
    if (baseUrl != _getDefaultCaseBaseUrl()) {
      return <String>['$baseUrl$suffix'];
    }
    return apiUrlCandidates('/api/cases$suffix');
  }

  List<String> _commUrlsFor(String suffix) {
    if (baseUrl != _getDefaultCaseBaseUrl()) {
      final root = baseUrl.replaceFirst(RegExp(r'/api/cases/?$'), '');
      return <String>['$root/api/communications$suffix'];
    }
    return apiUrlCandidates('/api/communications$suffix');
  }

  Future<List<PersonRef>> searchPeople(String query) async {
    final q = query.trim();
    if (q.length < 2) return const [];
    final uri = Uri.parse(
      '${resolveApiBaseUrl()}/api/users/search/',
    ).replace(queryParameters: {'q': q});
    try {
      final response = await http
          .get(uri)
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return const [];
      final decoded =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final list = decoded['results'] as List<dynamic>? ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(PersonRef.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<CaseModel> submitReport({
    required String description,
    required String location,
    required String reportType,
    String incidentType = '',
    required String priority,
    String? userId,
    bool isAnonymous = false,
    double? latitude,
    double? longitude,
    PersonRef? victim,
    List<PersonRef> accused = const [],
    String accusedDescription = '',
    List<UploadedFile> files = const [],
  }) async {
    final urls = _urlsFor('/create/');

    Object? lastErr = 'Không thể kết nối API';
    for (final url in urls) {
      try {
        final uri = Uri.parse(url);
        final request = http.MultipartRequest('POST', uri);

        request.fields['description'] = description;
        request.fields['location'] = location;
        request.fields['report_type'] = reportType;
        request.fields['incident_type'] = incidentType;
        request.fields['priority'] = priority;
        request.fields['anonymous'] = isAnonymous ? 'true' : 'false';
        request.fields['is_anonymous'] = isAnonymous ? 'true' : 'false';
        request.fields['accused_description'] = accusedDescription.trim();
        if (latitude != null && longitude != null) {
          request.fields['latitude'] = latitude.toStringAsFixed(7);
          request.fields['longitude'] = longitude.toStringAsFixed(7);
        }
        if (!isAnonymous && userId != null) {
          request.fields['user_id'] = userId;
        }
        if (victim != null) {
          request.fields['victim_id'] = '${victim.id}';
        }
        if (accused.isNotEmpty) {
          request.fields['accused_ids'] = accused.map((p) => p.id).join(',');
        }

        for (final file in files) {
          if (file.bytes != null) {
            request.files.add(
              http.MultipartFile.fromBytes(
                'files',
                file.bytes!,
                filename: file.name,
              ),
            );
          } else if (file.path != null && file.path!.isNotEmpty) {
            request.files.add(
              await http.MultipartFile.fromPath(
                'files',
                file.path!,
                filename: file.name,
              ),
            );
          }
        }

        final streamedResponse = await request.send().timeout(uploadTimeout);
        final response = await http.Response.fromStream(streamedResponse);

        if (response.statusCode == 201 || response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final caseJson = data['case'] as Map<String, dynamic>;
          return CaseModel.fromJson(caseJson);
        } else {
          lastErr = 'HTTP ${response.statusCode}: ${response.body}';
        }
      } catch (e) {
        lastErr = e;
      }
    }
    throw Exception('Không thể gửi báo cáo lên Server $baseUrl ($lastErr)');
  }

  Future<List<CaseModel>> fetchCases({String? userId}) async {
    final query = userId != null ? '?user_id=$userId' : '';
    final urls = _urlsFor('/list/$query');

    Object? errorMsg;
    for (final url in urls) {
      try {
        final response = await http
            .get(Uri.parse(url))
            .timeout(const Duration(milliseconds: 2500));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final list = data['cases'] as List<dynamic>? ?? [];
          return list
              .map((e) => CaseModel.fromJson(e as Map<String, dynamic>))
              .toList();
        } else {
          errorMsg = 'HTTP ${response.statusCode}: ${response.body}';
        }
      } catch (e) {
        errorMsg = e;
      }
    }
    throw Exception('Không thể tải danh sách báo cáo từ $baseUrl ($errorMsg)');
  }

  Future<CaseModel> trackAnonymousCase(String anonymousCode) async {
    final code = anonymousCode.trim().toUpperCase();
    final urls = _urlsFor('/track/${Uri.encodeComponent(code)}/');
    Object? errorMsg = 'Không thể kết nối API';
    for (final url in urls) {
      try {
        final response = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 5));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          return CaseModel.fromJson(data['case'] as Map<String, dynamic>);
        }
        if (response.statusCode == 404) {
          throw Exception('Không tìm thấy phản ánh ẩn danh với mã $code.');
        }
        errorMsg = 'HTTP ${response.statusCode}: ${response.body}';
      } catch (e) {
        if (e.toString().contains('Không tìm thấy')) rethrow;
        errorMsg = e;
      }
    }
    throw Exception('Lỗi tra cứu mã ẩn danh ($errorMsg)');
  }

  Future<CaseModel> supplementAnonymousCase({
    required String anonymousCode,
    required String note,
  }) async {
    final code = anonymousCode.trim().toUpperCase();
    final urls = _urlsFor('/track/${Uri.encodeComponent(code)}/supplement/');
    Object? errorMsg = 'Không thể kết nối API';
    for (final url in urls) {
      try {
        final response = await http
            .post(
              Uri.parse(url),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'note': note}),
            )
            .timeout(const Duration(seconds: 5));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          return CaseModel.fromJson(data['case'] as Map<String, dynamic>);
        }
        errorMsg = 'HTTP ${response.statusCode}: ${response.body}';
      } catch (e) {
        errorMsg = e;
      }
    }
    throw Exception('Không thể bổ sung thông tin ($errorMsg)');
  }

  Future<({int unreadCount, List<NotificationModel> items})>
  fetchNotifications({String? userId}) async {
    final query = (userId != null && userId.trim().isNotEmpty)
        ? '?user_id=${Uri.encodeQueryComponent(userId.trim())}'
        : '';
    final urls = _commUrlsFor('/notifications/$query');
    for (final url in urls) {
      try {
        final response = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 4));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final list = (data['notifications'] as List<dynamic>? ?? [])
              .map((e) => NotificationModel.fromJson(e as Map<String, dynamic>))
              .toList();
          final unread =
              data['unread_count'] as int? ??
              list.where((n) => !n.isRead).length;
          return (unreadCount: unread, items: list);
        }
      } catch (_) {}
    }
    return (unreadCount: 0, items: const <NotificationModel>[]);
  }

  Future<void> markNotificationRead(int notificationId) async {
    final urls = _commUrlsFor('/notifications/$notificationId/read/');
    for (final url in urls) {
      try {
        final response = await http
            .post(Uri.parse(url))
            .timeout(const Duration(seconds: 3));
        if (response.statusCode == 200) return;
      } catch (_) {}
    }
  }

  Future<void> markAllNotificationsRead({String? userId}) async {
    final query = (userId != null && userId.trim().isNotEmpty)
        ? '?user_id=${Uri.encodeQueryComponent(userId.trim())}'
        : '';
    final urls = _commUrlsFor('/notifications/read-all/$query');
    for (final url in urls) {
      try {
        final response = await http
            .post(Uri.parse(url))
            .timeout(const Duration(seconds: 3));
        if (response.statusCode == 200) return;
      } catch (_) {}
    }
  }

  Future<List<CounselorInfo>> fetchCounselors() async {
    final urls = _commUrlsFor('/counselors/');
    for (final url in urls) {
      try {
        final response = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 4));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          return (data['counselors'] as List<dynamic>? ?? [])
              .map((e) => CounselorInfo.fromJson(e as Map<String, dynamic>))
              .toList();
        }
      } catch (_) {}
    }
    return const [];
  }

  Future<List<ChatRoomModel>> fetchChatRooms({
    String? userId,
    String? anonymousCode,
  }) async {
    final params = <String, String>{};
    if (userId != null && userId.trim().isNotEmpty) {
      params['user_id'] = userId.trim();
    }
    if (anonymousCode != null && anonymousCode.trim().isNotEmpty) {
      params['anonymous_code'] = anonymousCode.trim().toUpperCase();
    }
    final query = params.isEmpty
        ? ''
        : '?${Uri(queryParameters: params).query}';
    final urls = _commUrlsFor('/rooms/$query');
    for (final url in urls) {
      try {
        final response = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 5));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          return (data['rooms'] as List<dynamic>? ?? [])
              .map((e) => ChatRoomModel.fromJson(e as Map<String, dynamic>))
              .toList();
        }
      } catch (_) {}
    }
    return const [];
  }

  Future<({ChatRoomModel room, List<ChatMessageModel> messages})>
  startCounselingSession({
    required String topic,
    String? initialMessage,
    String? userId,
    bool isAnonymous = false,
    int? counselorId,
  }) async {
    final urls = _commUrlsFor('/counseling/start/');
    Object? lastErr = 'Không thể kết nối API';
    for (final url in urls) {
      try {
        final response = await http
            .post(
              Uri.parse(url),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'topic': topic,
                'initial_message': initialMessage ?? '',
                'is_anonymous': isAnonymous,
                if (!isAnonymous && userId != null && userId.trim().isNotEmpty)
                  'user_id': userId.trim(),
                'counselor_id': ?counselorId,
              }),
            )
            .timeout(const Duration(seconds: 6));
        if (response.statusCode == 201 || response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final room = ChatRoomModel.fromJson(
            data['room'] as Map<String, dynamic>,
          );
          final msgs = (data['messages'] as List<dynamic>? ?? [])
              .map((e) => ChatMessageModel.fromJson(e as Map<String, dynamic>))
              .toList();
          return (room: room, messages: msgs);
        }
        lastErr = 'HTTP ${response.statusCode}: ${response.body}';
      } catch (e) {
        lastErr = e;
      }
    }
    throw Exception('Không thể mở phiên tư vấn ($lastErr)');
  }

  Future<({ChatRoomModel room, List<ChatMessageModel> messages})>
  fetchChatMessages({
    required int caseId,
    String? userId,
    String? anonymousCode,
  }) async {
    final params = <String, String>{};
    if (userId != null && userId.trim().isNotEmpty) {
      params['user_id'] = userId.trim();
    }
    if (anonymousCode != null && anonymousCode.trim().isNotEmpty) {
      params['anonymous_code'] = anonymousCode.trim().toUpperCase();
    }
    final query = params.isEmpty
        ? ''
        : '?${Uri(queryParameters: params).query}';
    final urls = _commUrlsFor('/chat/$caseId/$query');
    Object? lastErr = 'Không thể kết nối API';
    for (final url in urls) {
      try {
        final response = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 5));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final room = ChatRoomModel.fromJson(
            data['room'] as Map<String, dynamic>,
          );
          final msgs = (data['messages'] as List<dynamic>? ?? [])
              .map((e) => ChatMessageModel.fromJson(e as Map<String, dynamic>))
              .toList();
          return (room: room, messages: msgs);
        }
        final errBody = _extractError(response.body);
        if (response.statusCode == 403 || response.statusCode == 404) {
          throw Exception(errBody);
        }
        lastErr = errBody;
      } catch (e) {
        if (e is Exception && e.toString().contains('mã theo dõi')) rethrow;
        if (e is Exception && e.toString().contains('quyền')) rethrow;
        lastErr = e;
      }
    }
    throw Exception('Không thể tải tin nhắn ($lastErr)');
  }

  Future<({ChatRoomModel room, ChatMessageModel message})> sendChatMessage({
    required int caseId,
    required String content,
    String? senderId,
    String? anonymousCode,
  }) async {
    final urls = _commUrlsFor('/chat/$caseId/send/');
    Object? lastErr = 'Không thể kết nối API';
    for (final url in urls) {
      try {
        final response = await http
            .post(
              Uri.parse(url),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'content': content,
                if (senderId != null && senderId.trim().isNotEmpty)
                  'sender_id': senderId.trim(),
                if (anonymousCode != null && anonymousCode.trim().isNotEmpty)
                  'anonymous_code': anonymousCode.trim().toUpperCase(),
              }),
            )
            .timeout(const Duration(seconds: 5));
        if (response.statusCode == 201 || response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          return (
            room: ChatRoomModel.fromJson(data['room'] as Map<String, dynamic>),
            message: ChatMessageModel.fromJson(
              data['message'] as Map<String, dynamic>,
            ),
          );
        }
        final errBody = _extractError(response.body);
        if (response.statusCode == 400 || response.statusCode == 403) {
          throw Exception(errBody);
        }
        lastErr = errBody;
      } catch (e) {
        if (e is Exception &&
            (e.toString().contains('kết thúc') ||
                e.toString().contains('quyền') ||
                e.toString().contains('tối đa'))) {
          rethrow;
        }
        lastErr = e;
      }
    }
    throw Exception('Không thể gửi tin nhắn ($lastErr)');
  }

  static String _extractError(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['error'] != null) {
        return decoded['error'].toString();
      }
    } catch (_) {}
    return body;
  }
}

class CounselorInfo {
  final int id;
  final String fullName;
  final String role;
  final String department;

  CounselorInfo({
    required this.id,
    required this.fullName,
    required this.role,
    this.department = '',
  });

  factory CounselorInfo.fromJson(Map<String, dynamic> json) {
    return CounselorInfo(
      id: json['id'] as int? ?? 0,
      fullName: json['full_name'] as String? ?? 'Tư vấn viên',
      role: json['role'] as String? ?? 'Counselor',
      department: json['department'] as String? ?? '',
    );
  }
}

class ChatRoomModel {
  final int id;
  final int caseId;
  final String roomName;
  final String roomType;
  final String status;
  final String caseStatus;
  final bool isClosed;
  final String topic;
  final bool isAnonymous;
  final String? anonymousCode;
  final String counselorName;
  final String lastMessage;
  final String lastMessageAt;

  ChatRoomModel({
    required this.id,
    required this.caseId,
    required this.roomName,
    required this.roomType,
    required this.status,
    required this.caseStatus,
    required this.isClosed,
    required this.topic,
    required this.isAnonymous,
    this.anonymousCode,
    required this.counselorName,
    this.lastMessage = '',
    this.lastMessageAt = '',
  });

  factory ChatRoomModel.fromJson(Map<String, dynamic> json) {
    return ChatRoomModel(
      id: json['id'] as int? ?? 0,
      caseId: json['case_id'] as int? ?? 0,
      roomName: json['room_name'] as String? ?? 'Phòng tư vấn',
      roomType: json['room_type'] as String? ?? 'counseling',
      status: json['status'] as String? ?? 'Active',
      caseStatus: json['case_status'] as String? ?? 'New',
      isClosed: json['is_closed'] as bool? ?? false,
      topic: json['topic'] as String? ?? 'Hỗ trợ',
      isAnonymous: json['is_anonymous'] as bool? ?? false,
      anonymousCode: json['anonymous_code'] as String?,
      counselorName:
          json['counselor_name'] as String? ?? 'Tổ Tư vấn Tâm lý UEL',
      lastMessage: json['last_message'] as String? ?? '',
      lastMessageAt: json['last_message_at'] as String? ?? '',
    );
  }
}

class ChatMessageModel {
  final int id;
  final int? senderId;
  final String senderName;
  final String senderRole;
  final String content;
  final String createdAt;

  ChatMessageModel({
    required this.id,
    this.senderId,
    required this.senderName,
    required this.senderRole,
    required this.content,
    required this.createdAt,
  });

  bool get isStaff => senderRole == 'counselor' || senderRole == 'teacher';

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    return ChatMessageModel(
      id: json['id'] as int? ?? 0,
      senderId: json['sender_id'] as int?,
      senderName: json['sender_name'] as String? ?? 'Ẩn danh',
      senderRole: json['sender_role'] as String? ?? 'student',
      content: json['content'] as String? ?? '',
      createdAt: json['created_at'] as String? ?? '',
    );
  }
}

class UploadedFile {
  static const _videoExtensions = {
    'mp4',
    'mov',
    'avi',
    'mkv',
    'webm',
    '3gp',
    'm4v',
    'wmv',
  };

  final String name;
  final String size;
  final Uint8List? bytes;
  final String? path;
  final bool isAudio;
  final String? blobUrl;

  UploadedFile({
    required this.name,
    required this.size,
    this.bytes,
    this.path,
    this.isAudio = false,
    this.blobUrl,
  });

  bool get isVideo {
    if (isAudio) return false;
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return false;
    final extension = name.substring(dot + 1).toLowerCase();
    return _videoExtensions.contains(extension);
  }
}
