import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_session.dart';

/// Các trường reportType / incidentType / priority / status / riskLevel / aiCategory chứa MÃ
/// (xem core/constants/choice_labels.dart để lấy tên Việt/Anh).
class CaseModel {
  final int id;
  final String reportType;
  /// Mã loại vụ việc; '' = chưa phân loại.
  final String incidentType;
  final String priority;
  final String location;
  final String description;
  final String status;
  final String createdAt;
  final String reporterName;
  final String reporterId;
  final double riskScore;
  final String aiRecommendation;
  final bool isAnonymous;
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

  String explain(String key) =>
      scoreExplanations[key] ?? (aiPending ? 'AI đang phân tích, chưa có giải thích.' : 'Không có giải thích cho vụ này.');

  /// "Trần Văn B (K24-B), "Tuấn lớp 11A" (ghi tay)"; '' nếu không ghi ai.
  String get accusedLabel => [
        ...accused.map((p) => p.label),
        if (accusedDescription.isNotEmpty) '"$accusedDescription" (ghi tay)',
      ].join(', ');

  bool get hasPeople => victim != null || accused.isNotEmpty || accusedDescription.isNotEmpty;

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
    required this.description,
    required this.status,
    required this.createdAt,
    this.reporterName = 'Ẩn danh',
    this.reporterId = '',
    this.riskScore = 0.5,
    this.aiRecommendation = '',
    this.isAnonymous = false,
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
  });

  /// Bản sao chỉ đổi trạng thái (giữ nguyên toàn bộ dữ liệu AI).
  CaseModel copyWithStatus(String newStatus) => CaseModel(
        id: id,
        reportType: reportType,
        incidentType: incidentType,
        priority: priority,
        location: location,
        description: description,
        status: newStatus,
        createdAt: createdAt,
        reporterName: reporterName,
        reporterId: reporterId,
        riskScore: riskScore,
        aiRecommendation: aiRecommendation,
        isAnonymous: isAnonymous,
        toxicityScore: toxicityScore,
        sentimentScore: sentimentScore,
        keywordScore: keywordScore,
        frequencyScore: frequencyScore,
        historyScore: historyScore,
        riskLevel: riskLevel,
        aiCategory: aiCategory,
        modelVersion: modelVersion,
        evidences: evidences,
        aiConfidence: aiConfidence,
        aiNeedsReview: aiNeedsReview,
        aiLevelConfidence: aiLevelConfidence,
        aiLevelProbabilities: aiLevelProbabilities,
        aiProbabilities: aiProbabilities,
        aiFlags: aiFlags,
        aiEscalatedBy: aiEscalatedBy,
        aiEngine: aiEngine,
        aiStatus: aiStatus,
        victim: victim,
        accused: accused,
        accusedDescription: accusedDescription,
        scoreExplanations: scoreExplanations,
        priorityConfirmed: priorityConfirmed,
        priorityConfirmedBy: priorityConfirmedBy,
        priorityConfirmedAt: priorityConfirmedAt,
        keywords: keywords,
        aiContextBasis: aiContextBasis,
        history: history,
      );

  factory CaseModel.fromJson(Map<String, dynamic> json) {
    return CaseModel(
      id: json['id'] as int? ?? 0,
      reportType: json['report_type'] as String? ?? 'report',
      incidentType: json['incident_type'] as String? ?? '',
      priority: json['priority'] as String? ?? 'medium',
      location: json['location'] as String? ?? '',
      description: json['description'] as String? ?? '',
      status: json['status'] as String? ?? 'new',
      createdAt: json['created_at'] as String? ?? '',
      reporterName: json['reporter_name'] as String? ?? 'Ẩn danh',
      reporterId: json['reporter_id'] as String? ?? '',
      riskScore: (json['risk_score'] as num?)?.toDouble() ?? 0.45,
      aiRecommendation: json['ai_recommendation'] as String? ?? '',
      isAnonymous: json['is_anonymous'] as bool? ?? false,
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
      scoreExplanations: ((json['ai_score_explanations'] as Map<String, dynamic>?) ?? {})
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
    );
  }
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
      ..fields['accused_description'] = accusedDescription.trim();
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
            headers: _session.headers(json: true), body: jsonEncode({'status': status, 'note': note}))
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

  static Map<String, dynamic> _decode(http.Response response) {
    try {
      return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      return {'error': 'Máy chủ trả về dữ liệu không hợp lệ (mã ${response.statusCode})'};
    }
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
