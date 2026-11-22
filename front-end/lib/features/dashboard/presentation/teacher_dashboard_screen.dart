import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'web_utils/web_utils.dart';
import '../data/case_service.dart';
import 'package:flutter/material.dart';
import '../../auth/domain/auth_models.dart';
import 'widgets/account_profile_dialog.dart';
import 'widgets/teacher_admin_dashboard.dart';
import '../../../core/localization/app_language.dart';

class TeacherDashboardScreen extends StatefulWidget {
  final bool isAdmin;

  const TeacherDashboardScreen({super.key, this.isAdmin = false});

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  int _selectedIndex = 0;
  int? _hoveredIndex;

  String _userFullName = 'Trần Anh';
  String _userEmail = 'teacher@school.edu';
  String _userIdCode = 'GV-2026';
  String _userDepartment = 'Khoa Công nghệ Thông tin';
  String _userRole = 'Giảng viên';

  bool _initializedUser = false;
  final TextEditingController _reportController = TextEditingController();
  final TextEditingController _locationController =
      TextEditingController(text: 'Khuôn viên trường học');
  String _incidentCategory = 'Bạo lực học đường & Đe dọa';
  String _priorityLevel = 'Nguy cơ cao';
  final List<UploadedFile> _uploadedFiles = [];
  bool _isSubmitting = false;
  bool _isAnonymous = false;
  bool _isRecordingAudio = false;
  bool _isListening = false;
  late stt.SpeechToText _speechToText;
  bool _speechEnabled = false;

  List<CaseModel> _dbCases = [];
  bool _loadingDbCases = false;
  final CaseService _caseService = CaseService();

  int _sosPage = 1;
  int _casesPage = 1;
  String _casesStatusFilter = 'Tất cả';
  String _casesSearchQuery = '';
  static const int _pageSize = 50;

  CaseModel? _selectedDetailCase;
  String _detailCaseStatus = 'New';
  final TextEditingController _detailNotesController = TextEditingController();
  bool _isUpdatingStatus = false;

  void _openCaseDetail(CaseModel c) {
    setState(() {
      _selectedDetailCase = c;
      _detailCaseStatus = c.status;
      _detailNotesController.text = '';
    });
  }

  Future<void> _handleUpdateCaseStatus() async {
    if (_selectedDetailCase == null) return;
    setState(() => _isUpdatingStatus = true);
    try {
      final success = await _caseService.updateCaseStatus(_selectedDetailCase!.id, _detailCaseStatus);
      if (success) {
        final updatedCase = CaseModel(
          id: _selectedDetailCase!.id,
          reportType: _selectedDetailCase!.reportType,
          incidentType: _selectedDetailCase!.incidentType,
          priority: _selectedDetailCase!.priority,
          location: _selectedDetailCase!.location,
          description: _selectedDetailCase!.description,
          status: _detailCaseStatus,
          createdAt: _selectedDetailCase!.createdAt,
          reporterName: _selectedDetailCase!.reporterName,
          reporterId: _selectedDetailCase!.reporterId,
          riskScore: _selectedDetailCase!.riskScore,
          aiRecommendation: _selectedDetailCase!.aiRecommendation,
          isAnonymous: _selectedDetailCase!.isAnonymous,
          toxicityScore: _selectedDetailCase!.toxicityScore,
          sentimentScore: _selectedDetailCase!.sentimentScore,
          keywordScore: _selectedDetailCase!.keywordScore,
          frequencyScore: _selectedDetailCase!.frequencyScore,
          historyScore: _selectedDetailCase!.historyScore,
          riskLevel: _selectedDetailCase!.riskLevel,
          severityLabel: _selectedDetailCase!.severityLabel,
          modelVersion: _selectedDetailCase!.modelVersion,
          evidences: _selectedDetailCase!.evidences,
        );
        setState(() {
          _selectedDetailCase = updatedCase;
          final idx = _dbCases.indexWhere((it) => it.id == updatedCase.id);
          if (idx != -1) {
            _dbCases[idx] = updatedCase;
          }
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Đã cập nhật trạng thái hồ sơ #CASE-${updatedCase.id.toString().padLeft(4, '0')} thành "$_detailCaseStatus" vào CSDL thành công!'),
              backgroundColor: const Color(0xFF033877),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi cập nhật trạng thái: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdatingStatus = false);
    }
  }

  String _getToxicityEvidence(double val) {
    final pct = (val * 100).toStringAsFixed(2);
    if (val <= 0.20) {
      return 'Mô hình PhoBERT NLP: Xác suất ngôn từ độc hại/thù ghét là $pct% (Mức độ An toàn, ngôn từ chuẩn mực, không phát hiện công kích hay đe dọa).';
    } else if (val <= 0.50) {
      return 'Mô hình PhoBERT NLP: Xác suất độc hại $pct% (Sắc thái bức xúc/bực bội nhẹ, chưa đạt ngưỡng độc hại).';
    } else if (val <= 0.75) {
      return 'Mô hình PhoBERT NLP: Xác suất độc hại $pct% (CẢNH BÁO: Phát hiện ngôn từ mang tính công kích, xúc phạm hoặc đe dọa).';
    } else {
      return 'Mô hình PhoBERT NLP: Xác suất độc hại $pct% (NGUY CẤP: Ngôn từ cực kỳ thù địch, đe dọa bạo lực tính mạng/thể chất).';
    }
  }

  String _getSentimentEvidence(double val) {
    final pct = (val * 100).toStringAsFixed(2);
    if (val <= 0.35) {
      return 'Mô hình Phân loại Mức độ Nghiêm trọng: Đạt $pct% (Mức độ Thấp, va chạm hoặc thắc mắc học đường thông thường).';
    } else if (val <= 0.65) {
      return 'Mô hình Phân loại Mức độ Nghiêm trọng: Đạt $pct% (Mức độ Trung bình, vụ việc ngữ cảnh căng thẳng cần theo dõi hòa giải).';
    } else {
      return 'Mô hình Phân loại Mức độ Nghiêm trọng: Đạt $pct% (Mức độ Cao, dấu hiệu hành vi nghiêm trọng/nguy cơ cao).';
    }
  }

  String _getKeywordEvidence(double val) {
    if (val == 0.0) {
      return 'Đối sánh Từ điển SVPS: Không phát hiện từ khóa hành vi vi phạm (Điểm 0.0).';
    } else if (val <= 0.3) {
      return 'Đối sánh Từ điển SVPS: Khớp nhóm từ khóa cảnh báo thông thường hoặc phản ánh chung (${val.toStringAsFixed(2)}).';
    } else if (val <= 0.7) {
      return 'Đối sánh Từ điển SVPS: Khớp từ khóa vi phạm nội quy, cô lập hoặc quấy rối học đường (${val.toStringAsFixed(2)}).';
    } else {
      return 'Đối sánh Từ điển SVPS: Khớp từ khóa nguy cấp trực tiếp (bạo lực, đánh nhau, tống tiền, vũ khí) (${val.toStringAsFixed(2)}).';
    }
  }

  String _getFrequencyEvidence(double val, String location) {
    final est = (val / 0.2).round();
    final loc = location.isNotEmpty ? location : 'khu vực này';
    if (val <= 0.2) {
      return 'Tần suất tại $loc: F = min($est × 0.2, 1.0) = ${val.toStringAsFixed(2)} ($est vụ việc ghi nhận tại địa điểm này trong 30 ngày qua - Mức bình thường).';
    } else if (val <= 0.6) {
      return 'Tần suất tại $loc: F = min($est × 0.2, 1.0) = ${val.toStringAsFixed(2)} (Đã có $est vụ việc tại địa điểm này trong 30 ngày qua - Cần lưu ý tăng tuần tra).';
    } else {
      return 'Tần suất tại $loc: F = min($est × 0.2, 1.0) = ${val.toStringAsFixed(2)} (ĐIỂM NÓNG: Đã có $est vụ việc lặp lại liên tục tại cùng địa điểm).';
    }
  }

  String _getHistoryEvidence(double val, String reporterName) {
    final est = (val / 0.2).round();
    final name = reporterName.isNotEmpty ? reporterName : 'người dùng';
    if (val == 0.0) {
      return 'Tiền sử vi phạm: H = 0.0 (Người dùng chưa từng có tiền sử vi phạm hoặc báo cáo ẩn danh).';
    } else if (val < 1.0) {
      return 'Tiền sử vi phạm của $name: H = min($est × 0.2, 1.0) = ${val.toStringAsFixed(2)} (Đã có $est vụ việc liên quan trước đây trong hệ thống).';
    } else {
      return 'Tiền sử vi phạm của $name: H = 1.0 (MỨC TỐI ĐA: Đã có từ 5 vụ việc trở lên trong lịch sử hệ thống, mức độ rủi ro tích lũy cao).';
    }
  }

  final GlobalKey _notifKey = GlobalKey();
  OverlayEntry? _notifOverlay;

  void _toggleNotificationPopup() {
    if (_notifOverlay != null) {
      _closeNotificationPopup();
    } else {
      _openNotificationPopup();
    }
  }

  void _closeNotificationPopup() {
    _notifOverlay?.remove();
    _notifOverlay = null;
    if (mounted) setState(() {});
  }

  void _openNotificationPopup() {
    final rb = _notifKey.currentContext?.findRenderObject() as RenderBox?;
    if (rb == null) return;
    final overlay = Overlay.of(context);
    final buttonOffset = rb.localToGlobal(Offset.zero);
    final buttonSize = rb.size;

    final notifs = [
      (icon: Icons.check_circle_rounded, color: const Color(0xFF1AA06A), title: 'Vụ việc #1024 đã được xử lý xong', time: '5 phút trước'),
      (icon: Icons.emergency_outlined, color: const Color(0xFFEF4444), title: 'Tín hiệu SOS mới từ KTX Khu B', time: '18 phút trước'),
      (icon: Icons.info_rounded, color: const Color(0xFF033877), title: 'Báo cáo vi phạm mới chờ cán bộ thụ lý', time: '1 giờ trước'),
    ];

    _notifOverlay = OverlayEntry(
      builder: (context) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeNotificationPopup,
              ),
            ),
            Positioned(
              top: buttonOffset.dy + buttonSize.height + 8,
              left: (buttonOffset.dx + buttonSize.width - 340).clamp(16.0, double.infinity),
              width: 340,
              child: Material(
                elevation: 12,
                borderRadius: BorderRadius.circular(14),
                color: Colors.white,
                shadowColor: Colors.black.withValues(alpha: 0.18),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Thông báo hệ thống',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                                color: Color(0xFF033877),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE85D26),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                '3 mới',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      ...notifs.map(
                        (n) => InkWell(
                          onTap: _closeNotificationPopup,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: n.color.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(n.icon, color: n.color, size: 18),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        n.title,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: Color(0xFF0F172A),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        n.time,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF94A3B8),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      InkWell(
                        onTap: _closeNotificationPopup,
                        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Center(
                            child: Text(
                              'Đánh dấu đã đọc tất cả',
                              style: TextStyle(
                                color: Color(0xFF033877),
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    overlay.insert(_notifOverlay!);
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    AppLanguage.instance.localeNotifier.addListener(_onLocaleChanged);
    _speechToText = stt.SpeechToText();
    _speechToText.initialize(
      onError: (_) {
        if (mounted) setState(() => _isListening = false);
      },
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          if (mounted) setState(() => _isListening = false);
        }
      },
    ).then((enabled) {
      if (mounted) setState(() => _speechEnabled = enabled);
    }).catchError((_) {});
    _loadCases();
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    if (_isListening) _speechToText.stop();
    _closeNotificationPopup();
    AppLanguage.instance.localeNotifier.removeListener(_onLocaleChanged);
    _reportController.dispose();
    _locationController.dispose();
    _detailNotesController.dispose();
    super.dispose();
  }

  Future<void> _loadCases() async {
    setState(() => _loadingDbCases = true);
    final bool isAdmin = widget.isAdmin || _userRole.contains('Quản trị');
    try {
      final cases = await _caseService.fetchCases(
        userId: _userEmail,
        role: isAdmin ? 'admin' : 'teacher',
      );
      if (mounted) {
        setState(() {
          _dbCases = cases;
          _loadingDbCases = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingDbCases = false);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedUser) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is AuthSession) {
        setState(() {
          _userFullName = args.fullName;
          _userEmail = args.email;
          _userIdCode = args.userId.toUpperCase();
          _userDepartment = args.department ?? 'Ban Giám hiệu & Quản trị';
          _userRole = args.role == AuthRole.admin
              ? 'Quản trị viên'
              : 'Giảng viên / Cố vấn';
        });
        _loadCases();
      } else if (widget.isAdmin) {
        setState(() {
          _userRole = 'Quản trị viên';
        });
      }
      _initializedUser = true;
    }
  }

  AppStrings get s => AppLanguage.instance.s;

  List<_TeacherTabItem> get _tabs => [
    _TeacherTabItem(title: s.teacherTabOverview, icon: Icons.dashboard_outlined),
    _TeacherTabItem(title: s.teacherTabCreate, icon: Icons.add_circle_outline_rounded),
    _TeacherTabItem(title: s.teacherTabSos, icon: Icons.emergency_outlined),
    _TeacherTabItem(title: s.teacherTabHandled, icon: Icons.folder_shared_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 1024;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildUnifiedHeader(),
          Expanded(
            child: _selectedDetailCase != null
                ? _buildCaseDetailPage(_selectedDetailCase!)
                : (_selectedIndex == 0
                    ? TeacherAdminDashboard(
                        key: ValueKey(_userEmail),
                        userFullName: _userFullName,
                        userRole: _userRole,
                        userDepartment: _userDepartment,
                        userId: _userEmail,
                        isAdmin: widget.isAdmin,
                        onSelectCase: (caseIdStr) {
                          final numStr = RegExp(r'\d+').firstMatch(caseIdStr)?.group(0);
                          final id = int.tryParse(numStr ?? '');
                          final match = _dbCases.cast<CaseModel?>().firstWhere(
                            (c) => c?.id == id,
                            orElse: () => null,
                          );
                          if (match != null) {
                            _openCaseDetail(match);
                          }
                        },
                        onCreateReportPressed: () {
                          setState(() {
                            _selectedDetailCase = null;
                            _selectedIndex = 1;
                          });
                        },
                      )
                    : _buildSubPanels()),
          ),
        ],
      ),
      bottomNavigationBar: !isDesktop
          ? BottomNavigationBar(
              currentIndex: _selectedIndex,
              type: BottomNavigationBarType.fixed,
              selectedItemColor: const Color(0xFF033877),
              unselectedItemColor: const Color(0xFF64748B),
              onTap: (idx) => setState(() {
                _selectedIndex = idx;
                _selectedDetailCase = null;
              }),
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.dashboard_outlined),
                  activeIcon: Icon(Icons.dashboard_rounded),
                  label: 'Tổng quan',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.add_circle_outline_rounded),
                  activeIcon: Icon(Icons.add_circle_rounded),
                  label: 'Báo cáo',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.emergency_outlined),
                  activeIcon: Icon(Icons.emergency_rounded),
                  label: 'SOS',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.folder_shared_outlined),
                  activeIcon: Icon(Icons.folder_shared_rounded),
                  label: 'Hồ sơ',
                ),
              ],
            )
          : null,
    );
  }

  // ---------------------------------------------------------------------------
  // Header
  // ---------------------------------------------------------------------------
  Widget _buildUnifiedHeader() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF033877),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            height: 3,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF38BDF8), Color(0xFFE85D26)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                InkWell(
                  onTap: () => setState(() {
                    _selectedIndex = 0;
                    _selectedDetailCase = null;
                  }),
                  borderRadius: BorderRadius.circular(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        s.brandTitle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          letterSpacing: 0.5,
                        ),
                      ),
                      Text(
                        widget.isAdmin || _userRole.contains('Quản trị')
                            ? s.adminPortal
                            : s.teacherPortal,
                        style: const TextStyle(
                          color: Color(0xFF93C5FD),
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(_tabs.length, (index) {
                          final tab = _tabs[index];
                          final isSelected = _selectedIndex == index;

                          return InkWell(
                            onTap: () {
                              setState(() {
                                _selectedIndex = index;
                                _selectedDetailCase = null;
                              });
                              if (index == 2 || index == 3) _loadCases();
                            },
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              child: Text(
                                tab.title.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: isSelected ? FontWeight.w900 : FontWeight.w500,
                                  color: isSelected
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.75),
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),

                const LanguageSwitcherButton(),
                const SizedBox(width: 10),
                InkWell(
                  key: _notifKey,
                  onTap: _toggleNotificationPopup,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            const Icon(
                              Icons.notifications_outlined,
                              size: 15,
                              color: Colors.white,
                            ),
                            Positioned(
                              top: -2,
                              right: -2,
                              child: Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFE85D26),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 5),
                        const Text(
                          'Thông báo',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                InkWell(
                  onTap: () => _showAccountDialog(),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      _userFullName,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pushReplacementNamed('/auth');
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.12),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'ĐĂNG XUẤT',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showAccountDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AccountProfileDialog(
        userFullName: _userFullName,
        userEmail: _userEmail,
        userIdCode: _userIdCode,
        userDepartment: _userDepartment,
        userRole: _userRole,
        onLogout: () {
          Navigator.of(context).pop();
          Navigator.of(context).pushReplacementNamed('/auth');
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Sub-Panels (Report creation, SOS dispatch, Cases History, Chat)
  // ---------------------------------------------------------------------------
  Widget _buildSubPanels() {
    final Widget panel = switch (_selectedIndex) {
      1 => _buildTeacherReportForm(),
      2 => _buildSosDispatchCenter(),
      3 => _buildCaseManagement(),
      _ => const SizedBox.shrink(),
    };
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: panel,
      ),
    );
  }

  // Helper methods cho Form Báo cáo (Đồng bộ với Student Dashboard)
  Future<void> _toggleSTT() async {
    if (!_speechEnabled) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Trình duyệt không hỗ trợ Nhận dạng giọng nói hoặc chưa cấp quyền micro.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }
    if (_isListening) {
      await _speechToText.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }

    setState(() => _isListening = true);
    await _speechToText.listen(
      listenOptions: stt.SpeechListenOptions(
        localeId: 'vi-VN',
        partialResults: false,
        listenFor: const Duration(seconds: 8),
        pauseFor: const Duration(seconds: 2),
      ),
      onResult: (result) {
        if (!mounted) return;
        final recognized = result.recognizedWords.trim();
        if (result.finalResult && recognized.isNotEmpty) {
          final current = _reportController.text.trim();
          final next = current.isEmpty ? recognized : '$current $recognized';
          _reportController.text = next;
          _reportController.selection = TextSelection.fromPosition(
            TextPosition(offset: _reportController.text.length),
          );
          setState(() => _isListening = false);
        }
      },
    );
  }

  Future<void> _toggleAudioRecording() async {
    if (_isRecordingAudio) {
      stopAudioRecordingWeb();
      setState(() => _isRecordingAudio = false);
      return;
    }

    final started = await startAudioRecordingWeb((name, blobUrl) {
      if (!mounted) return;
      setState(() {
        _isRecordingAudio = false;
        _uploadedFiles.add(
          UploadedFile(
            name: name,
            size: 'audio/webm',
            isAudio: true,
            blobUrl: blobUrl,
          ),
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã ghi âm thành file: $name'), backgroundColor: const Color(0xFF033877)),
      );
    });

    if (!mounted) return;
    if (!started) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể truy cập micro trên trình duyệt này.'), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _isRecordingAudio = true);
  }

  void _captureImage() {
    captureImageWeb((name, size, bytes) {
      if (mounted) {
        setState(
          () => _uploadedFiles.add(
            UploadedFile(name: name, size: _formatBytes(size), bytes: bytes),
          ),
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã thêm ảnh chụp: $name'), backgroundColor: const Color(0xFF033877)),
        );
      }
    });
  }

  Future<void> _fetchCurrentLocation() async {
    final locationStr = await getLocationWeb();
    if (locationStr != null && mounted) {
      setState(() {
        _locationController.text = locationStr;
      });
    }
  }

  Future<void> _pickFiles() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.any,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    setState(() {
      _uploadedFiles.addAll(
        result.files
            .where((f) => f.name.isNotEmpty)
            .map(
              (f) => UploadedFile(
                name: f.name,
                size: _formatBytes(f.size),
                bytes: f.bytes,
                path: f.path,
              ),
            ),
      );
    });
  }

  void _removeFile(UploadedFile file) {
    setState(() => _uploadedFiles.remove(file));
  }

  void _downloadFile(UploadedFile file) {
    downloadFileWeb(file.blobUrl, file.name);
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 KB';
    const u = ['B', 'KB', 'MB', 'GB'];
    var s = bytes.toDouble();
    var i = 0;
    while (s >= 1024 && i < u.length - 1) {
      s /= 1024;
      i++;
    }
    return '${s.toStringAsFixed(s >= 10 || i == 0 ? 0 : 1)} ${u[i]}';
  }

  Future<void> _submitReport() async {
    final desc = _reportController.text.trim();
    if (desc.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập nội dung báo cáo sự việc!'), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final location = _locationController.text.trim();
      final processedFiles = <UploadedFile>[];
      for (final f in _uploadedFiles) {
        Uint8List? bytes = f.bytes;
        if (bytes == null && f.blobUrl != null) {
          try {
            final res = await http.get(Uri.parse(f.blobUrl!));
            if (res.statusCode == 200) {
              bytes = res.bodyBytes;
            }
          } catch (_) {}
        }
        if (bytes == null || bytes.isEmpty) {
          bytes = Uint8List.fromList('File content: ${f.name}'.codeUnits);
        }
        processedFiles.add(
          UploadedFile(
            name: f.name,
            size: f.size,
            bytes: bytes,
            path: f.path,
            isAudio: f.isAudio,
            blobUrl: f.blobUrl,
          ),
        );
      }

      await _caseService.submitReport(
        description: desc,
        location: location.isNotEmpty ? location : 'Khuôn viên trường học',
        reportType: _isAnonymous ? 'Anonymous' : 'Báo cáo Cán bộ / Giảng viên',
        incidentType: _incidentCategory,
        priority: _priorityLevel,
        userId: _isAnonymous ? null : _userEmail,
        files: processedFiles,
      );

      _reportController.clear();
      _uploadedFiles.clear();
      _loadCases();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã gửi báo cáo vi phạm & lưu Database thành công!'),
            backgroundColor: Color(0xFF033877),
          ),
        );
        setState(() => _selectedIndex = 3); // Chuyển sang Quản lý hồ sơ
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi khi gửi báo cáo: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // Giao diện Báo cáo vi phạm đồng bộ hoàn toàn với Student Dashboard
  Widget _buildTeacherReportForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header bar
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 24),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: Color(0xFFE2E8F0), width: 1),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 4,
                        height: 24,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE85D26),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'BÁO CÁO VI PHẠM & SỰ CỐ HỌC ĐƯỜNG',
                          style: TextStyle(
                            color: Color(0xFF033877),
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Body content
                Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 3 Action Cards (Ghi âm, Tải file, Chụp hình)
                      Row(
                        children: [
                          Expanded(
                            child: _buildTeacherActionCard(
                              title: _isRecordingAudio ? 'Đang ghi âm...' : 'Ghi âm thành file',
                              icon: _isRecordingAudio ? Icons.stop_circle_rounded : Icons.mic_rounded,
                              color: _isRecordingAudio ? const Color(0xFFEF4444) : const Color(0xFF033877),
                              onTap: _toggleAudioRecording,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: _buildTeacherActionCard(
                              title: 'Tải file lên',
                              icon: Icons.upload_file_rounded,
                              color: const Color(0xFF033877),
                              onTap: _pickFiles,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: _buildTeacherActionCard(
                              title: 'Chụp hình',
                              icon: Icons.camera_alt_rounded,
                              color: const Color(0xFF10B981),
                              onTap: _captureImage,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // Location & Details card
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Vị trí / Địa điểm
                            const Text(
                              'Vị trí / Địa điểm',
                              style: TextStyle(
                                color: Color(0xFF033877),
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _locationController,
                              style: const TextStyle(
                                color: Color(0xFF1E293B),
                                fontSize: 14,
                              ),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: Colors.white,
                                prefixIcon: const Icon(
                                  Icons.location_on_rounded,
                                  color: Color(0xFF033877),
                                ),
                                suffixIcon: Tooltip(
                                  message: 'Lấy vị trí GPS trực tiếp',
                                  child: InkWell(
                                    onTap: _fetchCurrentLocation,
                                    borderRadius: BorderRadius.circular(20),
                                    child: Container(
                                      margin: const EdgeInsets.all(6),
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF033877).withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: const Color(0xFF033877).withValues(alpha: 0.2)),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.my_location_rounded, color: Color(0xFF033877), size: 15),
                                          SizedBox(width: 4),
                                          Text(
                                            'Lấy định vị GPS',
                                            style: TextStyle(
                                              color: Color(0xFF033877),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                hintText: 'Nhập vị trí hoặc địa điểm cụ thể...',
                                hintStyle: const TextStyle(
                                  color: Color(0xFF94A3B8),
                                  fontSize: 14,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: const BorderSide(color: Color(0xFF033877), width: 1.5),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),

                            // Gợi ý tìm nhanh
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                const Text(
                                  'Gợi ý tìm nhanh:',
                                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                                ),
                                ...[
                                  'ĐH Kinh tế - Luật (UEL)',
                                  'KTX Khu A ĐHQG',
                                  'KTX Khu B ĐHQG',
                                  'Ngã tư Thủ Đức',
                                ].map((loc) => ActionChip(
                                      label: Text(loc, style: const TextStyle(fontSize: 11.5, color: Color(0xFF033877))),
                                      backgroundColor: Colors.white,
                                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                                      padding: const EdgeInsets.symmetric(horizontal: 4),
                                      onPressed: () {
                                        setState(() => _locationController.text = loc);
                                      },
                                    )),
                              ],
                            ),
                            const SizedBox(height: 16),

                            // Loại sự việc & Mức độ ưu tiên
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 6,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Loại sự việc / Hành vi vi phạm',
                                        style: TextStyle(
                                          color: Color(0xFF033877),
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      DropdownButtonFormField<String>(
                                        value: _incidentCategory,
                                        decoration: InputDecoration(
                                          filled: true,
                                          fillColor: Colors.white,
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(10),
                                            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(10),
                                            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                                          ),
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                        ),
                                        items: const [
                                          DropdownMenuItem(
                                              value: 'Bạo lực học đường & Đe dọa',
                                              child: Text('Bạo lực học đường & Đe dọa')),
                                          DropdownMenuItem(
                                              value: 'Bắt nạt trực tuyến (Cyberbullying)',
                                              child: Text('Bắt nạt trực tuyến (Cyberbullying)')),
                                          DropdownMenuItem(
                                              value: 'Cô lập xã hội & Tẩy chay',
                                              child: Text('Cô lập xã hội & Tẩy chay')),
                                          DropdownMenuItem(
                                              value: 'Xúc phạm danh dự / Body Shaming',
                                              child: Text('Xúc phạm danh dự / Body Shaming')),
                                          DropdownMenuItem(
                                              value: 'Vi phạm an ninh trật tự khuôn viên',
                                              child: Text('Vi phạm an ninh trật tự khuôn viên')),
                                        ],
                                        onChanged: (val) {
                                          if (val != null) setState(() => _incidentCategory = val);
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  flex: 4,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Mức độ ưu tiên',
                                        style: TextStyle(
                                          color: Color(0xFF033877),
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      DropdownButtonFormField<String>(
                                        value: _priorityLevel,
                                        decoration: InputDecoration(
                                          filled: true,
                                          fillColor: Colors.white,
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(10),
                                            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(10),
                                            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                                          ),
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                        ),
                                        items: const [
                                          DropdownMenuItem(value: 'Bình thường', child: Text('Bình thường (Normal)')),
                                          DropdownMenuItem(value: 'Nguy cơ cao', child: Text('Nguy cơ cao (High)')),
                                          DropdownMenuItem(value: 'Khẩn cấp', child: Text('Khẩn cấp (Critical)')),
                                        ],
                                        onChanged: (val) {
                                          if (val != null) setState(() => _priorityLevel = val);
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            // Nội dung báo cáo
                            const Text(
                              'Nội dung báo cáo',
                              style: TextStyle(
                                color: Color(0xFF033877),
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: _isListening
                                      ? const Color(0xFFEF4444)
                                      : const Color(0xFFE2E8F0),
                                  width: _isListening ? 1.5 : 1.0,
                                ),
                              ),
                              child: TextField(
                                controller: _reportController,
                                maxLines: 7,
                                minLines: 4,
                                style: const TextStyle(
                                  color: Color(0xFF1E293B),
                                  fontSize: 14.5,
                                  height: 1.5,
                                ),
                                decoration: InputDecoration(
                                  border: InputBorder.none,
                                  contentPadding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
                                  hintText: 'Mô tả chi tiết nội dung sự việc, thời gian diễn biến, các đối tượng liên quan...',
                                  hintStyle: const TextStyle(
                                    color: Color(0xFF94A3B8),
                                    fontSize: 14,
                                    height: 1.5,
                                  ),
                                  suffixIcon: Align(
                                    alignment: Alignment.bottomCenter,
                                    widthFactor: 1.0,
                                    heightFactor: 1.0,
                                    child: Padding(
                                      padding: const EdgeInsets.only(bottom: 6, right: 4),
                                      child: Tooltip(
                                        message: 'Nói để nhập văn bản',
                                        child: Material(
                                          color: _isListening
                                              ? const Color(0xFFEF4444).withValues(alpha: 0.1)
                                              : Colors.transparent,
                                          borderRadius: BorderRadius.circular(10),
                                          child: InkWell(
                                            borderRadius: BorderRadius.circular(10),
                                            onTap: _toggleSTT,
                                            child: Padding(
                                              padding: const EdgeInsets.all(8),
                                              child: Icon(
                                                _isListening
                                                    ? Icons.stop_rounded
                                                    : Icons.mic_rounded,
                                                color: _isListening
                                                    ? const Color(0xFFEF4444)
                                                    : const Color(0xFF64748B),
                                                size: 22,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Switch Ẩn danh
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(Icons.shield_outlined, size: 20, color: Color(0xFF64748B)),
                                      SizedBox(width: 8),
                                      Text(
                                        'Ẩn danh',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: Color(0xFF1E293B),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Switch(
                                    value: _isAnonymous,
                                    activeColor: const Color(0xFF033877),
                                    onChanged: (val) => setState(() => _isAnonymous = val),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),

                            // Files preview
                            Row(
                              children: [
                                const Text(
                                  'Các file đã tải lên',
                                  style: TextStyle(
                                    color: Color(0xFF033877),
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF033877).withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${_uploadedFiles.length}',
                                    style: const TextStyle(
                                      color: Color(0xFF033877),
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (_uploadedFiles.isEmpty)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: const Text(
                                  'Chưa có file nào đính kèm (Ảnh chụp, file ghi âm, video...).',
                                  style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                                ),
                              )
                            else
                              ..._uploadedFiles.map(
                                (file) => Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: const Color(0xFFE2E8F0)),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: (file.isAudio
                                                  ? const Color(0xFFE85D26)
                                                  : const Color(0xFF033877))
                                              .withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Icon(
                                          file.isAudio
                                              ? Icons.audio_file_rounded
                                              : Icons.insert_drive_file_rounded,
                                          color: file.isAudio
                                              ? const Color(0xFFE85D26)
                                              : const Color(0xFF033877),
                                          size: 18,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              file.name,
                                              style: const TextStyle(
                                                color: Color(0xFF1E293B),
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13,
                                              ),
                                            ),
                                            Text(
                                              file.size,
                                              style: const TextStyle(
                                                color: Color(0xFF64748B),
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Tải xuống',
                                        icon: const Icon(
                                          Icons.download_rounded,
                                          color: Color(0xFF033877),
                                          size: 20,
                                        ),
                                        onPressed: () => _downloadFile(file),
                                      ),
                                      IconButton(
                                        tooltip: 'Xóa',
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          color: Color(0xFFEF4444),
                                          size: 20,
                                        ),
                                        onPressed: () => _removeFile(file),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            const SizedBox(height: 18),

                            // Submit Button
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: _isSubmitting ? null : _submitReport,
                                icon: _isSubmitting
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.send_rounded, size: 18),
                                label: Text(
                                  _isSubmitting ? 'Đang gửi...' : 'Gửi báo cáo & Lưu DB',
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF033877),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  elevation: 1,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTeacherActionCard({
    required String title,
    required IconData icon,
    required Color color,
    VoidCallback? onTap,
  }) {
    return Container(
      height: 88,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(height: 6),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSosDispatchCenter() {
    final sosCases = _dbCases.where((c) {
      final p = c.priority.toLowerCase();
      final t = c.incidentType.toLowerCase();
      final r = c.reportType.toLowerCase();
      return p == 'critical' || p == 'high' || r == 'sos' || t.contains('sos') || c.riskScore >= 0.65;
    }).toList();

    final totalPages = (sosCases.length / _pageSize).ceil();
    final safePage = _sosPage > totalPages && totalPages > 0 ? totalPages : _sosPage;
    final startIndex = (safePage - 1) * _pageSize;
    final pagedSos = sosCases.skip(startIndex).take(_pageSize).toList();
    final endIndex = startIndex + pagedSos.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        padding: const EdgeInsets.all(26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 4,
                  height: 22,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  s.sosDispatchTitle,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFEF4444),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  s.sosDispatchSub(sosCases.length),
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: Color(0xFF033877)),
                ),
                IconButton(icon: const Icon(Icons.refresh, color: Color(0xFF033877)), onPressed: _loadCases, tooltip: 'Làm mới'),
              ],
            ),
            const SizedBox(height: 12),
            if (_loadingDbCases)
              const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
            else if (sosCases.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                alignment: Alignment.center,
                child: Column(
                  children: [
                    const Icon(Icons.verified_user_outlined, size: 48, color: Color(0xFF10B981)),
                    const SizedBox(height: 12),
                    Text(
                      s.noSosTitle,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Color(0xFF1E293B)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s.noSosDesc,
                      style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              )
            else ...[
              for (final c in pagedSos)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _openCaseDetail(c),
                      hoverColor: const Color(0xFFEF4444).withValues(alpha: 0.04),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFCA5A5)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(color: const Color(0xFFEF4444), borderRadius: BorderRadius.circular(6)),
                              child: Text('#' + c.id.toString(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(c.incidentType + ' - ' + c.reporterName + ' (' + c.location + ')', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                                  const SizedBox(height: 3),
                                  Text(c.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(color: const Color(0xFFFEF2F2), borderRadius: BorderRadius.circular(6)),
                              child: Text('Risk: ' + c.riskScore.toStringAsFixed(2), style: const TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.w800, fontSize: 12)),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton(
                              onPressed: () => _openCaseDetail(c),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                side: const BorderSide(color: Color(0xFFFCA5A5)),
                                foregroundColor: const Color(0xFFEF4444),
                                textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                              child: const Text('Chi tiết'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

              // Pagination Footer for SOS
              Container(
                margin: const EdgeInsets.only(top: 14),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Hiển thị ${startIndex + 1} - $endIndex trong tổng số ${sosCases.length} vụ việc (50 dòng / trang)',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                    ),
                    Row(
                      children: [
                        OutlinedButton(
                          onPressed: safePage > 1 ? () => setState(() => _sosPage = safePage - 1) : null,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            foregroundColor: const Color(0xFF033877),
                            side: BorderSide(color: safePage > 1 ? const Color(0xFF033877) : const Color(0xFFCBD5E1)),
                          ),
                          child: const Text('Trang trước'),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Text(
                            'Trang $safePage / ${totalPages > 0 ? totalPages : 1}',
                            style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF033877), fontSize: 13),
                          ),
                        ),
                        OutlinedButton(
                          onPressed: safePage < totalPages ? () => setState(() => _sosPage = safePage + 1) : null,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            foregroundColor: const Color(0xFF033877),
                            side: BorderSide(color: safePage < totalPages ? const Color(0xFF033877) : const Color(0xFFCBD5E1)),
                          ),
                          child: const Text('Trang sau'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCaseManagement() {
    final query = _casesSearchQuery.trim().toLowerCase();
    final filteredCases = _dbCases.where((c) {
      if (_casesStatusFilter != 'Tất cả') {
        final s = c.status.toLowerCase();
        if (_casesStatusFilter == 'Đang thụ lý' && !s.contains('progress') && !s.contains('thụ lý') && !s.contains('xử lý')) return false;
        if (_casesStatusFilter == 'Đã giải quyết' && !s.contains('resolved') && !s.contains('closed') && !s.contains('giải quyết')) return false;
        if (_casesStatusFilter == 'Khẩn cấp / SOS' && !s.contains('sos') && c.priority.toLowerCase() != 'critical' && c.priority.toLowerCase() != 'high') return false;
      }
      if (query.isNotEmpty) {
        final matchesId = c.id.toString().contains(query);
        final matchesType = c.incidentType.toLowerCase().contains(query);
        final matchesReporter = c.reporterName.toLowerCase().contains(query);
        final matchesLoc = c.location.toLowerCase().contains(query);
        final matchesDesc = c.description.toLowerCase().contains(query);
        if (!matchesId && !matchesType && !matchesReporter && !matchesLoc && !matchesDesc) {
          return false;
        }
      }
      return true;
    }).toList();

    final totalPages = (filteredCases.length / _pageSize).ceil();
    final safePage = _casesPage > totalPages && totalPages > 0 ? totalPages : _casesPage;
    final startIndex = (safePage - 1) * _pageSize;
    final pagedCases = filteredCases.skip(startIndex).take(_pageSize).toList();
    final endIndex = startIndex + pagedCases.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        padding: const EdgeInsets.all(26),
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
                const Text(
                  'QUẢN LÝ TOÀN BỘ HỒ SƠ VỤ VIỆC',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF033877),
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.refresh, color: Color(0xFF033877)),
                  onPressed: _loadCases,
                  tooltip: 'Tải lại dữ liệu',
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Filter Tabs & Search
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    children: ['Tất cả', 'Đang thụ lý', 'Khẩn cấp / SOS', 'Đã giải quyết'].map((status) {
                      final isSel = _casesStatusFilter == status;
                      return ChoiceChip(
                        label: Text(status),
                        selected: isSel,
                        onSelected: (_) => setState(() {
                          _casesStatusFilter = status;
                          _casesPage = 1;
                        }),
                        selectedColor: const Color(0xFF033877),
                        backgroundColor: const Color(0xFFF1F5F9),
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                          color: isSel ? Colors.white : const Color(0xFF475569),
                        ),
                        side: BorderSide.none,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      );
                    }).toList(),
                  ),
                ),
                SizedBox(
                  width: 260,
                  height: 38,
                  child: TextField(
                    onChanged: (val) => setState(() {
                      _casesSearchQuery = val;
                      _casesPage = 1;
                    }),
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      hintText: 'Tìm theo mã, tên, loại vi phạm...',
                      hintStyle: const TextStyle(fontSize: 12),
                      prefixIcon: const Icon(Icons.search_rounded, size: 18, color: Color(0xFF64748B)),
                      contentPadding: EdgeInsets.zero,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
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
            const SizedBox(height: 16),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            const SizedBox(height: 14),

            if (_loadingDbCases)
              const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
            else if (filteredCases.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                alignment: Alignment.center,
                child: const Column(
                  children: [
                    Icon(Icons.folder_open_outlined, size: 48, color: Color(0xFF94A3B8)),
                    SizedBox(height: 12),
                    Text(
                      'Không tìm thấy hồ sơ nào phù hợp',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Color(0xFF1E293B)),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Thử thay đổi bộ lọc trạng thái hoặc từ khóa tìm kiếm.',
                      style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              )
            else ...[
              for (final c in pagedCases)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _openCaseDetail(c),
                      hoverColor: const Color(0xFF033877).withValues(alpha: 0.04),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFF033877).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '#CASE-${c.id.toString().padLeft(4, '0')}',
                                style: const TextStyle(
                                  color: Color(0xFF033877),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        c.incidentType,
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '• ${c.reporterName} (${c.location})',
                                        style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    c.description,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: c.status.toLowerCase().contains('resolved') || c.status.toLowerCase().contains('closed')
                                    ? const Color(0xFFECFDF5)
                                    : c.status.toLowerCase().contains('progress')
                                        ? const Color(0xFFFEF3C7)
                                        : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                c.status,
                                style: TextStyle(
                                  color: c.status.toLowerCase().contains('resolved') || c.status.toLowerCase().contains('closed')
                                      ? const Color(0xFF059669)
                                      : c.status.toLowerCase().contains('progress')
                                          ? const Color(0xFFD97706)
                                          : const Color(0xFF475569),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton(
                              onPressed: () => _openCaseDetail(c),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                side: const BorderSide(color: Color(0xFFCBD5E1)),
                                foregroundColor: const Color(0xFF033877),
                                textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                              child: const Text('Xem chi tiết'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

              // Pagination Footer
              Container(
                margin: const EdgeInsets.only(top: 14),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Hiển thị ${startIndex + 1} - $endIndex trong tổng số ${filteredCases.length} hồ sơ (50 dòng / trang)',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                    ),
                    Row(
                      children: [
                        OutlinedButton(
                          onPressed: safePage > 1 ? () => setState(() => _casesPage = safePage - 1) : null,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            foregroundColor: const Color(0xFF033877),
                            side: BorderSide(color: safePage > 1 ? const Color(0xFF033877) : const Color(0xFFCBD5E1)),
                          ),
                          child: const Text('Trang trước'),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Text(
                            'Trang $safePage / ${totalPages > 0 ? totalPages : 1}',
                            style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF033877), fontSize: 13),
                          ),
                        ),
                        OutlinedButton(
                          onPressed: safePage < totalPages ? () => setState(() => _casesPage = safePage + 1) : null,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            foregroundColor: const Color(0xFF033877),
                            side: BorderSide(color: safePage < totalPages ? const Color(0xFF033877) : const Color(0xFFCBD5E1)),
                          ),
                          child: const Text('Trang sau'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // TRANG CHI TIẾT HỒ SƠ (DỰA TRÊN CẤU TRÚC /ADMIN FORM)
  // ===========================================================================
  Widget _buildCaseDetailPage(CaseModel c) {
    final riskLevel = c.riskLevel.isNotEmpty
        ? c.riskLevel
        : (c.riskScore >= 0.8
            ? 'Khẩn cấp'
            : c.riskScore >= 0.65
                ? 'Cao'
                : c.riskScore >= 0.35
                    ? 'Trung bình'
                    : 'Thấp');

    final Color riskColor = switch (riskLevel) {
      'Khẩn cấp' => const Color(0xFFEF4444),
      'Cao' => const Color(0xFFF97316),
      'Trung bình' => const Color(0xFFF59E0B),
      _ => const Color(0xFF10B981),
    };

    final isResolved = _detailCaseStatus.toLowerCase().contains('resolved') ||
        _detailCaseStatus.contains('giải quyết');
    final isProcessing = _detailCaseStatus.toLowerCase().contains('progress') ||
        _detailCaseStatus.contains('thụ lý');
    final isEscalated = _detailCaseStatus.toLowerCase().contains('escalated') ||
        _detailCaseStatus.contains('chuyển cấp');

    final Color statusColor = isResolved
        ? const Color(0xFF059669)
        : isProcessing
            ? const Color(0xFFD97706)
            : isEscalated
                ? const Color(0xFF9333EA)
                : const Color(0xFF033877);

    final Color statusBg = isResolved
        ? const Color(0xFFECFDF5)
        : isProcessing
            ? const Color(0xFFFEF3C7)
            : isEscalated
                ? const Color(0xFFF3E8FF)
                : const Color(0xFFEFF6FF);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Breadcrumbs & Back Button
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _selectedDetailCase = null),
                    icon: const Icon(Icons.arrow_back_rounded, size: 16),
                    label: const Text('QUAY LẠI DANH SÁCH'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF033877),
                      side: const BorderSide(color: Color(0xFF033877), width: 1.2),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'HỆ THỐNG QUẢN TRỊ  /  QUẢN LÝ HỒ SƠ  /  #CASE-${c.id.toString().padLeft(4, '0')}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF64748B),
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Title Bar / Main Info Banner
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF033877),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '#CASE-${c.id.toString().padLeft(4, '0')}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.incidentType,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Thời gian tiếp nhận: ${c.createdAt}  •  Địa điểm: ${c.location.isNotEmpty ? c.location : "Khuôn viên trường"}',
                            style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Status Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        _detailCaseStatus.toUpperCase(),
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // AI Risk Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: riskColor,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${riskLevel.toUpperCase()} (${c.riskScore.toStringAsFixed(2)})',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // ==============================================================
              // SECTION 1: HỒ SƠ VỤ VIỆC & THÔNG TIN TIẾP NHẬN (CASE MODELADMIN)
              // ==============================================================
              _buildAdminCard(
                title: 'HỒ SƠ VỤ VIỆC & THÔNG TIN TIẾP NHẬN',
                subtitle: 'Chi tiết thông tin gốc của vụ việc theo mô hình CSDL Cổng Quản trị /admin',
                icon: Icons.assignment_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildAdminFieldGrid([
                      _AdminFieldItem(label: 'MÃ VỤ VIỆC', value: '#CASE-${c.id.toString().padLeft(4, '0')}'),
                      _AdminFieldItem(label: 'NGƯỜI BÁO CÁO (REPORT_ID)', value: '${c.reporterName} (${c.reporterId.isNotEmpty ? c.reporterId : (c.isAnonymous ? "Báo cáo ẩn danh" : "Học sinh / Sinh viên")})'),
                      _AdminFieldItem(label: 'LOẠI BÁO CÁO (REPORT_TYPE)', value: c.reportType),
                      _AdminFieldItem(label: 'LOẠI VI PHẠM (INCIDENT_TYPE)', value: c.incidentType),
                      _AdminFieldItem(label: 'MỨC ĐỘ ƯU TIÊN (PRIORITY)', value: c.priority),
                      _AdminFieldItem(label: 'VỊ TRÍ / ĐỊA ĐIỂM (LOCATION)', value: c.location.isNotEmpty ? c.location : 'Chưa xác định'),
                      _AdminFieldItem(label: 'TRẠNG THÁI HIỆN TẠI (STATUS)', value: _detailCaseStatus),
                      _AdminFieldItem(label: 'NGÀY TẠO (CREATED_AT)', value: c.createdAt),
                    ]),
                    const SizedBox(height: 16),

                    const Text(
                      'NỘI DUNG PHẢN ÁNH CHI TIẾT (DESCRIPTION):',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: SelectableText(
                        c.description.isNotEmpty ? c.description : '(Không có nội dung mô tả)',
                        style: const TextStyle(fontSize: 13.5, height: 1.55, color: Color(0xFF1E293B)),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Evidences inline
                    const Text(
                      'TỆP ĐÍNH KÈM & MINH CHỨNG SỐ (EVIDENCES):',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
                    ),
                    const SizedBox(height: 6),
                    if (c.evidences.isEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: const Text('Chưa có file đính kèm nào (Không có minh chứng hình ảnh/âm thanh).', style: TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8))),
                      )
                    else
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: c.evidences.map((ev) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFCBD5E1)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.attach_file_rounded, size: 16, color: Color(0xFF033877)),
                                const SizedBox(width: 6),
                                Text(
                                  ev.fileName.isNotEmpty ? ev.fileName : 'Minh_chung_${ev.id}',
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF033877)),
                                ),
                                if (ev.fileType.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Text('(${ev.fileType})', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                                ],
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // ==============================================================
              // SECTION 2: BẢNG MINH CHỨNG TÍNH ĐIỂM XAI (AIRESULT ADMIN)
              // ==============================================================
              _buildAdminCard(
                title: 'BẢNG MINH CHỨNG TÍNH ĐIỂM XAI (EXPLAINABLE AI)',
                subtitle: 'Giải trình tính toán rủi ro đa tiêu chí SVPS (PhoBERT + Sentiment + Dictionary + Spatio-temporal + History)',
                icon: Icons.calculate_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Formula breakdown box
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Công thức chuẩn hóa chuẩn hệ thống:',
                                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: Color(0xFF0A3878)),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: riskColor,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '${riskLevel.toUpperCase()} (RiskScore: ${c.riskScore.toStringAsFixed(4)})',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: const Text(
                              'RiskScore = 0.35×T + 0.20×S + 0.15×K + 0.15×F + 0.15×H',
                              style: TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF033877)),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '= 0.35×(${c.toxicityScore.toStringAsFixed(4)}) + 0.20×(${c.sentimentScore.toStringAsFixed(4)}) + 0.15×(${c.keywordScore.toStringAsFixed(2)}) + 0.15×(${c.frequencyScore.toStringAsFixed(2)}) + 0.15×(${c.historyScore.toStringAsFixed(2)})',
                                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: Color(0xFF334155)),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '= ${(0.35 * c.toxicityScore).toStringAsFixed(4)} + ${(0.20 * c.sentimentScore).toStringAsFixed(4)} + ${(0.15 * c.keywordScore).toStringAsFixed(4)} + ${(0.15 * c.frequencyScore).toStringAsFixed(4)} + ${(0.15 * c.historyScore).toStringAsFixed(4)}',
                                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: Color(0xFF334155)),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '= ${c.riskScore.toStringAsFixed(4)}',
                                  style: const TextStyle(fontFamily: 'monospace', fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            '📌 Quy chuẩn ngưỡng phân loại:  [0.0 - 0.35): Thấp  |  [0.35 - 0.65): Trung bình  |  [0.65 - 0.80): Cao  |  [0.80 - 1.0]: Khẩn cấp',
                            style: TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Recommendation
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF86EFAC)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.recommend_rounded, size: 20, color: Color(0xFF16A34A)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Khuyến nghị xử lý tự động từ AI (Recommendation):',
                                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF166534)),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  c.aiRecommendation.isNotEmpty ? c.aiRecommendation : 'Cần cử cán bộ phụ trách xác minh và hỗ trợ kịp thời.',
                                  style: const TextStyle(fontSize: 13, color: Color(0xFF14532D), height: 1.45),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // ==============================================================
              // SECTION 3: CHỈ SỐ ĐÁNH GIÁ XAI CHI TIẾT (FORM /ADMIN FIELDSET)
              // ==============================================================
              _buildAdminCard(
                title: 'CHỈ SỐ ĐÁNH GIÁ XAI CHI TIẾT (KÈM MINH CHỨNG ĐÁNH GIÁ KẾ BÊN)',
                subtitle: 'Mỗi chỉ số bên dưới hiển thị ô giá trị nguyên bản đi kèm hộp minh chứng đánh giá nguồn gốc dữ liệu từ PhoBERT, TF-IDF, CSDL tần suất và tiền sử vi phạm.',
                icon: Icons.analytics_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildAdminScoreRow(
                      label: 'Toxicity score *',
                      score: c.toxicityScore,
                      evidence: _getToxicityEvidence(c.toxicityScore),
                      accentColor: c.toxicityScore <= 0.20 ? const Color(0xFF15803D) : c.toxicityScore <= 0.50 ? const Color(0xFFB45309) : const Color(0xFFB91C1C),
                      bgColor: c.toxicityScore <= 0.20 ? const Color(0xFFF0FDF4) : c.toxicityScore <= 0.50 ? const Color(0xFFFFFBEB) : const Color(0xFFFEF2F2),
                      borderColor: c.toxicityScore <= 0.20 ? const Color(0xFF22C55E) : c.toxicityScore <= 0.50 ? const Color(0xFFF59E0B) : const Color(0xFFEF4444),
                    ),
                    const SizedBox(height: 14),

                    _buildAdminScoreRow(
                      label: 'Sentiment score *',
                      score: c.sentimentScore,
                      evidence: _getSentimentEvidence(c.sentimentScore),
                      accentColor: c.sentimentScore <= 0.35 ? const Color(0xFF15803D) : c.sentimentScore <= 0.65 ? const Color(0xFFB45309) : const Color(0xFFB91C1C),
                      bgColor: c.sentimentScore <= 0.35 ? const Color(0xFFF0FDF4) : c.sentimentScore <= 0.65 ? const Color(0xFFFFFBEB) : const Color(0xFFFEF2F2),
                      borderColor: c.sentimentScore <= 0.35 ? const Color(0xFF22C55E) : c.sentimentScore <= 0.65 ? const Color(0xFFF59E0B) : const Color(0xFFEF4444),
                    ),
                    const SizedBox(height: 14),

                    _buildAdminScoreRow(
                      label: 'Keyword score *',
                      score: c.keywordScore,
                      evidence: _getKeywordEvidence(c.keywordScore),
                      accentColor: c.keywordScore == 0.0 ? const Color(0xFF15803D) : c.keywordScore <= 0.3 ? const Color(0xFF1D4ED8) : c.keywordScore <= 0.7 ? const Color(0xFFB45309) : const Color(0xFFB91C1C),
                      bgColor: c.keywordScore == 0.0 ? const Color(0xFFF0FDF4) : c.keywordScore <= 0.3 ? const Color(0xFFEFF6FF) : c.keywordScore <= 0.7 ? const Color(0xFFFFFBEB) : const Color(0xFFFEF2F2),
                      borderColor: c.keywordScore == 0.0 ? const Color(0xFF22C55E) : c.keywordScore <= 0.3 ? const Color(0xFF3B82F6) : c.keywordScore <= 0.7 ? const Color(0xFFF59E0B) : const Color(0xFFEF4444),
                    ),
                    const SizedBox(height: 14),

                    _buildAdminScoreRow(
                      label: 'Frequency score *',
                      score: c.frequencyScore,
                      evidence: _getFrequencyEvidence(c.frequencyScore, c.location),
                      accentColor: c.frequencyScore <= 0.20 ? const Color(0xFF15803D) : c.frequencyScore <= 0.60 ? const Color(0xFFB45309) : const Color(0xFFB91C1C),
                      bgColor: c.frequencyScore <= 0.20 ? const Color(0xFFF0FDF4) : c.frequencyScore <= 0.60 ? const Color(0xFFFFFBEB) : const Color(0xFFFEF2F2),
                      borderColor: c.frequencyScore <= 0.20 ? const Color(0xFF22C55E) : c.frequencyScore <= 0.60 ? const Color(0xFFF59E0B) : const Color(0xFFEF4444),
                    ),
                    const SizedBox(height: 14),

                    _buildAdminScoreRow(
                      label: 'History score *',
                      score: c.historyScore,
                      evidence: _getHistoryEvidence(c.historyScore, c.reporterName),
                      accentColor: c.historyScore == 0.0 ? const Color(0xFF15803D) : c.historyScore < 1.0 ? const Color(0xFFB45309) : const Color(0xFFB91C1C),
                      bgColor: c.historyScore == 0.0 ? const Color(0xFFF0FDF4) : c.historyScore < 1.0 ? const Color(0xFFFFFBEB) : const Color(0xFFFEF2F2),
                      borderColor: c.historyScore == 0.0 ? const Color(0xFF22C55E) : c.historyScore < 1.0 ? const Color(0xFFF59E0B) : const Color(0xFFEF4444),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // ==============================================================
              // SECTION 4: CAN THIỆP & CẬP NHẬT CSDL (HUMAN INTERVENTION)
              // ==============================================================
              _buildAdminCard(
                title: 'CAN THIỆP CÓ CON NGƯỜI GIÁM SÁT (HUMAN INTERVENTION)',
                subtitle: 'Cán bộ xử lý cập nhật trạng thái hồ sơ và ghi chú nghiệp vụ can thiệp trực tiếp vào Database',
                icon: Icons.manage_accounts_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Cập nhật trạng thái hồ sơ:',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF1E293B)),
                        ),
                        const SizedBox(width: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _detailCaseStatus,
                              items: const [
                                DropdownMenuItem(value: 'New', child: Text('Mới tiếp nhận (New)')),
                                DropdownMenuItem(value: 'In Progress', child: Text('Đang thụ lý (In Progress)')),
                                DropdownMenuItem(value: 'Resolved', child: Text('Đã giải quyết (Resolved)')),
                                DropdownMenuItem(value: 'Escalated', child: Text('Chuyển cấp khẩn cấp (Escalated)')),
                              ],
                              onChanged: (val) {
                                if (val != null) setState(() => _detailCaseStatus = val);
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    const Text(
                      'Ghi chú can thiệp / Biên bản xử lý:',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF1E293B)),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _detailNotesController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        hintText: 'Nhập ghi chú can thiệp của cán bộ/giáo viên, biên bản hòa giải hoặc hướng xử lý...',
                        hintStyle: const TextStyle(fontSize: 12.5),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                    const SizedBox(height: 16),

                    Row(
                      children: [
                        ElevatedButton.icon(
                          onPressed: _isUpdatingStatus ? null : _handleUpdateCaseStatus,
                          icon: _isUpdatingStatus
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.save_rounded, size: 16),
                          label: Text(_isUpdatingStatus ? 'Đang lưu...' : 'LƯU CẬP NHẬT TRẠNG THÁI VÀO CSDL'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF033877),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton(
                          onPressed: () => setState(() => _selectedDetailCase = null),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            foregroundColor: const Color(0xFF64748B),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                          ),
                          child: const Text('QUAY LẠI DANH SÁCH'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // ==============================================================
              // SECTION 5: THÔNG TIN KỸ THUẬT (COLLAPSE/INFO)
              // ==============================================================
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, size: 16, color: Color(0xFF64748B)),
                    const SizedBox(width: 8),
                    Text(
                      'Phiên bản mô hình AI: ${c.modelVersion}  •  Thời gian phân tích: ${c.createdAt}',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAdminCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFCBD5E1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(11)),
              border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 16, color: const Color(0xFF033877)),
                    const SizedBox(width: 8),
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: Color(0xFF033877),
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: child,
          ),
        ],
      ),
    );
  }

  Widget _buildAdminFieldGrid(List<_AdminFieldItem> fields) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 600;
        return Wrap(
          spacing: 16,
          runSpacing: 12,
          children: fields.map((f) {
            final w = isNarrow ? constraints.maxWidth : (constraints.maxWidth - 16) / 2;
            return SizedBox(
              width: w,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      f.label,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    SelectableText(
                      f.value,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildAdminScoreRow({
    required String label,
    required double score,
    required String evidence,
    required Color accentColor,
    required Color bgColor,
    required Color borderColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label.replaceAll(' *', ''),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
            ),
            const Text(
              ' *',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFFEF4444)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < 650;
            final scoreWidget = Container(
              width: isNarrow ? constraints.maxWidth : 120,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFF94A3B8), width: 1.2),
              ),
              alignment: Alignment.center,
              child: Text(
                score.toStringAsFixed(4),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: Color(0xFF0F172A),
                ),
              ),
            );

            final evidenceWidget = Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(6),
                border: Border(
                  left: BorderSide(color: borderColor, width: 4),
                  top: BorderSide(color: borderColor.withValues(alpha: 0.2)),
                  right: BorderSide(color: borderColor.withValues(alpha: 0.2)),
                  bottom: BorderSide(color: borderColor.withValues(alpha: 0.2)),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '🔍 Minh chứng đánh giá: ',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: accentColor),
                  ),
                  Expanded(
                    child: Text(
                      evidence,
                      style: TextStyle(fontSize: 12.5, color: accentColor, height: 1.45),
                    ),
                  ),
                ],
              ),
            );

            if (isNarrow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  scoreWidget,
                  const SizedBox(height: 6),
                  evidenceWidget,
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                scoreWidget,
                const SizedBox(width: 14),
                Expanded(child: evidenceWidget),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _AdminFieldItem {
  final String label;
  final String value;
  const _AdminFieldItem({required this.label, required this.value});
}

class _TeacherTabItem {
  final String title;
  final IconData icon;

  const _TeacherTabItem({
    required this.title,
    required this.icon,
  });
}
