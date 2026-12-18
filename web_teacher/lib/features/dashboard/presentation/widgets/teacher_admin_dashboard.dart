import '../../data/case_service.dart';
import '../../../../core/localization/app_language.dart';
import '../../../../core/constants/choice_labels.dart';
import 'package:flutter/material.dart';

import 'ai_accuracy_card.dart';

/// Một vụ việc trên trang tổng quan. [priority] là mức xử lý (mã low/medium/high/critical).
class AdminIncidentModel {
  final String id;
  final String incidentType;
  final String location;
  final String description;
  final DateTime createdAt;
  final String status;
  final String priority;

  const AdminIncidentModel({
    required this.id,
    required this.incidentType,
    required this.location,
    required this.description,
    required this.createdAt,
    required this.status,
    required this.priority,
  });
}

class TeacherAdminDashboard extends StatefulWidget {
  final VoidCallback onCreateReportPressed;
  final String userFullName;
  final String userRole;
  final String userDepartment;
  final String userId;
  final bool isAdmin;
  final void Function(String caseId)? onSelectCase;

  /// Danh sách vụ do màn hình cha đã tải; có thì dùng luôn, khỏi gọi API lần nữa.
  final List<CaseModel>? cases;
  final bool loading;
  final Future<void> Function()? onRefresh;

  const TeacherAdminDashboard({
    super.key,
    required this.onCreateReportPressed,
    required this.userFullName,
    required this.userRole,
    required this.userDepartment,
    this.userId = '',
    this.isAdmin = false,
    this.onSelectCase,
    this.cases,
    this.loading = false,
    this.onRefresh,
  });

  @override
  State<TeacherAdminDashboard> createState() => _TeacherAdminDashboardState();
}

class _TeacherAdminDashboardState extends State<TeacherAdminDashboard> {
  String? _selectedMonthKey;
  String _selectedCategory = 'Tất cả';
  bool _isLoading = false;
  final CaseService _caseService = CaseService();
  late List<AdminIncidentModel> _incidents;

  AppStrings get s => AppLanguage.instance.s;

  @override
  void initState() {
    super.initState();
    AppLanguage.instance.localeNotifier.addListener(_onLocaleChanged);
    _incidents = [];
    if (widget.cases != null) {
      _incidents = widget.cases!.map(_mapCaseToIncident).toList();
      _isLoading = widget.loading;
    } else {
      _fetchRealIncidents();
    }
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
    if (widget.cases != null) {
      // Dữ liệu do màn hình cha quản lý; build() chạy ngay sau hàm này nên không cần setState
      if (!identical(oldWidget.cases, widget.cases) || oldWidget.loading != widget.loading) {
        _incidents = widget.cases!.map(_mapCaseToIncident).toList();
        _isLoading = widget.loading;
      }
    } else if (oldWidget.userId != widget.userId || oldWidget.isAdmin != widget.isAdmin) {
      _fetchRealIncidents();
    }
  }

  Future<void> _fetchRealIncidents() async {
    if (widget.onRefresh != null) {
      await widget.onRefresh!(); // màn hình cha tải lại, dữ liệu mới đi vào qua widget.cases
      return;
    }
    setState(() => _isLoading = true);
    try {
      final cases = await _caseService.fetchCases();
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

  AdminIncidentModel _mapCaseToIncident(CaseModel c) => AdminIncidentModel(
        id: 'CASE-#${c.id.toString().padLeft(4, "0")}',
        incidentType: c.incidentType,
        location: c.location.isNotEmpty ? c.location : 'Khuôn viên trường học',
        description: c.description,
        createdAt: DateTime.tryParse(c.createdAt) ?? DateTime.now(),
        status: c.status,
        priority: c.priority,
      );

  String _formatIncidentTypeVi(String code) => ChoiceLabels.incident(code, isVi: s.isVi);

  @override
  Widget build(BuildContext context) {
    final totalCount = _incidents.length;
    final urgentCount = _incidents.where((i) => i.priority == 'critical').length;
    final highRiskCount = _incidents.where((i) => i.priority == 'high').length;
    final newCount = _incidents.where((i) => i.status == 'new').length;
    final inProgressCount =
        _incidents.where((i) => i.status == 'in_progress').length;
    final resolvedCount =
        _incidents.where((i) => ChoiceLabels.isDone(i.status)).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_isLoading) ...[
                const ClipRRect(
                  borderRadius: BorderRadius.all(Radius.circular(2)),
                  child: LinearProgressIndicator(
                    minHeight: 3,
                    backgroundColor: Color(0xFFE2E8F0),
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF033877)),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              _buildTopBanner(),
              const SizedBox(height: 24),

              _buildKpiMetrics(
                totalCount: totalCount,
                urgentCount: urgentCount,
                highRiskCount: highRiskCount,
                newCount: newCount,
                inProgressCount: inProgressCount,
                resolvedCount: resolvedCount,
              ),
              const SizedBox(height: 24),

              _buildVisualAnalytics(),
              if (widget.isAdmin) ...[
                const SizedBox(height: 24),
                AiAccuracyCard(key: ValueKey(widget.userId), isVi: s.isVi),
              ],
            ],
          ),
        ),
      ),
    );
  }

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
                  s.isVi
                      ? 'Kính chào ${widget.userFullName} (${widget.userRole} • ${ChoiceLabels.department(widget.userDepartment, isVi: true)})'
                      : 'Welcome ${widget.userFullName} (${widget.userRole} • ${ChoiceLabels.department(widget.userDepartment, isVi: false)})',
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
              color: const Color(0xFF033877),
              width: cardWidth,
            ),
            _kpiCard(
              title: s.isVi ? 'Khẩn cấp' : 'Critical',
              subtitle: s.isVi ? 'Mức xử lý Khẩn cấp' : 'Critical handling level',
              value: '$urgentCount',
              color: const Color(0xFFEF4444),
              width: cardWidth,
            ),
            _kpiCard(
              title: s.isVi ? 'Nguy cơ cao' : 'High Risk',
              subtitle: s.isVi ? 'Mức xử lý Cao' : 'High handling level',
              value: '$highRiskCount',
              color: const Color(0xFFF97316),
              width: cardWidth,
            ),
            _kpiCard(
              title: s.isVi ? 'Đang thụ lý' : 'In Progress',
              subtitle: s.isVi ? 'Đang tiến hành can thiệp' : 'Active review',
              value: '$inProgressCount',
              color: const Color(0xFF0284C7),
              width: cardWidth,
            ),
            _kpiCard(
              title: s.isVi ? 'Đã giải quyết' : 'Resolved',
              subtitle: s.isVi ? '$resolutionRate% tỷ lệ hoàn tất' : '$resolutionRate% completed',
              value: '$resolvedCount',
              color: const Color(0xFF10B981),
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
                          ? 'BÁO CÁO PHÂN TÍCH TỔNG QUAN VÀ SƠ ĐỒ DỮ LIỆU'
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

          _buildMonthlyTimelineChart(),
          const SizedBox(height: 26),

          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 22),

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

  Widget _buildMonthlyTimelineChart() {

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
              Expanded(
                child: Text(
                  s.isVi ? 'Biểu đồ diễn biến vụ việc theo 12 tháng (11/2025 - 10/2026)' : '12-Month Incident Trend Analysis',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  s.isVi ? 'Bấm vào cột tháng để lọc chi tiết' : 'Click bar to filter month',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontStyle: FontStyle.italic),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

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

                          Text(
                            '$count',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                              color: isSelected ? const Color(0xFFE85D26) : const Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(height: 5),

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

  Widget _buildCategoryBreakdownSection() {
    if (_incidents.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text('Đang tải dữ liệu...', style: TextStyle(color: Color(0xFF64748B), fontSize: 13)),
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
      const Color(0xFF0284C7),
      const Color(0xFFEF4444),
      const Color(0xFFF59E0B),
      const Color(0xFF8B5CF6),
      const Color(0xFF10B981),
      const Color(0xFFEC4899),
      const Color(0xFF06B6D4),
      const Color(0xFF64748B),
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

  Widget _buildSeverityMatrixSection() {
    final total = _incidents.isEmpty ? 1 : _incidents.length;
    final urgent = _incidents.where((i) => i.priority == 'critical').length;
    final high = _incidents.where((i) => i.priority == 'high').length;
    final medium = _incidents.where((i) => i.priority == 'medium').length;
    final low = _incidents.where((i) => i.priority == 'low').length;

    final resolved = _incidents.where((i) => ChoiceLabels.isDone(i.status)).length;
    final inProgress = _incidents.where((i) => i.status == 'in_progress').length;
    final newCases = _incidents.where((i) => i.status == 'new').length;

    final uPct = (urgent / total * 100).toInt();
    final hPct = (high / total * 100).toInt();
    final mPct = (medium / total * 100).toInt();
    final lPct = (low / total * 100).toInt();

    final resolutionRate = ((resolved / total) * 100).toInt();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.isVi ? 'Mức xử lý và tiến độ' : 'Handling level & progress',
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: Color(0xFF1E293B),
          ),
        ),
        const SizedBox(height: 14),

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
              Text(
                s.isVi ? 'Phân bố theo mức xử lý' : 'Cases by handling level',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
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
                  _LegendItem(color: const Color(0xFFF97316), label: 'Cao: $high ($hPct%)'),
                  _LegendItem(color: const Color(0xFFF59E0B), label: 'Trung bình: $medium ($mPct%)'),
                  _LegendItem(color: const Color(0xFF10B981), label: 'Thấp: $low ($lPct%)'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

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
              Wrap(
                spacing: 12,
                runSpacing: 6,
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
