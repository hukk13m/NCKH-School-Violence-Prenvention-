import '../../data/case_service.dart';
import '../../../../core/localization/app_language.dart';
import 'package:flutter/material.dart';

/// Models for Incident & Explainable AI analysis according to Proposal
class AdminIncidentModel {
  final String id;
  final String reporterName;
  final bool isAnonymous;
  final String incidentType;
  final String location;
  final String description;
  final List<String> flaggedKeywords;
  final DateTime createdAt;
  String status; // 'New', 'In Progress', 'Resolved', 'Escalated', 'Closed'
  final double toxicityScore; // T
  final double sentimentScore; // S
  final double keywordScore; // K
  final double frequencyScore; // F
  final double historyScore; // H
  final String aiRationale;
  final List<String> evidenceThumbnails;
  String? interventionNotes;
  final double? explicitRiskScore;

  AdminIncidentModel({
    required this.id,
    required this.reporterName,
    required this.isAnonymous,
    required this.incidentType,
    required this.location,
    required this.description,
    required this.flaggedKeywords,
    required this.createdAt,
    required this.status,
    required this.toxicityScore,
    required this.sentimentScore,
    required this.keywordScore,
    required this.frequencyScore,
    required this.historyScore,
    required this.aiRationale,
    this.evidenceThumbnails = const [],
    this.interventionNotes,
    this.explicitRiskScore,
  });

  /// Formula from Proposal Section 5.2.3:
  /// RiskScore = 0.35*T + 0.20*S + 0.15*K + 0.15*F + 0.15*H
  double get riskScore =>
      explicitRiskScore ??
      ((0.35 * toxicityScore) +
      (0.20 * sentimentScore) +
      (0.15 * keywordScore) +
      (0.15 * frequencyScore) +
      (0.15 * historyScore));

  String get riskLevel {
    final s = riskScore;
    if (s >= 0.80) return 'Khẩn cấp';
    if (s >= 0.65) return 'Nguy cơ cao';
    if (s >= 0.35) return 'Trung bình';
    return 'Thấp';
  }

  Color get riskColor {
    final s = riskScore;
    if (s >= 0.80) return const Color(0xFFEF4444); // Crimson Red
    if (s >= 0.65) return const Color(0xFFF97316); // Amber Orange
    if (s >= 0.35) return const Color(0xFFF59E0B); // Warm Gold
    return const Color(0xFF10B981); // Emerald Green
  }
}

class TeacherAdminDashboard extends StatefulWidget {
  final VoidCallback onCreateReportPressed;
  final String userFullName;
  final String userRole;
  final String userDepartment;
  final String userId;
  final bool isAdmin;
  final void Function(String caseId)? onSelectCase;

  const TeacherAdminDashboard({
    super.key,
    required this.onCreateReportPressed,
    required this.userFullName,
    required this.userRole,
    required this.userDepartment,
    this.userId = '',
    this.isAdmin = false,
    this.onSelectCase,
  });

  @override
  State<TeacherAdminDashboard> createState() => _TeacherAdminDashboardState();
}

class _TeacherAdminDashboardState extends State<TeacherAdminDashboard> {
  String _selectedFilterTab = 'Tất cả';
  String _searchQuery = '';
  String _selectedTimeRange = 'Tất cả';
  String _selectedCategory = 'Tất cả';
  String _selectedStatus = 'Tất cả';
  String _selectedRiskLevel = 'Tất cả';
  String? _selectedMonthKey; // 'YYYY-MM' or null
  int _currentPage = 1;
  static const int _rowsPerPage = 50;

  bool _isLoading = false;
  final CaseService _caseService = CaseService();
  late List<AdminIncidentModel> _incidents;

  AppStrings get s => AppLanguage.instance.s;

  @override
  void initState() {
    super.initState();
    AppLanguage.instance.localeNotifier.addListener(_onLocaleChanged);
    _incidents = [];
    _fetchRealIncidents();
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    AppLanguage.instance.localeNotifier.removeListener(_onLocaleChanged);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant TeacherAdminDashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId || oldWidget.isAdmin != widget.isAdmin) {
      _fetchRealIncidents();
    }
  }

  Future<void> _fetchRealIncidents() async {
    setState(() => _isLoading = true);
    try {
      final cases = await _caseService.fetchCases(
        userId: widget.userId,
        role: widget.isAdmin ? 'admin' : 'teacher',
      );
      if (mounted) {
        setState(() {
          _incidents = cases.map(_mapCaseToIncident).toList();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  AdminIncidentModel _mapCaseToIncident(CaseModel c) {
    final rScore = c.riskScore > 0 ? c.riskScore : 0.45;
    final toxic = c.toxicityScore > 0 ? c.toxicityScore : (rScore * 1.05).clamp(0.0, 1.0);
    final sent = c.sentimentScore > 0 ? c.sentimentScore : (rScore * 0.95).clamp(0.0, 1.0);
    final keyw = c.keywordScore > 0 ? c.keywordScore : rScore;
    final freq = c.frequencyScore > 0 ? c.frequencyScore : (rScore * 0.90).clamp(0.0, 1.0);
    final hist = c.historyScore > 0 ? c.historyScore : 0.0;

    return AdminIncidentModel(
      id: 'CASE-#${c.id.toString().padLeft(4, "0")}',
      reporterName: c.reporterName.isNotEmpty ? c.reporterName : (c.isAnonymous ? 'Ẩn danh' : 'Học sinh / Sinh viên'),
      isAnonymous: c.isAnonymous,
      incidentType: c.incidentType,
      location: c.location.isNotEmpty ? c.location : 'Khuôn viên trường học',
      description: c.description,
      flaggedKeywords: _extractKeywords(c.description, c.incidentType),
      createdAt: DateTime.tryParse(c.createdAt) ?? DateTime.now(),
      status: c.status,
      toxicityScore: toxic,
      sentimentScore: sent,
      keywordScore: keyw,
      frequencyScore: freq,
      historyScore: hist,
      aiRationale: c.aiRecommendation.isNotEmpty
          ? c.aiRecommendation
          : 'Hệ thống AI ghi nhận rủi ro $rScore dựa trên loại vi phạm ${c.incidentType} và nội dung phản ánh.',
      evidenceThumbnails: c.evidences.map((e) => e.fileName).toList(),
      interventionNotes: null,
      explicitRiskScore: rScore,
    );
  }

  List<String> _extractKeywords(String desc, String type) {
    final keywords = <String>[];
    final wordsToCheck = [
      'bạo lực', 'đe dọa', 'cô lập', 'chửi bới', 'đánh nhau', 'xúc phạm',
      'tẩy chay', 'gian lận', 'cheating', 'violence', 'bullying', 'abuse',
      'theft', 'vandalism', 'cyberbullying', 'physical violence'
    ];
    final lower = '$desc $type'.toLowerCase();
    for (final w in wordsToCheck) {
      if (lower.contains(w) && !keywords.contains(w)) {
        keywords.add(w);
      }
    }
    if (keywords.isEmpty && type.isNotEmpty) {
      keywords.add(type);
    }
    return keywords;
  }

  // Multi-dimensional filtering logic
  List<AdminIncidentModel> get _filteredIncidents {
    final now = DateTime.now();

    return _incidents.where((item) {
      // 1. Time range filter
      if (_selectedTimeRange == 'Hôm nay') {
        if (item.createdAt.year != now.year ||
            item.createdAt.month != now.month ||
            item.createdAt.day != now.day) {
          return false;
        }
      } else if (_selectedTimeRange == '7 ngày qua') {
        if (now.difference(item.createdAt).inDays > 7) return false;
      } else if (_selectedTimeRange == '30 ngày qua') {
        if (now.difference(item.createdAt).inDays > 30) return false;
      } else if (_selectedTimeRange == 'Học kỳ 1 (T9/2026 - T10/2026)' ||
                 _selectedTimeRange == 'Học kỳ 1') {
        if (!(item.createdAt.year == 2026 && item.createdAt.month >= 9)) return false;
      } else if (_selectedTimeRange == 'Học kỳ 2 (T1/2026 - T8/2026)' ||
                 _selectedTimeRange == 'Học kỳ 2') {
        if (!(item.createdAt.year == 2026 && item.createdAt.month >= 1 && item.createdAt.month <= 8)) {
          return false;
        }
      } else if (_selectedTimeRange == 'Năm 2025 (T11/2025 - T12/2025)') {
        if (item.createdAt.year != 2025) return false;
      }

      // 2. Specific Month bar click filter
      if (_selectedMonthKey != null) {
        final key = '${item.createdAt.year}-${item.createdAt.month.toString().padLeft(2, '0')}';
        if (key != _selectedMonthKey) return false;
      }

      // 3. Category filter
      if (_selectedCategory != 'Tất cả') {
        final viType = _formatIncidentTypeVi(item.incidentType);
        if (viType != _selectedCategory && item.incidentType != _selectedCategory) {
          return false;
        }
      }

      // 4. Status filter
      if (_selectedStatus != 'Tất cả') {
        if (_selectedStatus == 'Mới tiếp nhận' && item.status != 'New') return false;
        if (_selectedStatus == 'Đang thụ lý' && item.status != 'In Progress') return false;
        if (_selectedStatus == 'Đã giải quyết' && item.status != 'Resolved') return false;
      }

      // 5. Risk Level filter
      if (_selectedRiskLevel != 'Tất cả') {
        if (_selectedRiskLevel.startsWith('Khẩn cấp') && item.riskScore < 0.80) return false;
        if (_selectedRiskLevel.startsWith('Nguy cơ cao') &&
            (item.riskScore < 0.65 || item.riskScore >= 0.80)) return false;
        if (_selectedRiskLevel.startsWith('Trung bình') &&
            (item.riskScore < 0.35 || item.riskScore >= 0.65)) return false;
        if (_selectedRiskLevel.startsWith('Thấp') && item.riskScore >= 0.35) return false;
      }

      // 6. Quick Tab filter
      if (_selectedFilterTab == 'Khẩn cấp / SOS' && item.riskScore < 0.80) {
        return false;
      }
      if (_selectedFilterTab == 'Cyberbullying' &&
          !item.incidentType.toLowerCase().contains('cyber') &&
          !item.incidentType.toLowerCase().contains('mạng') &&
          !item.incidentType.toLowerCase().contains('trực tuyến')) {
        return false;
      }
      if (_selectedFilterTab == 'Đang xử lý' && item.status != 'In Progress') {
        return false;
      }
      if (_selectedFilterTab == 'Đã giải quyết' && item.status != 'Resolved') {
        return false;
      }

      // 7. Search query
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final viType = _formatIncidentTypeVi(item.incidentType).toLowerCase();
        final match = item.id.toLowerCase().contains(q) ||
            item.description.toLowerCase().contains(q) ||
            item.location.toLowerCase().contains(q) ||
            item.incidentType.toLowerCase().contains(q) ||
            viType.contains(q) ||
            item.reporterName.toLowerCase().contains(q);
        if (!match) return false;
      }

      return true;
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  void _resetAllFilters() {
    setState(() {
      _selectedFilterTab = 'Tất cả';
      _searchQuery = '';
      _selectedTimeRange = 'Tất cả';
      _selectedCategory = 'Tất cả';
      _selectedStatus = 'Tất cả';
      _selectedRiskLevel = 'Tất cả';
      _selectedMonthKey = null;
      _currentPage = 1;
    });
  }

  bool get _isFilterActive {
    return _selectedFilterTab != 'Tất cả' ||
        _searchQuery.isNotEmpty ||
        _selectedTimeRange != 'Tất cả' ||
        _selectedCategory != 'Tất cả' ||
        _selectedStatus != 'Tất cả' ||
        _selectedRiskLevel != 'Tất cả' ||
        _selectedMonthKey != null;
  }

  List<String> get _availableCategories {
    final setCats = <String>{};
    for (final inc in _incidents) {
      final name = _formatIncidentTypeVi(inc.incidentType);
      if (name.isNotEmpty) setCats.add(name);
    }
    final sorted = setCats.toList()..sort();
    return ['Tất cả', ...sorted];
  }

  @override
  Widget build(BuildContext context) {
    final totalCount = _incidents.length;
    final urgentCount = _incidents.where((i) => i.riskScore >= 0.80).length;
    final highRiskCount = _incidents
        .where((i) => i.riskScore >= 0.65 && i.riskScore < 0.80)
        .length;
    final newCount = _incidents.where((i) => i.status == 'New').length;
    final inProgressCount =
        _incidents.where((i) => i.status == 'In Progress').length;
    final resolvedCount =
        _incidents.where((i) => i.status == 'Resolved').length;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Top Greeting & Quick Action Header
              _buildTopBanner(),
              const SizedBox(height: 24),

              // 2. Risk & Volume KPI Metric Cards (Tổng các vụ, Khẩn cấp, Nguy cơ, Đang xử lý, Đã giải quyết)
              _buildKpiMetrics(
                totalCount: totalCount,
                urgentCount: urgentCount,
                highRiskCount: highRiskCount,
                newCount: newCount,
                inProgressCount: inProgressCount,
                resolvedCount: resolvedCount,
              ),
              const SizedBox(height: 24),

              // 3. Visual Analytics (Sơ đồ xu hướng 12 tháng, Cơ cấu Danh mục & Ma trận rủi ro)
              _buildVisualAnalytics(),
              const SizedBox(height: 24),

              // 4. Incident Priority Queue Table with Explainable AI & Multi-Filter Bar
              _buildIncidentQueueSection(),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Top Banner
  // ---------------------------------------------------------------------------
  Widget _buildTopBanner() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      s.isVi ? 'TRUNG TÂM GIÁM SÁT AN TOÀN HỌC ĐƯỜNG' : 'CAMPUS SAFETY MONITORING CENTER',
                      style: const TextStyle(
                        color: Color(0xFF0F2942),
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        s.isVi ? 'ĐỒNG BỘ DỮ LIỆU' : 'DATA SYNCED',
                        style: const TextStyle(
                          color: Color(0xFF059669),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Kính chào ${widget.userFullName} (${widget.userRole} • ${widget.userDepartment})',
                  style: const TextStyle(
                    color: Color(0xFF1E293B),
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          ElevatedButton(
            onPressed: widget.onCreateReportPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F2942),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              s.isVi ? 'Tạo phản ánh mới' : 'Record Incident',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // KPI Metrics (5 Cards including Total Cases)
  // ---------------------------------------------------------------------------
  Widget _buildKpiMetrics({
    required int totalCount,
    required int urgentCount,
    required int highRiskCount,
    required int newCount,
    required int inProgressCount,
    required int resolvedCount,
  }) {
    final resolutionRate = totalCount > 0 ? ((resolvedCount / totalCount) * 100).toInt() : 0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 900;
        final cardWidth = isNarrow
            ? (constraints.maxWidth - 12) / 2
            : (constraints.maxWidth - 48) / 5;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _kpiCard(
              title: s.isVi ? 'Tổng số vụ việc' : 'Total Cases',
              subtitle: s.isVi ? 'Toàn bộ hồ sơ ghi nhận' : 'All recorded cases',
              value: '$totalCount',
              color: const Color(0xFF033877), // Navy
              width: cardWidth,
            ),
            _kpiCard(
              title: s.isVi ? 'Khẩn cấp / SOS' : 'Critical / SOS',
              subtitle: s.isVi ? 'Nguy cơ nghiêm trọng >= 80%' : 'Urgent action required',
              value: '$urgentCount',
              color: const Color(0xFFEF4444), // Red
              width: cardWidth,
            ),
            _kpiCard(
              title: s.isVi ? 'Nguy cơ cao' : 'High Risk',
              subtitle: s.isVi ? 'Rủi ro AI 65% - 79%' : 'Risk score >= 65%',
              value: '$highRiskCount',
              color: const Color(0xFFF97316), // Orange
              width: cardWidth,
            ),
            _kpiCard(
              title: s.isVi ? 'Đang thụ lý' : 'In Progress',
              subtitle: s.isVi ? 'Đang tiến hành can thiệp' : 'Active review',
              value: '$inProgressCount',
              color: const Color(0xFF0284C7), // Blue
              width: cardWidth,
            ),
            _kpiCard(
              title: s.isVi ? 'Đã giải quyết' : 'Resolved',
              subtitle: s.isVi ? '$resolutionRate% tỷ lệ hoàn tất' : '$resolutionRate% completed',
              value: '$resolvedCount',
              color: const Color(0xFF10B981), // Green
              width: cardWidth,
            ),
          ],
        );
      },
    );
  }

  Widget _kpiCard({
    required String title,
    required String subtitle,
    required String value,
    required Color color,
    required double width,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Visual Analytics (Charts: Monthly Timeline + Category Breakdown + Severity)
  // ---------------------------------------------------------------------------
  Widget _buildVisualAnalytics() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with Title & Reset indicator
          Row(
            children: [
              Container(
                width: 4,
                height: 22,
                decoration: BoxDecoration(
                  color: const Color(0xFF033877),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.isVi
                          ? 'BÁO CÁO PHÂN TÍCH TỔNG QUAN & SƠ ĐỒ DỮ LIỆU'
                          : 'COMPREHENSIVE ANALYTICS & VISUAL METRICS',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF033877),
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.isVi
                          ? 'Thống kê phân bổ theo thời gian 12 tháng, cơ cấu danh mục vi phạm và phân tầng rủi ro'
                          : '12-Month incident volume trends, category breakdowns, and risk severity matrix',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              if (_selectedMonthKey != null)
                TextButton.icon(
                  onPressed: () => setState(() => _selectedMonthKey = null),
                  icon: const Icon(Icons.close_rounded, size: 16, color: Color(0xFFE85D26)),
                  label: Text(
                    'Bỏ lọc tháng $_selectedMonthKey',
                    style: const TextStyle(color: Color(0xFFE85D26), fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),

          // 1. Biểu đồ Cột Xu Hướng 12 Tháng (Interactive Monthly Column Chart)
          _buildMonthlyTimelineChart(),
          const SizedBox(height: 26),

          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 22),

          // 2. Hai khối: Cơ cấu Danh mục Vi phạm & Phân tầng Nguy cơ
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 850;
              if (isNarrow) {
                return Column(
                  children: [
                    _buildCategoryBreakdownSection(),
                    const SizedBox(height: 24),
                    _buildSeverityMatrixSection(),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 6, child: _buildCategoryBreakdownSection()),
                  const SizedBox(width: 28),
                  Expanded(flex: 5, child: _buildSeverityMatrixSection()),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 1. Biểu đồ Cột Xu Hướng 12 Tháng (Monthly Column Chart)
  // ---------------------------------------------------------------------------
  Widget _buildMonthlyTimelineChart() {
    // Generate the 12 months from 2025-11 to 2026-10
    final months = [
      (2025, 11, 'T11/25'),
      (2025, 12, 'T12/25'),
      (2026, 1, 'T01/26'),
      (2026, 2, 'T02/26'),
      (2026, 3, 'T03/26'),
      (2026, 4, 'T04/26'),
      (2026, 5, 'T05/26'),
      (2026, 6, 'T06/26'),
      (2026, 7, 'T07/26'),
      (2026, 8, 'T08/26'),
      (2026, 9, 'T09/26'),
      (2026, 10, 'T10/26'),
    ];

    final monthCounts = <String, int>{};
    for (final inc in _incidents) {
      final key = '${inc.createdAt.year}-${inc.createdAt.month.toString().padLeft(2, '0')}';
      monthCounts[key] = (monthCounts[key] ?? 0) + 1;
    }

    int maxCount = 1;
    for (final m in months) {
      final key = '${m.$1}-${m.$2.toString().padLeft(2, '0')}';
      final c = monthCounts[key] ?? 0;
      if (c > maxCount) maxCount = c;
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                s.isVi ? 'Biểu đồ diễn biến vụ việc theo 12 tháng (11/2025 - 10/2026)' : '12-Month Incident Trend Analysis',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1E293B),
                ),
              ),
              Text(
                s.isVi ? 'Bấm vào cột tháng để lọc chi tiết' : 'Click bar to filter month',
                style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontStyle: FontStyle.italic),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Chart Bars Area
          SizedBox(
            height: 165,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: months.map((m) {
                final key = '${m.$1}-${m.$2.toString().padLeft(2, '0')}';
                final count = monthCounts[key] ?? 0;
                final isSelected = _selectedMonthKey == key;
                final heightFactor = maxCount > 0 ? (count / maxCount) : 0.0;
                final barHeight = (heightFactor * 95).clamp(8.0, 95.0);

                return Expanded(
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        if (_selectedMonthKey == key) {
                          _selectedMonthKey = null;
                        } else {
                          _selectedMonthKey = key;
                        }
                      });
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          // Count badge above bar
                          Text(
                            '$count',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                              color: isSelected ? const Color(0xFFE85D26) : const Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(height: 5),

                          // Vertical Column Bar
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            height: barHeight,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: isSelected
                                    ? [const Color(0xFFE85D26), const Color(0xFFF97316)]
                                    : count >= 15
                                        ? [const Color(0xFF033877), const Color(0xFF0284C7)]
                                        : [const Color(0xFF38BDF8), const Color(0xFF93C5FD)],
                              ),
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: const Color(0xFFE85D26).withValues(alpha: 0.35),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ]
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Month label below bar
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            decoration: BoxDecoration(
                              color: isSelected ? const Color(0xFFE85D26) : Colors.transparent,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              m.$3,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                color: isSelected ? Colors.white : const Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2. Cơ cấu Danh mục Vi phạm (Category Breakdown Section)
  // ---------------------------------------------------------------------------
  Widget _buildCategoryBreakdownSection() {
    if (_incidents.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text('Đang tải dữ liệu từ Database...', style: TextStyle(color: Color(0xFF64748B), fontSize: 13)),
      );
    }

    final counts = <String, int>{};
    for (final inc in _incidents) {
      final t = _formatIncidentTypeVi(inc.incidentType);
      counts[t] = (counts[t] ?? 0) + 1;
    }

    final sorted = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final total = _incidents.length;

    final categoryColors = [
      const Color(0xFF0284C7), // Blue
      const Color(0xFFEF4444), // Red
      const Color(0xFFF59E0B), // Amber
      const Color(0xFF8B5CF6), // Purple
      const Color(0xFF10B981), // Emerald
      const Color(0xFFEC4899), // Pink
      const Color(0xFF06B6D4), // Cyan
      const Color(0xFF64748B), // Slate
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              s.isVi ? 'Cơ cấu danh mục vi phạm' : 'Incident Category Breakdown',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1E293B),
              ),
            ),
            if (_selectedCategory != 'Tất cả')
              InkWell(
                onTap: () => setState(() => _selectedCategory = 'Tất cả'),
                child: const Text(
                  'Xem tất cả',
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF0284C7), fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),

        ...List.generate(sorted.length, (i) {
          final entry = sorted[i];
          final ratio = total > 0 ? entry.value / total : 0.0;
          final color = categoryColors[i % categoryColors.length];
          final isSelected = _selectedCategory == entry.key;

          return InkWell(
            onTap: () {
              setState(() {
                if (_selectedCategory == entry.key) {
                  _selectedCategory = 'Tất cả';
                } else {
                  _selectedCategory = entry.key;
                }
              });
            },
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: isSelected ? color.withValues(alpha: 0.10) : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: isSelected ? Border.all(color: color, width: 1.2) : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          entry.key,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                            color: isSelected ? const Color(0xFF0F2942) : const Color(0xFF334155),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '${entry.value} vụ',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isSelected ? color : const Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '${(ratio * 100).toStringAsFixed(1)}%',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: ratio,
                      backgroundColor: const Color(0xFFF1F5F9),
                      valueColor: AlwaysStoppedAnimation<Color>(color),
                      minHeight: 5,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 3. Phân tầng Nguy cơ & Ma trận Xử lý (Severity & Status Matrix)
  // ---------------------------------------------------------------------------
  Widget _buildSeverityMatrixSection() {
    final total = _incidents.isEmpty ? 1 : _incidents.length;
    final urgent = _incidents.where((i) => i.riskScore >= 0.80).length;
    final high = _incidents.where((i) => i.riskScore >= 0.65 && i.riskScore < 0.80).length;
    final medium = _incidents.where((i) => i.riskScore >= 0.35 && i.riskScore < 0.65).length;
    final low = _incidents.where((i) => i.riskScore < 0.35).length;

    final resolved = _incidents.where((i) => i.status == 'Resolved').length;
    final inProgress = _incidents.where((i) => i.status == 'In Progress').length;
    final newCases = _incidents.where((i) => i.status == 'New').length;

    final uPct = (urgent / total * 100).toInt();
    final hPct = (high / total * 100).toInt();
    final mPct = (medium / total * 100).toInt();
    final lPct = (low / total * 100).toInt();

    final resolutionRate = ((resolved / total) * 100).toInt();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.isVi ? 'Phân tầng rủi ro & Tiến độ xử lý' : 'Risk Severity & Resolution Progress',
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: Color(0xFF1E293B),
          ),
        ),
        const SizedBox(height: 14),

        // Multi-segmented Severity Bar
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tỷ lệ phân tầng nguy cơ AI (Risk Score)',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 16,
                  child: Row(
                    children: [
                      Expanded(flex: urgent > 0 ? urgent : 1, child: Container(color: const Color(0xFFEF4444))),
                      Expanded(flex: high > 0 ? high : 1, child: Container(color: const Color(0xFFF97316))),
                      Expanded(flex: medium > 0 ? medium : 1, child: Container(color: const Color(0xFFF59E0B))),
                      Expanded(flex: low > 0 ? low : 1, child: Container(color: const Color(0xFF10B981))),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  _LegendItem(color: const Color(0xFFEF4444), label: 'Khẩn cấp: $urgent ($uPct%)'),
                  _LegendItem(color: const Color(0xFFF97316), label: 'Nguy cơ cao: $high ($hPct%)'),
                  _LegendItem(color: const Color(0xFFF59E0B), label: 'Trung bình: $medium ($mPct%)'),
                  _LegendItem(color: const Color(0xFF10B981), label: 'Thấp: $low ($lPct%)'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Resolution Summary Gauge Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Tỷ lệ giải quyết hồ sơ vụ việc',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
                  ),
                  Text(
                    '$resolutionRate%',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFF10B981)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: resolutionRate / 100.0,
                  backgroundColor: const Color(0xFFE2E8F0),
                  valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF10B981)),
                  minHeight: 8,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('• Đã giải quyết: $resolved vụ', style: const TextStyle(fontSize: 11.5, color: Color(0xFF047857), fontWeight: FontWeight.w700)),
                  Text('• Đang xử lý: $inProgress vụ', style: const TextStyle(fontSize: 11.5, color: Color(0xFF0284C7), fontWeight: FontWeight.w700)),
                  Text('• Chờ tiếp nhận: $newCases vụ', style: const TextStyle(fontSize: 11.5, color: Color(0xFF7C3AED), fontWeight: FontWeight.w700)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 4. Incident Priority Queue Section with Multi-Filter Toolbar
  // ---------------------------------------------------------------------------
  Widget _buildIncidentQueueSection() {
    final list = _filteredIncidents;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Section Title & Search Input
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 22,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE85D26), // Coral
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.isVi
                          ? 'Danh sách vụ việc ưu tiên (${list.length} / ${_incidents.length} từ Database)'
                          : 'Priority Incident Queue (${list.length} / ${_incidents.length} from DB)',
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF033877),
                      ),
                    ),
                  ],
                ),
                const Spacer(),

                // Search Input
                SizedBox(
                  width: 280,
                  height: 38,
                  child: TextField(
                    onChanged: (val) => setState(() => _searchQuery = val),
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      hintText: s.searchHint,
                      hintStyle: const TextStyle(fontSize: 12.5),
                      prefixIcon: const Icon(Icons.search_rounded,
                          size: 18, color: Color(0xFF64748B)),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 16),
                              onPressed: () => setState(() => _searchQuery = ''),
                            )
                          : null,
                      contentPadding: EdgeInsets.zero,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Multi-Dimensional Filter Dropdowns Toolbar
          _buildMultiFilterToolbar(),
          const SizedBox(height: 10),

          // Quick Filter Tab Pills
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(
              spacing: 8,
              children: [
                'Tất cả',
                'Khẩn cấp / SOS',
                'Cyberbullying',
                'Đang xử lý',
                'Đã giải quyết',
              ].map((tab) {
                final isSelected = _selectedFilterTab == tab;
                return ChoiceChip(
                  label: Text(tab),
                  selected: isSelected,
                  onSelected: (_) => setState(() => _selectedFilterTab = tab),
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? Colors.white : const Color(0xFF475569),
                  ),
                  selectedColor: const Color(0xFF033877),
                  backgroundColor: const Color(0xFFF1F5F9),
                  side: BorderSide.none,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),

          const Divider(height: 1, color: Color(0xFFE2E8F0)),
          if (_isLoading)
            const LinearProgressIndicator(
              minHeight: 3,
              backgroundColor: Color(0xFFE2E8F0),
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF033877)),
            ),

          // Incident List / Table
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Column(
                  children: [
                    const Icon(Icons.search_off_rounded, size: 42, color: Color(0xFF94A3B8)),
                    const SizedBox(height: 10),
                    const Text(
                      'Không tìm thấy vụ việc nào phù hợp với bộ lọc hiện tại.',
                      style: TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                    ),
                    if (_isFilterActive) ...[
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _resetAllFilters,
                        icon: const Icon(Icons.refresh_rounded, size: 16),
                        label: const Text('Đặt lại tất cả bộ lọc'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF033877),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            )
          else ...[
            Builder(
              builder: (context) {
                final totalPages = (list.length / _rowsPerPage).ceil();
                final safePage = _currentPage > totalPages && totalPages > 0 ? totalPages : _currentPage;
                final startIndex = (safePage - 1) * _rowsPerPage;
                final pagedList = list.skip(startIndex).take(_rowsPerPage).toList();
                final endIndex = (startIndex + pagedList.length);

                return Column(
                  children: [
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: pagedList.length,
                      separatorBuilder: (ctx, idx) =>
                          const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      itemBuilder: (context, index) {
                        final item = pagedList[index];
                        return _buildIncidentRow(item);
                      },
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Hiển thị ${list.isEmpty ? 0 : startIndex + 1} - $endIndex trong tổng số ${list.length} vụ việc (50 dòng / trang)',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          Row(
                            children: [
                              OutlinedButton(
                                onPressed: safePage > 1
                                    ? () => setState(() => _currentPage = safePage - 1)
                                    : null,
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  foregroundColor: const Color(0xFF033877),
                                  side: BorderSide(
                                    color: safePage > 1 ? const Color(0xFF033877) : const Color(0xFFCBD5E1),
                                  ),
                                ),
                                child: const Text('Trang trước'),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                child: Text(
                                  'Trang $safePage / ${totalPages > 0 ? totalPages : 1}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF033877),
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              OutlinedButton(
                                onPressed: safePage < totalPages
                                    ? () => setState(() => _currentPage = safePage + 1)
                                    : null,
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  foregroundColor: const Color(0xFF033877),
                                  side: BorderSide(
                                    color: safePage < totalPages ? const Color(0xFF033877) : const Color(0xFFCBD5E1),
                                  ),
                                ),
                                child: const Text('Trang sau'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Multi-Dimensional Filter Toolbar
  // ---------------------------------------------------------------------------
  Widget _buildMultiFilterToolbar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          // 1. Time Range Dropdown
          _filterDropdown(
            label: s.isVi ? 'Thời gian' : 'Time',
            icon: Icons.calendar_today_rounded,
            value: _selectedTimeRange,
            items: const [
              'Tất cả',
              'Hôm nay',
              '7 ngày qua',
              '30 ngày qua',
              'Học kỳ 1 (T9/2026 - T10/2026)',
              'Học kỳ 2 (T1/2026 - T8/2026)',
              'Năm 2025 (T11/2025 - T12/2025)',
            ],
            onChanged: (val) => setState(() => _selectedTimeRange = val ?? 'Tất cả'),
          ),

          // 2. Category Dropdown
          _filterDropdown(
            label: s.isVi ? 'Danh mục' : 'Category',
            icon: Icons.category_rounded,
            value: _selectedCategory,
            items: _availableCategories,
            onChanged: (val) => setState(() => _selectedCategory = val ?? 'Tất cả'),
          ),

          // 3. Status Dropdown
          _filterDropdown(
            label: s.isVi ? 'Trạng thái' : 'Status',
            icon: Icons.flag_rounded,
            value: _selectedStatus,
            items: const ['Tất cả', 'Mới tiếp nhận', 'Đang thụ lý', 'Đã giải quyết'],
            onChanged: (val) => setState(() => _selectedStatus = val ?? 'Tất cả'),
          ),

          // 4. Risk Level Dropdown
          _filterDropdown(
            label: s.isVi ? 'Mức độ rủi ro' : 'Risk Level',
            icon: Icons.shield_rounded,
            value: _selectedRiskLevel,
            items: const [
              'Tất cả',
              'Khẩn cấp (>= 80%)',
              'Nguy cơ cao (65% - 79%)',
              'Trung bình (35% - 64%)',
              'Thấp (< 35%)',
            ],
            onChanged: (val) => setState(() => _selectedRiskLevel = val ?? 'Tất cả'),
          ),

          // 5. Reset Filter Button
          if (_isFilterActive)
            OutlinedButton.icon(
              onPressed: _resetAllFilters,
              icon: const Icon(Icons.filter_alt_off_rounded, size: 15, color: Color(0xFFE85D26)),
              label: const Text(
                'Đặt lại',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFE85D26)),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFFFDBA74)),
                backgroundColor: const Color(0xFFFFF7ED),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _filterDropdown({
    required String label,
    required IconData icon,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    // Ensure value is in items
    final safeValue = items.contains(value) ? value : items.first;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: const Color(0xFF033877)),
          const SizedBox(width: 6),
          Text(
            '$label: ',
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)),
          ),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: safeValue,
              isDense: true,
              style: const TextStyle(
                color: Color(0xFF0F2942),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
              icon: const Icon(Icons.arrow_drop_down_rounded, color: Color(0xFF033877), size: 20),
              items: items.map((item) {
                return DropdownMenuItem(
                  value: item,
                  child: Text(item, overflow: TextOverflow.ellipsis),
                );
              }).toList(),
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }

  String _formatIncidentTypeVi(String type) {
    if (type.contains('Bạo lực') ||
        type.contains('Phá hoại') ||
        type.contains('Bắt nạt') ||
        type.contains('Trầm cảm') ||
        type.contains('Gian lận') ||
        type.contains('Quấy rối') ||
        type.contains('Mất an ninh') ||
        type.contains('Tín hiệu') ||
        type.contains('cầu cứu') ||
        type.contains('khẩn cấp')) {
      return type;
    }
    final lower = type.toLowerCase().trim();
    if (lower.contains('physical') || lower.contains('violence')) return 'Bạo lực học đường & Đe dọa thể chất';
    if (lower.contains('cyber')) return 'Bắt nạt trên mạng & Xúc phạm danh dự';
    if (lower.contains('bullying')) return 'Bắt nạt học đường';
    if (lower.contains('verbal') || lower.contains('abuse')) return 'Xúc phạm danh dự & Lăng mạ';
    if (lower.contains('isolation')) return 'Cô lập & Tẩy chay xã hội';
    if (lower.contains('vandalism')) return 'Phá hoại tài sản công & Cơ sở vật chất';
    if (lower.contains('theft')) return 'Trộm cắp tài sản';
    if (lower.contains('cheat')) return 'Gian lận thi cử & Vi phạm học thuật';
    if (lower.contains('sos') || lower.contains('emergency')) return 'Tín hiệu cầu cứu khẩn cấp (SOS)';
    return type.isNotEmpty ? type : 'Vi phạm quy chế học đường';
  }

  String _formatDescriptionVi(String desc, String type) {
    if (desc.startsWith('Detailed report #') || desc.contains('The student experienced uncomfortable situations')) {
      final viType = _formatIncidentTypeVi(type);
      return 'Hồ sơ ghi nhận vụ việc về hành vi $viType tại trường. Người báo cáo phản ánh tình huống bị ảnh hưởng tâm lý và đề nghị can thiệp xác minh.';
    }
    return desc;
  }

  Widget _buildIncidentRow(AdminIncidentModel item) {
    final viType = _formatIncidentTypeVi(item.incidentType);
    final viDesc = _formatDescriptionVi(item.description, item.incidentType);

    return InkWell(
      onTap: () {
        if (widget.onSelectCase != null) {
          widget.onSelectCase!(item.id);
        } else {
          _openIncidentDetailDialog(item);
        }
      },
      hoverColor: const Color(0xFFF8FAFC),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9), width: 1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Code, Type Badge, Reporter, Status, Timestamp
            Row(
              children: [
                Text(
                  item.id,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F2942),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    viType,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: item.isAnonymous
                        ? const Color(0xFFFAF5FF)
                        : const Color(0xFFF0F9FF),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: item.isAnonymous ? const Color(0xFFE9D5FF) : const Color(0xFFBAE6FD),
                    ),
                  ),
                  child: Text(
                    item.isAnonymous ? 'Ẩn danh' : item.reporterName,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: item.isAnonymous ? const Color(0xFF7E22CE) : const Color(0xFF0369A1),
                    ),
                  ),
                ),
                const Spacer(),
                _statusBadge(item.status),
                const SizedBox(width: 12),
                Text(
                  _formatTimestamp(item.createdAt),
                  style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Description Body
            Text(
              viDesc,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                color: Color(0xFF334155),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 10),

            // Footer Row: Location, Evidence, Risk Level capsule, Action
            Row(
              children: [
                const Icon(Icons.location_on_outlined, size: 14, color: Color(0xFF64748B)),
                const SizedBox(width: 4),
                Text(
                  item.location.isNotEmpty ? item.location : 'Khuôn viên trường học',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
                if (item.evidenceThumbnails.isNotEmpty) ...[
                  const SizedBox(width: 14),
                  const Icon(Icons.attach_file_rounded, size: 14, color: Color(0xFF64748B)),
                  const SizedBox(width: 3),
                  Text(
                    '${item.evidenceThumbnails.length} minh chứng',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                ],
                const Spacer(),
                // Risk Badge Pill
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: item.riskColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.shield_outlined, size: 12, color: item.riskColor),
                      const SizedBox(width: 4),
                      Text(
                        '${item.riskLevel} (${item.riskScore.toStringAsFixed(2)})',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: item.riskColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                const Icon(Icons.chevron_right_rounded, size: 18, color: Color(0xFF94A3B8)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusBadge(String status) {
    Color bg;
    Color fg;
    String label = status;

    switch (status) {
      case 'New':
        bg = const Color(0xFFEFF6FF);
        fg = const Color(0xFF1D4ED8);
        label = s.isVi ? 'Mới tiếp nhận' : 'New';
        break;
      case 'In Progress':
        bg = const Color(0xFFFFFBEB);
        fg = const Color(0xFFB45309);
        label = s.isVi ? 'Đang thụ lý' : 'In Progress';
        break;
      case 'Resolved':
        bg = const Color(0xFFECFDF5);
        fg = const Color(0xFF047857);
        label = s.isVi ? 'Đã giải quyết' : 'Resolved';
        break;
      case 'Closed':
        bg = const Color(0xFFF1F5F9);
        fg = const Color(0xFF475569);
        label = s.isVi ? 'Đã đóng hồ sơ' : 'Closed';
        break;
      case 'Escalated':
        bg = const Color(0xFFFAF5FF);
        fg = const Color(0xFF7E22CE);
        label = s.isVi ? 'Đã chuyển cấp' : 'Escalated';
        break;
      default:
        bg = const Color(0xFFF1F5F9);
        fg = const Color(0xFF475569);
        label = status;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }

  String _formatTimestamp(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 60) return '${diff.inMinutes} phút trước';
    if (diff.inHours < 24) return '${diff.inHours} giờ trước';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} $h:$min';
  }

  // ---------------------------------------------------------------------------
  // Case Detail & Explainable AI Dialog (Modal)
  // ---------------------------------------------------------------------------
  void _openIncidentDetailDialog(AdminIncidentModel item) {
    final notesController =
        TextEditingController(text: item.interventionNotes ?? '');
    String currentStatus = item.status;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: Container(
                width: 780,
                constraints: const BoxConstraints(maxHeight: 700),
                padding: const EdgeInsets.all(26),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Dialog Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: item.riskColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: item.riskColor.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.shield_rounded,
                                  size: 16, color: item.riskColor),
                              const SizedBox(width: 6),
                              Text(
                                '${item.riskLevel.toUpperCase()} (RiskScore: ${item.riskScore.toStringAsFixed(2)})',
                                style: TextStyle(
                                  color: item.riskColor,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          item.id,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF033877),
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Scrollable content
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. Basic info card
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: const Color(0xFFE2E8F0)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.info_outline_rounded,
                                          size: 16, color: Color(0xFF033877)),
                                      const SizedBox(width: 6),
                                      const Text(
                                        'Thông tin phản ánh & Minh chứng số',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: Color(0xFF033877),
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        'Ghi nhận: ${_formatTimestamp(item.createdAt)}',
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: Color(0xFF64748B)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Loại vi phạm: ${item.incidentType}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                      color: Color(0xFF1E293B),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Vị trí / Kênh diễn ra: ${item.location}',
                                    style: const TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF475569)),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Nội dung tố giác chi tiết:',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                        color: Color(0xFF64748B)),
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                          color: const Color(0xFFE2E8F0)),
                                    ),
                                    child: Text(
                                      item.description,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        height: 1.5,
                                        color: Color(0xFF1E293B),
                                      ),
                                    ),
                                  ),
                                  if (item.evidenceThumbnails.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      children: item.evidenceThumbnails
                                          .map((ev) => Chip(
                                                avatar: const Icon(
                                                    Icons.file_present_rounded,
                                                    size: 15),
                                                label: Text(ev,
                                                    style: const TextStyle(
                                                        fontSize: 11.5)),
                                                backgroundColor: Colors.white,
                                                side: const BorderSide(
                                                    color: Color(0xFFCBD5E1)),
                                              ))
                                          .toList(),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),

                            // 2. Explainable AI (XAI) Analysis Breakdown
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0FDF4), // Soft Mint
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: const Color(0xFFBBF7D0)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.auto_awesome,
                                          size: 16, color: Color(0xFF16A34A)),
                                      const SizedBox(width: 6),
                                      const Text(
                                        'Bóc tách Phân tích AI (Explainable AI - XAI)',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                          color: Color(0xFF166534),
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        'Formula: 0.35T + 0.20S + 0.15K + 0.15F + 0.15H',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.green.shade800,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),

                                  // AI 5 component breakdown with Explainable Evidence
                                  _xaiIndicator(
                                      'T - Độ độc hại / Đe dọa (Toxicity/Threat)',
                                      item.toxicityScore,
                                      0.35,
                                      'Mô hình PhoBERT NLP: ${(item.toxicityScore * 100).toStringAsFixed(2)}% xác suất độc hại (${item.toxicityScore <= 0.20 ? "An toàn, chuẩn mực" : item.toxicityScore <= 0.50 ? "Bức xúc nhẹ" : "Cảnh báo công kích/đe dọa"})'),
                                  const SizedBox(height: 6),
                                  _xaiIndicator(
                                      'S - Mức độ nghiêm trọng (Severity)',
                                      item.sentimentScore,
                                      0.20,
                                      'Mô hình Phân loại Nghiêm trọng: ${(item.sentimentScore * 100).toStringAsFixed(2)}% (${item.sentimentScore <= 0.35 ? "Mức thấp, việc học đường thường" : item.sentimentScore <= 0.65 ? "Mức trung bình, cần theo dõi" : "Mức cao, hành vi nghiêm trọng"})'),
                                  const SizedBox(height: 6),
                                  _xaiIndicator(
                                      'K - Từ khóa nguy cơ cao (Keyword Severity)',
                                      item.keywordScore,
                                      0.15,
                                      'Đối sánh Từ điển SVPS: ${item.keywordScore == 0.0 ? "Không có từ khóa vi phạm (0.0)" : item.keywordScore <= 0.3 ? "Khớp từ khóa cảnh báo thông thường (${item.keywordScore.toStringAsFixed(2)})" : item.keywordScore <= 0.7 ? "Khớp từ khóa vi phạm nội quy/cô lập (${item.keywordScore.toStringAsFixed(2)})" : "Khớp từ khóa nguy cấp trực tiếp (${item.keywordScore.toStringAsFixed(2)})"}'),
                                  const SizedBox(height: 6),
                                  _xaiIndicator(
                                      'F - Tần suất lặp lại (Frequency)',
                                      item.frequencyScore,
                                      0.15,
                                      'Tần suất tại cùng địa điểm: F = min(${(item.frequencyScore / 0.2).round()} × 0.2, 1.0) = ${item.frequencyScore.toStringAsFixed(2)} (${(item.frequencyScore / 0.2).round()} vụ việc trong 30 ngày qua)'),
                                  const SizedBox(height: 6),
                                  _xaiIndicator(
                                      s.isVi
                                          ? 'H - Mức độ ảnh hưởng tích lũy (Cumulative Impact)'
                                          : 'H - Cumulative Victimization Impact',
                                      item.historyScore,
                                      0.15,
                                      'Tiền sử vi phạm: ${item.historyScore == 0.0 ? "H = 0.0 (Chưa từng có tiền sử hoặc báo cáo ẩn danh)" : item.historyScore < 1.0 ? "H = min(${(item.historyScore / 0.2).round()} × 0.2, 1.0) = ${item.historyScore.toStringAsFixed(2)} (${(item.historyScore / 0.2).round()} vụ liên quan trước đây)" : "H = 1.0 (MỨC TỐI ĐA: Đã có >= 5 vụ việc trong lịch sử hệ thống)"}'),
                                  const SizedBox(height: 12),

                                  // Rationale text
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                          color: const Color(0xFF86EFAC)),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Icon(
                                            Icons.lightbulb_outline_rounded,
                                            size: 16,
                                            color: Color(0xFF16A34A)),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            item.aiRationale,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: Color(0xFF14532D),
                                              height: 1.4,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),

                            // 3. Human Intervention & Actions (Human-in-the-loop)
                            const Text(
                              'Can thiệp có con người giám sát (Human Intervention)',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: Color(0xFF033877),
                              ),
                            ),
                            const SizedBox(height: 8),

                            // Status changer dropdown & Escalate button
                            Row(
                              children: [
                                const Text('Cập nhật trạng thái:',
                                    style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                        color: const Color(0xFFCBD5E1)),
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      value: currentStatus,
                                      isDense: true,
                                      items: const [
                                        DropdownMenuItem(
                                            value: 'New',
                                            child: Text('Mới ghi nhận')),
                                        DropdownMenuItem(
                                            value: 'In Progress',
                                            child: Text('Đang thụ lý')),
                                        DropdownMenuItem(
                                            value: 'Resolved',
                                            child: Text('Đã giải quyết')),
                                        DropdownMenuItem(
                                            value: 'Escalated',
                                            child:
                                                Text('Chuyển cấp khẩn cấp')),
                                      ],
                                      onChanged: (val) {
                                        if (val != null) {
                                          setDialogState(
                                              () => currentStatus = val);
                                        }
                                      },
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                if (currentStatus != 'Escalated')
                                  TextButton.icon(
                                    onPressed: () {
                                      setDialogState(
                                          () => currentStatus = 'Escalated');
                                    },
                                    icon: const Icon(
                                        Icons.arrow_upward_rounded,
                                        size: 15,
                                        color: Colors.purple),
                                    label: const Text(
                                      'Chuyển cấp lên Phòng CTSV',
                                      style: TextStyle(
                                        color: Colors.purple,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),

                            // Notes TextField
                            TextField(
                              controller: notesController,
                              maxLines: 3,
                              style: const TextStyle(fontSize: 13),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: Colors.white,
                                hintText:
                                    'Ghi chú can thiệp, biên bản hòa giải hoặc hướng dẫn hỗ trợ tâm lý...',
                                hintStyle: const TextStyle(fontSize: 12.5),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: const BorderSide(
                                      color: Color(0xFFCBD5E1)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Dialog Actions footer
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF64748B),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: const Text('Đóng'),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          onPressed: () async {
                            final caseNum = int.tryParse(item.id.replaceAll(RegExp(r'[^0-9]'), ''));
                            if (caseNum != null) {
                              await _caseService.updateCaseStatus(caseNum, currentStatus);
                            }
                            setState(() {
                              item.status = currentStatus;
                              item.interventionNotes = notesController.text;
                            });
                            Navigator.of(ctx).pop();
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                      'Đã cập nhật trạng thái hồ sơ ${item.id} thành "$currentStatus" trên Database!'),
                                  backgroundColor: const Color(0xFF033877),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.check_circle_outline,
                              size: 16),
                          label: const Text('Lưu cập nhật can thiệp'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF033877),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _xaiIndicator(String label, double score, double weight, String evidence) {
    final color = score > 0.8
        ? const Color(0xFFEF4444)
        : score > 0.5
            ? const Color(0xFFF59E0B)
            : const Color(0xFF10B981);

    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                flex: 6,
                child: Text(
                  label,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                ),
              ),
              SizedBox(
                width: 90,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: score,
                    minHeight: 6,
                    backgroundColor: const Color(0xFFE2E8F0),
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 52,
                child: Text(
                  score.toStringAsFixed(4),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF033877),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '🔍 Minh chứng: $evidence',
            style: TextStyle(
              fontSize: 11,
              color: score > 0.65 ? const Color(0xFFDC2626) : const Color(0xFF475569),
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
        ),
      ],
    );
  }
}
