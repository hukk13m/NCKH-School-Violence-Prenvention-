import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_session.dart';
import '../presentation/web_utils/web_utils.dart';

/// Các trường reportType / incidentType / priority / status / riskLevel / aiCategory chứa MÃ
/// (xem core/constants/choice_labels.dart để lấy tên Việt/Anh).
class CaseModel {
  final int id;
  final String reportType;
  /// Mã loại vụ việc; '' = chưa phân loại.
  final String incidentType;
  final String priority;
  final String location;
  final double? latitude;
  final double? longitude;
  final String description;
  final String status;
  final String createdAt;
  final String reporterName;
  final String reporterId;
  final double riskScore;
  final String aiRecommendation;
  final bool isAnonymous;
  final String anonymousCode;
  final double toxicityScore;
  final double sentimentScore;
  final double keywordScore;
  final double frequencyScore;
  final double historyScore;
  final String riskLevel;
  /// Mã loại hành vi AI chọn; '' nếu AI chưa phân loại.
  final String aiCategory;
  final String modelVersion;
  final List<EvidenceModel> evidences;

  // Engine quyết định kiểu Jev
  /// Xác suất của nhãn AI chọn (0-1); null nếu vụ cũ chưa có.
  final double? aiConfidence;
  final bool aiNeedsReview;
  /// Độ chắc của AI về MỨC NGUY CƠ đang hiển thị (0-1); null nếu vụ cũ chưa có.
  final double? aiLevelConfidence;
  /// Xác suất từng mức nguy cơ theo mã, ví dụ {'high': 0.72, 'critical': 0.2, ...}
  final Map<String, double> aiLevelProbabilities;
  /// Xác suất từng nhãn hành vi theo mã, ví dụ {'de_doa': 0.71, 'bao_luc_the_chat': 0.2}
  final Map<String, double> aiProbabilities;
  /// Cờ khẩn cấp: key -> AiFlag(name, prob)
  final Map<String, AiFlag> aiFlags;
  final List<String> aiEscalatedBy;
  final String aiEngine;
  /// pending = AI đang phân tích (chạy nền) | fallback = AI không phản hồi, điểm chỉ ước lượng | done
  final String aiStatus;

  /// Nạn nhân (null nếu không ghi) và người bị phản ánh đã chọn theo tài khoản
  final PersonRef? victim;
  final List<PersonRef> accused;
  /// Tên / biệt danh người bị phản ánh do người báo ghi tay
  final String accusedDescription;

  /// Lời giải thích từng thành phần điểm (T, S, K, F, H) do server tạo; rỗng khi AI chưa có kết quả.
  final Map<String, String> scoreExplanations;

  /// Mức xử lý ([priority]) đã được cán bộ xác nhận chưa; chưa thì là mức tạm (AI / luật từ khóa có thể nâng).
  final bool priorityConfirmed;
  final String priorityConfirmedBy;
  final String priorityConfirmedAt;

  /// Cụm từ khóa nguy cơ hệ thống phát hiện: [{phrase, category, weight}], nặng nhất trước.
  final List<Map<String, dynamic>> keywords;
  /// Cách xác định vụ liên quan khi tính F/H: subject | class | location | none; '' = cách tính cũ
  /// (F: cùng địa điểm 30 ngày, H: số báo cáo trước đó của người báo).
  final String aiContextBasis;
  /// Lịch sử xử lý (mới nhất trước): ghi chú nghiệp vụ, đổi trạng thái, xác nhận mức.
  final List<CaseHistoryEntry> history;
  /// Phân công xử lý hiện hành (nếu đã được điều phối).
  final AssignmentSummary? currentAssignment;
  /// Nhãn cảnh báo: SOS, Urgent, High Risk, Cyberbullying, Needs Review...
  final List<String> alertLabels;

  String explain(String key) =>
      scoreExplanations[key] ?? (aiPending ? 'AI đang phân tích, chưa có giải thích.' : 'Không có giải thích cho vụ này.');

  /// "Trần Văn B (K24-B), "Tuấn lớp 11A" (ghi tay)"; '' nếu không ghi ai.
  String get accusedLabel => [
        ...accused.map((p) => p.label),
        if (accusedDescription.isNotEmpty) '"$accusedDescription" (ghi tay)',
      ].join(', ');

  /// AI chưa có kết quả cho vụ này.
  bool get aiPending => aiStatus == 'pending';

  /// Cần cán bộ xác nhận mức xử lý: vụ còn mở và chưa xác nhận.
  bool get needsConfirmation => !priorityConfirmed && status != 'resolved' && status != 'closed';

  static const _levelRank = {'low': 0, 'medium': 1, 'high': 2, 'critical': 3};
  static int levelRank(String code) => _levelRank[code] ?? 0;

  /// Mức AI gợi ý ('' khi AI chưa có kết quả).
  String get aiSuggestedLevel => aiPending ? '' : riskLevel;

  CaseModel({
    required this.id,
    required this.reportType,
    required this.incidentType,
    required this.priority,
    required this.location,
    this.latitude,
    this.longitude,
    required this.description,
    required this.status,
    required this.createdAt,
    this.reporterName = 'Ẩn danh',
    this.reporterId = '',
    this.riskScore = 0.0,
    this.aiRecommendation = '',
    this.isAnonymous = false,
    this.anonymousCode = '',
    this.toxicityScore = 0.0,
    this.sentimentScore = 0.0,
    this.keywordScore = 0.0,
    this.frequencyScore = 0.0,
    this.historyScore = 0.0,
    this.riskLevel = 'low',
    this.aiCategory = '',
    this.modelVersion = 'svps-severity-v1',
    required this.evidences,
    this.aiConfidence,
    this.aiNeedsReview = false,
    this.aiLevelConfidence,
    this.aiLevelProbabilities = const {},
    this.aiProbabilities = const {},
    this.aiFlags = const {},
    this.aiEscalatedBy = const [],
    this.aiEngine = '',
    this.aiStatus = 'done',
    this.victim,
    this.accused = const [],
    this.accusedDescription = '',
    this.scoreExplanations = const {},
    this.priorityConfirmed = false,
    this.priorityConfirmedBy = '',
    this.priorityConfirmedAt = '',
    this.keywords = const [],
    this.aiContextBasis = '',
    this.history = const [],
    this.currentAssignment,
    this.alertLabels = const [],
  });

  static String _normalizeStatus(String? raw) {
    final v = (raw ?? 'new').trim().toLowerCase().replaceAll(' ', '_');
    return switch (v) {
      'new' => 'new',
      'in_progress' => 'in_progress',
      'escalated' => 'escalated',
      'resolved' => 'resolved',
      'closed' => 'closed',
      _ => 'new',
    };
  }

  static String _normalizePriority(String? raw) {
    final v = (raw ?? 'medium').trim().toLowerCase();
    return switch (v) {
      'low' || 'thấp' => 'low',
      'medium' || 'normal' || 'trung bình' => 'medium',
      'high' || 'cao' => 'high',
      'critical' || 'urgent' || 'khẩn cấp' => 'critical',
      _ => 'medium',
    };
  }

  static String _normalizeReportType(String? raw) {
    final v = (raw ?? 'report').trim().toLowerCase();
    if (v == 'sos') return 'sos';
    if (v == 'staff_report') return 'staff_report';
    return 'report';
  }

  static ({double lat, double lng})? _extractCoords(
    Map<String, dynamic> json,
    String location,
    String description,
  ) {
    final jLat = (json['latitude'] as num?)?.toDouble() ??
        double.tryParse('${json['latitude'] ?? ''}');
    final jLng = (json['longitude'] as num?)?.toDouble() ??
        double.tryParse('${json['longitude'] ?? ''}');
    if (jLat != null && jLng != null) return (lat: jLat, lng: jLng);

    final re = RegExp(r'(-?\d{1,2}\.\d{3,})\s*,\s*(-?\d{1,3}\.\d{3,})');
    for (final text in [location, description]) {
      final m = re.firstMatch(text);
      if (m != null) {
        final lat = double.tryParse(m.group(1)!);
        final lng = double.tryParse(m.group(2)!);
        if (lat != null && lng != null && lat.abs() <= 90 && lng.abs() <= 180) {
          return (lat: lat, lng: lng);
        }
      }
    }
    return null;
  }

  factory CaseModel.fromJson(Map<String, dynamic> json) {
    final rawRisk = (json['risk_score'] ?? json['riskscore']) as num?;
    final locStr = json['location'] as String? ?? '';
    final descStr = json['description'] as String? ?? '';
    final coords = _extractCoords(json, locStr, descStr);
    return CaseModel(
      id: json['id'] as int? ?? 0,
      reportType: _normalizeReportType(json['report_type'] as String?),
      incidentType: json['incident_type'] as String? ?? '',
      priority: _normalizePriority(json['priority'] as String?),
      location: locStr,
      latitude: coords?.lat,
      longitude: coords?.lng,
      description: descStr,
      status: _normalizeStatus(json['status'] as String?),
      createdAt: json['created_at'] as String? ?? '',
      reporterName: json['reporter_name'] as String? ?? 'Ẩn danh',
      reporterId: json['reporter_id']?.toString() ?? '',
      riskScore: rawRisk?.toDouble() ?? 0.0,
      aiRecommendation: json['ai_recommendation'] as String? ?? '',
      isAnonymous: json['is_anonymous'] as bool? ?? false,
      anonymousCode: json['anonymous_code'] as String? ?? '',
      toxicityScore: (json['toxicity_score'] as num?)?.toDouble() ?? 0.0,
      sentimentScore: (json['sentiment_score'] as num?)?.toDouble() ?? 0.0,
      keywordScore: (json['keyword_score'] as num?)?.toDouble() ?? 0.0,
      frequencyScore: (json['frequency_score'] as num?)?.toDouble() ?? 0.0,
      historyScore: (json['history_score'] as num?)?.toDouble() ?? 0.0,
      riskLevel: json['risk_level'] as String? ?? 'low',
      aiCategory: json['ai_category'] as String? ?? '',
      modelVersion: json['model_version'] as String? ?? 'svps-severity-v1',
      evidences: (json['evidences'] as List<dynamic>?)
              ?.map((e) => EvidenceModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      aiConfidence: (json['ai_confidence'] as num?)?.toDouble(),
      aiNeedsReview: json['ai_needs_review'] as bool? ?? false,
      aiLevelConfidence: (json['ai_level_confidence'] as num?)?.toDouble(),
      aiLevelProbabilities: ((json['ai_level_probabilities'] as Map<String, dynamic>?) ?? {})
          .map((k, v) => MapEntry(k, (v as num?)?.toDouble() ?? 0.0)),
      aiProbabilities: ((json['ai_probabilities'] as Map<String, dynamic>?) ?? {})
          .map((k, v) => MapEntry(k, (v as num?)?.toDouble() ?? 0.0)),
      aiFlags: ((json['ai_flags'] as Map<String, dynamic>?) ?? {})
          .map((k, v) => MapEntry(k, AiFlag.fromJson(k, v))),
      aiEscalatedBy: ((json['ai_escalated_by'] as List<dynamic>?) ?? [])
          .map((e) => e.toString())
          .toList(),
      aiEngine: json['ai_engine'] as String? ?? '',
      aiStatus: json['ai_status'] as String? ?? 'done',
      victim: json['victim'] is Map<String, dynamic> ? PersonRef.fromJson(json['victim'] as Map<String, dynamic>) : null,
      accused: ((json['accused'] as List<dynamic>?) ?? [])
          .map((e) => PersonRef.fromJson(e as Map<String, dynamic>))
          .toList(),
      accusedDescription: json['accused_description'] as String? ?? '',
      scoreExplanations: ((json['score_explanations'] ?? json['ai_score_explanations']) as Map<String, dynamic>? ?? {})
          .map((k, v) => MapEntry(k, v.toString())),
      priorityConfirmed: json['priority_confirmed'] as bool? ?? false,
      priorityConfirmedBy: json['priority_confirmed_by'] as String? ?? '',
      priorityConfirmedAt: json['priority_confirmed_at'] as String? ?? '',
      aiContextBasis: json['ai_context_basis'] as String? ?? '',
      keywords: ((json['ai_keywords'] as List<dynamic>?) ?? []).whereType<Map<String, dynamic>>().toList(),
      history: ((json['history'] as List<dynamic>?) ?? [])
          .whereType<Map<String, dynamic>>()
          .map(CaseHistoryEntry.fromJson)
          .toList(),
      currentAssignment: json['current_assignment'] is Map<String, dynamic>
          ? AssignmentSummary.fromJson(json['current_assignment'] as Map<String, dynamic>)
          : null,
      alertLabels: ((json['alert_labels'] as List<dynamic>?) ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

/// Thông tin phân công điều phối hiện tại của một vụ việc.
class AssignmentSummary {
  final int id;
  final int assigneeId;
  final String assigneeName;
  final String assigneeRole;
  final String assigneePortalRole;
  final String status;
  final String assignmentType;
  final String routingReason;
  final bool isActive;
  final String acceptedAt;
  final String slaDeadline;
  final String assignedAt;

  const AssignmentSummary({
    required this.id,
    required this.assigneeId,
    required this.assigneeName,
    this.assigneeRole = '',
    this.assigneePortalRole = '',
    this.status = 'Assigned',
    this.assignmentType = 'manual',
    this.routingReason = '',
    this.isActive = true,
    this.acceptedAt = '',
    this.slaDeadline = '',
    this.assignedAt = '',
  });

  bool get isAccepted => status.toLowerCase() == 'accepted' || acceptedAt.isNotEmpty;

  factory AssignmentSummary.fromJson(Map<String, dynamic> json) => AssignmentSummary(
        id: json['id'] as int? ?? 0,
        assigneeId: json['assignee_id'] as int? ?? 0,
        assigneeName: (json['assignee_name'] ?? '').toString(),
        assigneeRole: (json['assignee_role'] ?? '').toString(),
        assigneePortalRole: (json['assignee_portal_role'] ?? '').toString(),
        status: (json['status'] ?? 'Assigned').toString(),
        assignmentType: (json['assignment_type'] ?? 'manual').toString(),
        routingReason: (json['routing_reason'] ?? '').toString(),
        isActive: json['is_active'] as bool? ?? true,
        acceptedAt: (json['accepted_at'] ?? '').toString(),
        slaDeadline: (json['sla_deadline'] ?? '').toString(),
        assignedAt: (json['assigned_at'] ?? '').toString(),
      );
}

class DispatchCandidate {
  final int id;
  final String fullName;
  final String email;
  final String role;
  final String portalRole;
  final String department;
  final String className;
  final int activeCasesCount;
  final int maxActiveCases;
  final bool isOnDuty;
  final bool sameDepartment;
  final bool sameClass;
  final bool recommended;

  const DispatchCandidate({
    required this.id,
    required this.fullName,
    this.email = '',
    this.role = '',
    this.portalRole = '',
    this.department = '',
    this.className = '',
    this.activeCasesCount = 0,
    this.maxActiveCases = 15,
    this.isOnDuty = true,
    this.sameDepartment = false,
    this.sameClass = false,
    this.recommended = false,
  });

  factory DispatchCandidate.fromJson(Map<String, dynamic> json) => DispatchCandidate(
        id: json['id'] as int? ?? 0,
        fullName: (json['full_name'] ?? '').toString(),
        email: (json['email'] ?? '').toString(),
        role: (json['role'] ?? '').toString(),
        portalRole: (json['portal_role'] ?? '').toString(),
        department: (json['department'] ?? '').toString(),
        className: (json['class_name'] ?? '').toString(),
        activeCasesCount: json['active_cases_count'] as int? ?? 0,
        maxActiveCases: json['max_active_cases'] as int? ?? 15,
        isOnDuty: json['is_on_duty'] as bool? ?? true,
        sameDepartment: json['same_department'] as bool? ?? false,
        sameClass: json['same_class'] as bool? ?? false,
        recommended: json['recommended'] as bool? ?? false,
      );
}

class DispatchCandidatesResult {
  final int? recommendedAssigneeId;
  final int recommendedTier;
  final String recommendedReason;
  final List<DispatchCandidate> teachers;
  final List<DispatchCandidate> counselors;
  final List<DispatchCandidate> studentAffairs;
  final List<DispatchCandidate> admins;

  const DispatchCandidatesResult({
    this.recommendedAssigneeId,
    this.recommendedTier = 1,
    this.recommendedReason = '',
    this.teachers = const [],
    this.counselors = const [],
    this.studentAffairs = const [],
    this.admins = const [],
  });

  factory DispatchCandidatesResult.fromJson(Map<String, dynamic> json) {
    final groups = (json['groups'] as Map<String, dynamic>?) ?? const {};
    List<DispatchCandidate> parseList(String key) =>
        ((groups[key] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(DispatchCandidate.fromJson)
            .toList();

    return DispatchCandidatesResult(
      recommendedAssigneeId: json['recommended_assignee_id'] as int?,
      recommendedTier: json['recommended_tier'] as int? ?? 1,
      recommendedReason: (json['recommended_reason'] ?? '').toString(),
      teachers: parseList('teachers'),
      counselors: parseList('counselors'),
      studentAffairs: parseList('student_affairs'),
      admins: parseList('admins'),
    );
  }
}

class CaseChatMessage {
  final int id;
  final int? senderId;
  final String senderName;
  final String senderRole;
  final String content;
  final String createdAt;

  const CaseChatMessage({
    required this.id,
    this.senderId,
    required this.senderName,
    required this.senderRole,
    required this.content,
    required this.createdAt,
  });

  bool get isStaff => senderRole != 'student';

  factory CaseChatMessage.fromJson(Map<String, dynamic> json) => CaseChatMessage(
        id: json['id'] as int? ?? 0,
        senderId: json['sender_id'] as int?,
        senderName: (json['sender_name'] ?? '').toString(),
        senderRole: (json['sender_role'] ?? 'student').toString(),
        content: (json['content'] ?? '').toString(),
        createdAt: (json['created_at'] ?? '').toString(),
      );
}

class CaseChatThread {
  final String roomName;
  final String counselorName;
  final bool isClosed;
  final List<CaseChatMessage> messages;

  const CaseChatThread({
    this.roomName = '',
    this.counselorName = '',
    this.isClosed = false,
    this.messages = const [],
  });

  factory CaseChatThread.fromJson(Map<String, dynamic> json) {
    final room = (json['room'] as Map<String, dynamic>?) ?? const {};
    final msgs = ((json['messages'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(CaseChatMessage.fromJson)
        .toList();
    return CaseChatThread(
      roomName: (room['room_name'] ?? '').toString(),
      counselorName: (room['counselor_name'] ?? '').toString(),
      isClosed: room['is_closed'] as bool? ?? false,
      messages: msgs,
    );
  }
}

class CounselorInfo {
  final int id;
  final String fullName;
  final String role;
  final String department;

  const CounselorInfo({
    required this.id,
    required this.fullName,
    required this.role,
    this.department = '',
  });

  factory CounselorInfo.fromJson(Map<String, dynamic> json) => CounselorInfo(
        id: json['id'] as int? ?? 0,
        fullName: (json['full_name'] ?? '').toString(),
        role: (json['role'] ?? 'Counselor').toString(),
        department: (json['department'] ?? '').toString(),
      );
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
  final String counselorName;
  final String lastMessage;
  final String lastMessageAt;
  final String anonymousCode;

  const ChatRoomModel({
    required this.id,
    required this.caseId,
    required this.roomName,
    required this.roomType,
    required this.status,
    required this.caseStatus,
    required this.isClosed,
    required this.topic,
    required this.isAnonymous,
    required this.counselorName,
    required this.lastMessage,
    required this.lastMessageAt,
    this.anonymousCode = '',
  });

  factory ChatRoomModel.fromJson(Map<String, dynamic> json) => ChatRoomModel(
        id: json['id'] as int? ?? 0,
        caseId: json['case_id'] as int? ?? 0,
        roomName: (json['room_name'] ?? '').toString(),
        roomType: (json['room_type'] ?? 'case_support').toString(),
        status: (json['status'] ?? 'Active').toString(),
        caseStatus: (json['case_status'] ?? 'New').toString(),
        isClosed: json['is_closed'] as bool? ?? false,
        topic: (json['topic'] ?? '').toString(),
        isAnonymous: json['is_anonymous'] as bool? ?? false,
        counselorName: (json['counselor_name'] ?? '').toString(),
        lastMessage: (json['last_message'] ?? '').toString(),
        lastMessageAt: (json['last_message_at'] ?? '').toString(),
        anonymousCode: (json['anonymous_code'] ?? '').toString(),
      );
}

class CounselingStartResult {
  final ChatRoomModel room;
  final List<CaseChatMessage> messages;

  const CounselingStartResult({required this.room, required this.messages});
}

class PlacePrediction {
  final String placeId;
  final String description;
  final String mainText;
  final String secondaryText;
  final double? lat;
  final double? lng;

  const PlacePrediction({
    required this.placeId,
    required this.description,
    this.mainText = '',
    this.secondaryText = '',
    this.lat,
    this.lng,
  });

  factory PlacePrediction.fromJson(Map<String, dynamic> json) => PlacePrediction(
        placeId: (json['place_id'] ?? '').toString(),
        description: (json['description'] ?? '').toString(),
        mainText: (json['main_text'] ?? '').toString(),
        secondaryText: (json['secondary_text'] ?? '').toString(),
        lat: (json['lat'] as num?)?.toDouble(),
        lng: (json['lng'] as num?)?.toDouble(),
      );
}

/// Một dòng lịch sử xử lý vụ việc.
class CaseHistoryEntry {
  final String action;
  final String description;
  final String user;
  final String createdAt;

  const CaseHistoryEntry({required this.action, this.description = '', this.user = '', this.createdAt = ''});

  factory CaseHistoryEntry.fromJson(Map<String, dynamic> json) => CaseHistoryEntry(
        action: json['action'] as String? ?? '',
        description: json['description'] as String? ?? '',
        user: json['user'] as String? ?? '',
        createdAt: json['created_at'] as String? ?? '',
      );
}

/// Một người dùng được chọn làm nạn nhân / người bị phản ánh (chỉ có tên, lớp, vai trò).
class PersonRef {
  final int id;
  final String name;
  final String className;
  final String role;

  const PersonRef({required this.id, required this.name, this.className = '', this.role = ''});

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

class AiFlag {
  final String key;
  final String name;
  final double prob;

  const AiFlag({required this.key, required this.name, required this.prob});

  factory AiFlag.fromJson(String key, dynamic v) {
    if (v is Map<String, dynamic>) {
      return AiFlag(
        key: key,
        name: v['name'] as String? ?? key,
        prob: (v['prob'] as num?)?.toDouble() ?? 0.0,
      );
    }
    return AiFlag(key: key, name: key, prob: (v as num?)?.toDouble() ?? 0.0);
  }
}

class EvidenceModel {
  final int id;
  final String fileName;
  final String fileType;
  final String fileUrl;

  EvidenceModel({
    required this.id,
    required this.fileName,
    required this.fileType,
    required this.fileUrl,
  });

  factory EvidenceModel.fromJson(Map<String, dynamic> json) {
    return EvidenceModel(
      id: json['id'] as int? ?? 0,
      fileName: json['file_name'] as String? ?? '',
      fileType: json['file_type'] as String? ?? '',
      fileUrl: json['file_url'] as String? ?? '',
    );
  }
}

class CaseService {
  final String baseUrl;

  CaseService({String? baseUrl})
      : baseUrl = baseUrl ?? '${ApiEndpoints.baseUrl}/api/cases';

  final ApiSession _session = ApiSession.instance;

  /// Gửi phản ánh. Người báo do server lấy từ token; anonymous = true thì không gắn người báo.
  Future<CaseModel> submitReport({
    required String description,
    required String location,
    required String reportType,
    String incidentType = '', // '' = để AI nhận diện
    required String priority,
    bool anonymous = false,
    double? latitude,
    double? longitude,
    List<UploadedFile> files = const [],
    PersonRef? victim,
    List<PersonRef> accused = const [],
    String accusedDescription = '',
  }) async {
    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl/create/'))
      ..headers.addAll(_session.headers())
      ..fields['description'] = description
      ..fields['location'] = location
      ..fields['report_type'] = reportType
      ..fields['incident_type'] = incidentType
      ..fields['priority'] = priority
      ..fields['anonymous'] = anonymous ? 'true' : 'false'
      ..fields['is_anonymous'] = anonymous ? 'true' : 'false'
      ..fields['accused_description'] = accusedDescription.trim();
    if (latitude != null && longitude != null) {
      request.fields['latitude'] = latitude.toStringAsFixed(7);
      request.fields['longitude'] = longitude.toStringAsFixed(7);
    }
    if (!anonymous && _session.userId != null) {
      request.fields['user_id'] = _session.userId!;
    }
    if (victim != null) request.fields['victim_id'] = '${victim.id}';
    if (accused.isNotEmpty) request.fields['accused_ids'] = accused.map((p) => p.id).join(',');

    for (final file in files) {
      if (file.bytes != null) {
        request.files.add(http.MultipartFile.fromBytes('files', file.bytes!, filename: file.name));
      } else if (file.path != null && file.path!.isNotEmpty) {
        request.files.add(await http.MultipartFile.fromPath('files', file.path!, filename: file.name));
      }
    }

    final response = await http.Response.fromStream(
        await request.send().timeout(const Duration(minutes: 2)));
    _session.checkAuth(response);
    final data = _decode(response);
    if (response.statusCode == 201 || response.statusCode == 200) {
      return CaseModel.fromJson(data['case'] as Map<String, dynamic>);
    }
    throw Exception(data['error'] as String? ?? 'Gửi báo cáo thất bại');
  }

  /// Tìm người theo tên để chọn làm nạn nhân / người bị phản ánh (cần ít nhất 2 ký tự).
  Future<List<PersonRef>> searchPeople(String query) async {
    final q = query.trim();
    if (q.length < 2) return const [];
    final uri = Uri.parse('${ApiEndpoints.baseUrl}/api/users/search/').replace(queryParameters: {'q': q});
    final response = await http.get(uri, headers: _session.headers()).timeout(ApiSession.timeout);
    _session.checkAuth(response);
    if (response.statusCode != 200) return const [];
    final list = _decode(response)['results'] as List<dynamic>? ?? [];
    return list.map((e) => PersonRef.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Tra cứu tiến độ hồ sơ ẩn danh bằng mã ANON-xxxx (không cần đăng nhập).
  Future<CaseModel> trackAnonymousCase(String anonymousCode) async {
    final code = anonymousCode.trim().toUpperCase();
    if (code.isEmpty) {
      throw Exception('Vui lòng nhập mã theo dõi ẩn danh (VD: ANON-XXXX).');
    }
    final response = await http
        .get(Uri.parse('$baseUrl/track/${Uri.encodeComponent(code)}/'))
        .timeout(ApiSession.timeout);
    final data = _decode(response);
    if (response.statusCode != 200) {
      throw Exception(data['error'] as String? ?? 'Không tìm thấy hồ sơ với mã $code');
    }
    return CaseModel.fromJson(data['case'] as Map<String, dynamic>);
  }

  /// Bổ sung thêm thông tin / chứng cứ vào hồ sơ ẩn danh đã gửi (không cần đăng nhập).
  Future<CaseModel> supplementAnonymousCase({
    required String anonymousCode,
    required String note,
    List<UploadedFile> files = const [],
  }) async {
    final code = anonymousCode.trim().toUpperCase();
    if (code.isEmpty) {
      throw Exception('Thiếu mã theo dõi ẩn danh.');
    }
    final uri = Uri.parse('$baseUrl/track/${Uri.encodeComponent(code)}/supplement/');
    http.Response response;
    if (files.isNotEmpty) {
      final req = http.MultipartRequest('POST', uri)..fields['note'] = note.trim();
      for (final file in files) {
        if (file.bytes != null) {
          req.files.add(http.MultipartFile.fromBytes('files', file.bytes!, filename: file.name));
        } else if (file.path != null && file.path!.isNotEmpty) {
          req.files.add(await http.MultipartFile.fromPath('files', file.path!, filename: file.name));
        }
      }
      response = await http.Response.fromStream(await req.send().timeout(const Duration(minutes: 2)));
    } else {
      response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'note': note.trim()}),
          )
          .timeout(ApiSession.timeout);
    }
    final data = _decode(response);
    if (response.statusCode != 200) {
      throw Exception(data['error'] as String? ?? 'Không thể bổ sung thông tin');
    }
    return CaseModel.fromJson(data['case'] as Map<String, dynamic>);
  }

  /// Gợi ý địa điểm qua backend proxy Goong / Nominatim (`/api/places/autocomplete`).
  Future<List<PlacePrediction>> searchPlaces(String input, {int limit = 5}) async {
    final q = input.trim();
    if (q.length < 2) return const [];
    final uri = Uri.parse('${ApiEndpoints.baseUrl}/api/places/autocomplete')
        .replace(queryParameters: {'input': q, 'limit': '$limit'});
    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return const [];
      final list = (_decode(response)['predictions'] as List<dynamic>?) ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(PlacePrediction.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Lấy toạ độ chi tiết của place_id Goong (`/api/places/detail`).
  Future<({double lat, double lng, String address})?> resolvePlaceDetail(
    String placeId,
  ) async {
    if (placeId.trim().isEmpty) return null;
    final uri = Uri.parse('${ApiEndpoints.baseUrl}/api/places/detail')
        .replace(queryParameters: {'place_id': placeId.trim()});
    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return null;
      final res = _decode(response)['result'];
      if (res is! Map<String, dynamic>) return null;
      final lat = (res['lat'] as num?)?.toDouble();
      final lng = (res['lng'] as num?)?.toDouble();
      if (lat == null || lng == null) return null;
      return (
        lat: lat,
        lng: lng,
        address: (res['formatted_address'] ?? '').toString(),
      );
    } catch (_) {
      return null;
    }
  }

  /// Dịch toạ độ GPS sang địa chỉ dễ đọc (`/api/places/reverse`).
  Future<String?> reverseGeocode(double lat, double lng) async {
    final uri = Uri.parse('${ApiEndpoints.baseUrl}/api/places/reverse')
        .replace(queryParameters: {'lat': '$lat', 'lng': '$lng'});
    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return null;
      final res = _decode(response)['result'];
      if (res is Map<String, dynamic>) {
        final addr = (res['formatted_address'] ?? '').toString().trim();
        return addr.isEmpty ? null : addr;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Danh sách vụ việc người đang đăng nhập được xem (server lọc theo token).
  Future<List<CaseModel>> fetchCases() async {
    final response = await http
        .get(Uri.parse('$baseUrl/list/'), headers: _session.headers())
        .timeout(ApiSession.timeout);
    _session.checkAuth(response);
    if (response.statusCode != 200) {
      throw Exception(_decode(response)['error'] as String? ?? 'Không thể tải danh sách báo cáo');
    }
    final list = _decode(response)['cases'] as List<dynamic>? ?? [];
    return list.map((e) => CaseModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Đổi trạng thái kèm ghi chú nghiệp vụ (server lưu vào lịch sử vụ).
  /// Đổi trạng thái (kèm ghi chú). Trả về hồ sơ mới từ server (có lịch sử xử lý), hoặc null nếu thất bại.
  Future<CaseModel?> updateCaseStatus(int caseId, String status, {String note = ''}) async {
    final response = await http
        .post(Uri.parse('$baseUrl/$caseId/status/'),
            headers: _session.headers(json: true),
            body: jsonEncode({
              'status': status,
              'note': note,
              if (_session.userId != null) 'actor_id': _session.userId,
            }))
        .timeout(ApiSession.timeout);
    _session.checkAuth(response);
    if (response.statusCode != 200) return null;
    final data = _decode(response)['case'];
    return data is Map<String, dynamic> ? CaseModel.fromJson(data) : null;
  }

  /// Cán bộ xác nhận / đổi mức xử lý (và loại hành vi). Hạ thấp hơn mức AI gợi ý thì server bắt ghi lý do.
  /// Lỗi kiểm tra dữ liệu ném Exception với thông báo của server.
  Future<CaseModel> reviewCase(int caseId, {required String level, String? incidentType, String note = ''}) async {
    final response = await http
        .post(Uri.parse('$baseUrl/$caseId/review/'),
            headers: _session.headers(json: true),
            body: jsonEncode({
              'level': level,
              if (incidentType != null && incidentType.isNotEmpty) 'incident_type': incidentType,
              'note': note,
              if (_session.userId != null) 'reviewer_id': _session.userId,
            }))
        .timeout(ApiSession.timeout);
    _session.checkAuth(response);
    final data = _decode(response);
    if (response.statusCode != 200) {
      throw Exception(data['error'] as String? ?? 'Không xác nhận được mức xử lý');
    }
    return CaseModel.fromJson(data['case'] as Map<String, dynamic>);
  }

  /// AI đúng bao nhiêu so với người duyệt (xem backend cases/review.py: accuracy).
  Future<Map<String, dynamic>> fetchAiAccuracy() async {
    final response = await http
        .get(Uri.parse('${ApiEndpoints.baseUrl}/api/ai/accuracy/'), headers: _session.headers())
        .timeout(ApiSession.timeout);
    _session.checkAuth(response);
    if (response.statusCode != 200) return const {};
    return _decode(response);
  }

  /// Lấy danh sách ứng viên điều phối kèm số vụ đang phụ trách & gợi ý tự động.
  Future<DispatchCandidatesResult> fetchDispatchCandidates(int caseId) async {
    final uri = Uri.parse('$baseUrl/dispatch/candidates/')
        .replace(queryParameters: {'case_id': '$caseId'});
    final response = await http.get(uri, headers: _session.headers()).timeout(ApiSession.timeout);
    _session.checkAuth(response);
    final data = _decode(response);
    if (response.statusCode != 200) {
      throw Exception(data['error'] as String? ?? 'Không tải được danh sách điều phối');
    }
    return DispatchCandidatesResult.fromJson(data);
  }

  /// Cán bộ được giao bấm xác nhận tiếp nhận xử lý hồ sơ.
  Future<CaseModel> acceptCase(int caseId) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/$caseId/accept/'),
          headers: _session.headers(json: true),
          body: jsonEncode({}),
        )
        .timeout(ApiSession.timeout);
    _session.checkAuth(response);
    final data = _decode(response);
    if (response.statusCode != 200) {
      throw Exception(data['error'] as String? ?? 'Không thể tiếp nhận hồ sơ');
    }
    return CaseModel.fromJson(data['case'] as Map<String, dynamic>);
  }

  /// Admin / Phòng CTSV phân công hoặc điều phối lại cán bộ xử lý.
  Future<CaseModel> assignCase(
    int caseId, {
    int? assigneeId,
    bool auto = false,
    String note = '',
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/$caseId/assign/'),
          headers: _session.headers(json: true),
          body: jsonEncode({
            'assignee_id': ?assigneeId,
            if (auto) 'auto': true,
            if (note.trim().isNotEmpty) 'note': note.trim(),
          }),
        )
        .timeout(ApiSession.timeout);
    _session.checkAuth(response);
    final data = _decode(response);
    if (response.statusCode != 200) {
      throw Exception(data['error'] as String? ?? 'Không thể điều phối vụ việc');
    }
    return CaseModel.fromJson(data['case'] as Map<String, dynamic>);
  }

  /// Chuyển tuyến vụ việc lên Tư vấn viên / Phòng CTSV / Admin kèm lý do.
  Future<CaseModel> escalateCase(
    int caseId, {
    required String targetRole,
    int? assigneeId,
    required String note,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/$caseId/escalate/'),
          headers: _session.headers(json: true),
          body: jsonEncode({
            'target_role': targetRole,
            'assignee_id': ?assigneeId,
            'note': note.trim(),
          }),
        )
        .timeout(ApiSession.timeout);
    _session.checkAuth(response);
    final data = _decode(response);
    if (response.statusCode != 200) {
      throw Exception(data['error'] as String? ?? 'Không thể chuyển tuyến vụ việc');
    }
    return CaseModel.fromJson(data['case'] as Map<String, dynamic>);
  }

  /// Lấy danh sách Chuyên viên tâm lý đang trực.
  Future<List<CounselorInfo>> fetchCounselors() async {
    try {
      final response = await http
          .get(
            Uri.parse('${ApiEndpoints.baseUrl}/api/communications/counselors/'),
            headers: _session.headers(),
          )
          .timeout(ApiSession.timeout);
      if (response.statusCode != 200) return const [];
      final list = (_decode(response)['counselors'] as List<dynamic>?) ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(CounselorInfo.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Danh sách phòng chat tư vấn theo tài khoản hoặc mã ẩn danh ANON-xxxx.
  Future<List<ChatRoomModel>> fetchChatRooms({
    String? userId,
    String? anonymousCode,
  }) async {
    final params = <String, String>{};
    final uid = (userId ?? _session.userId ?? '').trim();
    if (uid.isNotEmpty && (anonymousCode ?? '').trim().isEmpty) {
      params['user_id'] = uid;
    }
    if (anonymousCode != null && anonymousCode.trim().isNotEmpty) {
      params['anonymous_code'] = anonymousCode.trim().toUpperCase();
    }
    final uri = Uri.parse('${ApiEndpoints.baseUrl}/api/communications/rooms/')
        .replace(queryParameters: params.isEmpty ? null : params);
    final response = await http
        .get(uri, headers: _session.headers())
        .timeout(ApiSession.timeout);
    _session.checkAuth(response);
    if (response.statusCode != 200) return const [];
    final list = (_decode(response)['rooms'] as List<dynamic>?) ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(ChatRoomModel.fromJson)
        .toList();
  }

  /// Mở phiên tư vấn mới với Chuyên viên tâm lý (hỗ trợ ẩn danh hoặc công khai).
  Future<CounselingStartResult> startCounselingSession({
    required String topic,
    String? initialMessage,
    bool isAnonymous = true,
    int? counselorId,
  }) async {
    final response = await http
        .post(
          Uri.parse('${ApiEndpoints.baseUrl}/api/communications/counseling/start/'),
          headers: _session.headers(json: true),
          body: jsonEncode({
            'topic': topic,
            'initial_message': (initialMessage ?? '').trim(),
            'is_anonymous': isAnonymous,
            if (!isAnonymous && _session.userId != null && _session.userId!.isNotEmpty)
              'user_id': _session.userId,
            if (counselorId != null) 'counselor_id': counselorId,
          }),
        )
        .timeout(ApiSession.timeout);
    _session.checkAuth(response);
    final data = _decode(response);
    if (response.statusCode != 201 && response.statusCode != 200) {
      throw Exception(data['error'] as String? ?? 'Không thể mở phiên tư vấn');
    }
    final room = ChatRoomModel.fromJson(
      (data['room'] as Map<String, dynamic>?) ?? const {},
    );
    final msgs = ((data['messages'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(CaseChatMessage.fromJson)
        .toList();
    return CounselingStartResult(room: room, messages: msgs);
  }

  /// Tải lịch sử tin nhắn giữa cán bộ và học sinh trong phòng hỗ trợ của vụ việc.
  Future<CaseChatThread> fetchCaseChat(int caseId, {String? anonymousCode}) async {
    final params = <String, String>{};
    if (anonymousCode != null && anonymousCode.trim().isNotEmpty) {
      params['anonymous_code'] = anonymousCode.trim().toUpperCase();
    } else if (_session.userId != null && _session.userId!.isNotEmpty) {
      params['user_id'] = _session.userId!;
    }
    final uri = Uri.parse('${ApiEndpoints.baseUrl}/api/communications/chat/$caseId/')
        .replace(queryParameters: params.isEmpty ? null : params);
    final response = await http
        .get(uri, headers: _session.headers())
        .timeout(ApiSession.timeout);
    _session.checkAuth(response);
    final data = _decode(response);
    if (response.statusCode != 200) {
      throw Exception(data['error'] as String? ?? 'Không tải được cuộc trò chuyện');
    }
    return CaseChatThread.fromJson(data);
  }

  /// Gửi tin nhắn trong phòng hỗ trợ của vụ việc (hỗ trợ cả cán bộ, sinh viên và mã ẩn danh).
  Future<CaseChatMessage> sendCaseChatMessage(
    int caseId,
    String content, {
    String? anonymousCode,
  }) async {
    final response = await http
        .post(
          Uri.parse('${ApiEndpoints.baseUrl}/api/communications/chat/$caseId/send/'),
          headers: _session.headers(json: true),
          body: jsonEncode({
            'content': content.trim(),
            if (_session.userId != null &&
                _session.userId!.isNotEmpty &&
                (anonymousCode ?? '').trim().isEmpty)
              'sender_id': _session.userId,
            if (anonymousCode != null && anonymousCode.trim().isNotEmpty)
              'anonymous_code': anonymousCode.trim().toUpperCase(),
          }),
        )
        .timeout(ApiSession.timeout);
    _session.checkAuth(response);
    final data = _decode(response);
    if (response.statusCode != 201 && response.statusCode != 200) {
      throw Exception(data['error'] as String? ?? 'Không gửi được tin nhắn');
    }
    return CaseChatMessage.fromJson(data['message'] as Map<String, dynamic>);
  }

  static Map<String, dynamic> _decode(http.Response response) {
    try {
      return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      return {'error': 'Máy chủ trả về dữ liệu không hợp lệ (mã ${response.statusCode})'};
    }
  }
}

/// Hàng đợi SOS offline trên trình duyệt (lưu vào localStorage khi mất mạng và gửi lại khi có kết nối).
class OfflineSosQueueService {
  OfflineSosQueueService._();
  static final OfflineSosQueueService instance = OfflineSosQueueService._();

  List<Map<String, dynamic>> _readAll() {
    final raw = getOfflineSosQueueWeb();
    if (raw == null || raw.trim().isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.whereType<Map<String, dynamic>>().toList();
    } catch (_) {
      return [];
    }
  }

  int get pendingCount => _readAll().length;

  void enqueue({
    required String description,
    required String location,
    required bool anonymous,
    double? latitude,
    double? longitude,
  }) {
    final list = _readAll();
    list.add({
      'description': description,
      'location': location,
      'anonymous': anonymous,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      'created_at': DateTime.now().toIso8601String(),
    });
    saveOfflineSosQueueWeb(jsonEncode(list));
  }

  Future<int> flush(CaseService caseService) async {
    final list = _readAll();
    if (list.isEmpty) return 0;
    final remaining = <Map<String, dynamic>>[];
    int sentCount = 0;
    for (final item in list) {
      try {
        await caseService.submitReport(
          description: (item['description'] ?? 'SOS KHẨN CẤP').toString(),
          location: (item['location'] ?? 'Khuôn viên UEL').toString(),
          reportType: 'SOS',
          incidentType: 'bao_luc_the_chat',
          priority: 'critical',
          anonymous: item['anonymous'] as bool? ?? true,
          latitude: (item['latitude'] as num?)?.toDouble(),
          longitude: (item['longitude'] as num?)?.toDouble(),
        );
        sentCount++;
      } catch (_) {
        remaining.add(item);
      }
    }
    saveOfflineSosQueueWeb(jsonEncode(remaining));
    return sentCount;
  }
}

class UploadedFile {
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
}
