import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:map_location_picker/map_location_picker.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'web_utils/web_utils.dart';
import '../data/case_service.dart';
import '../data/evidence_files.dart';
import '../data/notification_service.dart';
import 'package:flutter/material.dart';
import '../../auth/domain/auth_models.dart';
import 'widgets/account_profile_dialog.dart';
import 'widgets/case_dispatch_panel.dart';
import 'widgets/case_explanation.dart';
import 'widgets/priority_review.dart';
import 'widgets/report_form_fields.dart';
import 'widgets/teacher_admin_dashboard.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/localization/app_language.dart';
import '../../../core/constants/choice_labels.dart';
import '../../../core/network/api_session.dart';
import '../../../core/theme/portal_theme.dart';
import '../../portal/presentation/widgets/floating_sos_button.dart';
import '../../portal/presentation/widgets/portal_footer.dart';
import '../../portal/presentation/widgets/portal_header.dart';
import '../../portal/presentation/widgets/portal_home_content.dart';
import '../../portal/presentation/widgets/portal_left_sidebar.dart';
import '../../portal/presentation/widgets/quick_report_dialogs.dart';

class TeacherDashboardScreen extends StatefulWidget {
  final bool isAdmin;

  const TeacherDashboardScreen({super.key, this.isAdmin = false});

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  final GlobalKey<ScaffoldState> _portalScaffoldKey = GlobalKey<ScaffoldState>();
  String _portalSection = 'home';
  String _portalSearchQuery = '';
  int? _portalUtilityToExpand;

  int _selectedIndex = 0;

  // Thông tin thật được nạp từ phiên đăng nhập
  String _userFullName = '';
  String _userEmail = '';
  String _userIdCode = '';
  String _userDepartment = '';
  String _userRole = 'Giảng viên';
  String _portalRole = 'teacher';

  bool get _canManageDispatch =>
      widget.isAdmin ||
      _portalRole == 'admin' ||
      _portalRole == 'student_affairs' ||
      ApiSession.instance.canManageDispatch;

  void _applyCaseUpdate(CaseModel updated) {
    setState(() {
      _selectedDetailCase = updated;
      _detailCaseStatus = updated.status;
      final idx = _dbCases.indexWhere((it) => it.id == updated.id);
      if (idx != -1) {
        _dbCases = List.of(_dbCases)..[idx] = updated;
      } else {
        _dbCases = [updated, ..._dbCases];
      }
    });
  }

  bool _initializedUser = false;
  final TextEditingController _reportController = TextEditingController();
  final TextEditingController _locationController =
      TextEditingController(text: 'Khuôn viên trường học');
  /// Mã loại vụ việc; ChoiceLabels.autoDetect ('') = để AI tự nhận diện.
  String _incidentCategory = ChoiceLabels.autoDetect;
  ReportPeople _people = ReportPeople.empty;
  /// Báo cáo của cán bộ mặc định mức ưu tiên Cao (mã).
  final String _priorityLevel = 'high';
  final TextEditingController _searchMapController = TextEditingController(
    text: 'Trường Đại học Kinh tế - Luật (UEL)',
  );
  String _detailedLocation = 'Tòa A';
  String _gpsCoordsDisplay = '10.870389, 106.778278';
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
  /// Bộ lọc danh sách vụ việc: all / in_progress / urgent / done
  String _casesStatusFilter = 'all';
  String _casesSearchQuery = '';
  static const int _pageSize = 50;

  CaseModel? _selectedDetailCase;
  String _detailCaseStatus = 'new';

  /// Danh sách trạng thái hồ sơ (mã lưu CSDL -> nhãn hiển thị theo ngôn ngữ).
  Map<String, String> get _caseStatusOptions => {
        for (final code in ChoiceLabels.statuses.keys) code: ChoiceLabels.status(code, isVi: s.isVi),
      };
  final TextEditingController _detailNotesController = TextEditingController();
  bool _isUpdatingStatus = false;

  void _openCaseDetail(CaseModel c) {
    setState(() {
      _selectedDetailCase = c;
      _detailCaseStatus = c.status;
      _detailNotesController.text = '';
    });
  }

  Future<void> _reviewPriority(CaseModel c) async {
    final updated = await showPriorityReviewDialog(context, c, _caseService, isVi: s.isVi);
    if (updated == null || !mounted) return;
    setState(() {
      _selectedDetailCase = updated;
      final idx = _dbCases.indexWhere((it) => it.id == updated.id);
      if (idx != -1) _dbCases = List.of(_dbCases)..[idx] = updated;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Đã xác nhận mức xử lý ${ChoiceLabels.level(updated.priority, isVi: s.isVi)} '
          'cho hồ sơ #CASE-${updated.id.toString().padLeft(4, '0')}.'),
      backgroundColor: const Color(0xFF033877),
    ));
  }

  Future<void> _handleUpdateCaseStatus() async {
    if (_selectedDetailCase == null) return;
    setState(() => _isUpdatingStatus = true);
    try {
      // Server trả về hồ sơ mới (có lịch sử xử lý) nên chỉ cập nhật đúng vụ này
      final updatedCase = await _caseService.updateCaseStatus(_selectedDetailCase!.id, _detailCaseStatus,
          note: _detailNotesController.text.trim());
      if (updatedCase != null) {
        if (!mounted) return;
        setState(() {
          _selectedDetailCase = updatedCase;
          _detailNotesController.clear();
          final idx = _dbCases.indexWhere((it) => it.id == updatedCase.id);
          if (idx != -1) {
            _dbCases = List.of(_dbCases)..[idx] = updatedCase;
          }
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Đã lưu hồ sơ #CASE-${updatedCase.id.toString().padLeft(4, '0')}: ${ChoiceLabels.status(_detailCaseStatus, isVi: s.isVi)}.'),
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

  final GlobalKey _notifKey = GlobalKey();
  final NotificationService _notificationService = NotificationService();
  NotificationFeed _notifFeed = NotificationFeed.empty;

  Future<void> _loadNotifications() async {
    try {
      final feed = await _notificationService.fetch();
      if (mounted) setState(() => _notifFeed = feed);
    } catch (_) {
      // mất mạng: giữ danh sách cũ
    }
  }

  Future<void> _markAllNotificationsRead() async {
    _closeNotificationPopup();
    try {
      await _notificationService.markAllRead();
    } catch (_) {}
    await _loadNotifications();
  }
  OverlayEntry? _notifOverlay;

  Future<void> _toggleNotificationPopup() async {
    if (_notifOverlay != null) {
      _closeNotificationPopup();
    } else {
      await _loadNotifications();
      if (mounted) _openNotificationPopup();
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

    final notifs = _notifFeed.items.map((n) => (
          icon: n.isCritical ? Icons.emergency_outlined : (n.isAlert ? Icons.warning_amber_rounded : Icons.info_rounded),
          color: n.isCritical ? const Color(0xFFEF4444) : (n.isAlert ? const Color(0xFFF59E0B) : const Color(0xFF033877)),
          title: n.content,
          time: n.timeAgo(isVi: s.isVi),
          unread: !n.isRead,
        )).toList();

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
                              child: Text(
                                '${_notifFeed.unread} mới',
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
                      if (notifs.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(18),
                          child: Text('Chưa có thông báo nào.',
                              textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8))),
                        ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 360),
                        child: SingleChildScrollView(
                          child: Column(children: [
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
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: const Color(0xFF0F172A),
                                          fontWeight: n.unread ? FontWeight.w700 : FontWeight.w400,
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
                          ]),
                        ),
                      ),
                      const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      InkWell(
                        onTap: _markAllNotificationsRead,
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
    _notifOverlay?.remove();
    _notifOverlay = null;
    AppLanguage.instance.localeNotifier.removeListener(_onLocaleChanged);
    _reportController.dispose();
    _locationController.dispose();
    _searchMapController.dispose();
    _detailNotesController.dispose();
    super.dispose();
  }

  Future<void> _loadCases() async {
    setState(() => _loadingDbCases = true);
    try {
      // Server xác định quyền xem theo token đăng nhập
      final cases = await _caseService.fetchCases();
      _loadNotifications();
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
          _portalRole = args.portalRole;
          _userDepartment = (args.department != null && args.department!.isNotEmpty)
              ? args.department!
              : switch (args.portalRole) {
                  'student_affairs' => 'Phòng Công tác Sinh viên',
                  'counselor' => 'Tổ Tư vấn Tâm lý',
                  _ => 'Ban Giám hiệu và Quản trị',
                };
          _userRole = switch (args.portalRole) {
            'admin' => 'Quản trị viên',
            'student_affairs' => 'Phòng Công tác Sinh viên',
            'counselor' => 'Tư vấn viên tâm lý',
            _ => args.role == AuthRole.admin ? 'Quản trị viên' : 'Giảng viên / Cố vấn',
          };
        });
        // Danh sách vụ đã được tải trong initState (token có sẵn từ lúc đăng nhập), không tải lại ở đây
      } else if (widget.isAdmin) {
        setState(() {
          _portalRole = 'admin';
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

  void _selectPortalSection(String id) {
    setState(() {
      _portalSection = id;
      _selectedDetailCase = null;
      switch (id) {
        case 'overview':
          _selectedIndex = 0;
        case 'create':
          _selectedIndex = 1;
        case 'sos':
          _selectedIndex = 2;
          _loadCases();
        case 'all_cases':
          _selectedIndex = 3;
          _casesStatusFilter = 'all';
          _casesPage = 1;
          _loadCases();
        case 'in_progress_cases':
          _selectedIndex = 3;
          _casesStatusFilter = 'in_progress';
          _casesPage = 1;
          _loadCases();
        case 'resolved_cases':
          _selectedIndex = 3;
          _casesStatusFilter = 'done';
          _casesPage = 1;
          _loadCases();
        case 'notifications':
          _loadNotifications();
        default:
          break;
      }
    });
  }

  List<PortalSidebarItem> _buildPortalSidebarItems() {
    final sosCount = _dbCases
        .where((c) => c.reportType == 'sos' || c.priority == 'critical')
        .where((c) => !ChoiceLabels.isDone(c.status))
        .length;
    final inProgressCount = _dbCases.where((c) => !ChoiceLabels.isDone(c.status)).length;
    final resolvedCount = _dbCases.where((c) => ChoiceLabels.isDone(c.status)).length;

    return [
      PortalSidebarItem(
        id: 'home',
        label: s.isVi ? 'Trang chủ & Tin tức' : 'Home & News',
        icon: Icons.home_rounded,
      ),
      PortalSidebarItem(
        id: 'overview',
        label: s.isVi ? 'Tổng quan điều phối' : 'Dispatch Overview',
        icon: Icons.dashboard_outlined,
      ),
      PortalSidebarItem(
        id: 'sos',
        label: s.isVi ? 'Hàng chờ SOS' : 'Emergency Queue',
        icon: Icons.emergency_outlined,
        badgeCount: sosCount,
        badgeColor: PortalColors.sosRed,
      ),
      PortalSidebarItem(
        id: 'all_cases',
        label: s.isVi ? 'Tất cả tin báo' : 'All Cases',
        icon: Icons.folder_copy_outlined,
        badgeCount: _dbCases.length,
        badgeColor: PortalColors.primaryBlue,
      ),
      PortalSidebarItem(
        id: 'in_progress_cases',
        label: s.isVi ? 'Tin đang xử lý' : 'In Progress',
        icon: Icons.pending_actions_rounded,
        badgeCount: inProgressCount,
        badgeColor: PortalColors.warningOrange,
      ),
      PortalSidebarItem(
        id: 'resolved_cases',
        label: s.isVi ? 'Các tin đã xử lý' : 'Resolved Cases',
        icon: Icons.check_circle_outline_rounded,
        badgeCount: resolvedCount,
        badgeColor: PortalColors.successGreen,
      ),
      PortalSidebarItem(
        id: 'notifications',
        label: s.isVi ? 'Xem thông báo' : 'Notifications',
        icon: Icons.notifications_none_rounded,
        badgeCount: _notifFeed.unread,
        badgeColor: PortalColors.sosRed,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 1024;
    final sidebarItems = _buildPortalSidebarItems();

    final sidebarWidget = PortalLeftSidebar(
      selectedId: _portalSection,
      items: sidebarItems,
      isLoggedIn: true,
      onSelectItem: _selectPortalSection,
      onTapCreateReport: () => _selectPortalSection('create'),
      onTapSos: () => _selectPortalSection('sos'),
      onTapLogin: () => Navigator.of(context).pushReplacementNamed('/auth'),
    );

    Widget workspaceBody;
    if (_selectedDetailCase != null) {
      workspaceBody = _buildCaseDetailPage(_selectedDetailCase!);
    } else if (_portalSection == 'home') {
      workspaceBody = LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isDesktop ? 28 : 14,
                    vertical: isDesktop ? 24 : 16,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1160),
                      child: PortalHomeContent(
                        searchQuery: _portalSearchQuery,
                        externalUtilityIndex: _portalUtilityToExpand,
                        onTapCreateReport: () => _selectPortalSection('create'),
                        onTapSos: () => _selectPortalSection('sos'),
                        onTapTrackCode: (code) =>
                            showAnonymousTrackDialog(context, initialCode: code),
                        onTapCounseling: () => _selectPortalSection('all_cases'),
                      ),
                    ),
                  ),
                ),
                const PortalFooter(),
              ],
            ),
          ),
        ),
      );
    } else if (_portalSection == 'notifications') {
      workspaceBody = LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isDesktop ? 28 : 14,
                    vertical: isDesktop ? 24 : 16,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1160),
                      child: _buildNotificationsSectionPage(),
                    ),
                  ),
                ),
                const PortalFooter(),
              ],
            ),
          ),
        ),
      );
    } else if (_selectedIndex == 0) {
      workspaceBody = TeacherAdminDashboard(
        key: ValueKey(_userEmail),
        userFullName: _userFullName,
        userRole: _userRole,
        userDepartment: _userDepartment,
        userId: _userEmail,
        isAdmin: widget.isAdmin,
        cases: _dbCases,
        loading: _loadingDbCases,
        onRefresh: _loadCases,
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
        onCreateReportPressed: () => _selectPortalSection('create'),
      );
    } else {
      workspaceBody = _buildSubPanels();
    }

    return Scaffold(
      key: _portalScaffoldKey,
      backgroundColor: PortalColors.canvas,
      drawer: isDesktop
          ? null
          : Drawer(
              child: SafeArea(
                child: PortalLeftSidebar(
                  selectedId: _portalSection,
                  items: sidebarItems,
                  isLoggedIn: true,
                  onSelectItem: _selectPortalSection,
                  onTapCreateReport: () => _selectPortalSection('create'),
                  onTapSos: () => _selectPortalSection('sos'),
                  onTapLogin: () => Navigator.of(context).pushReplacementNamed('/auth'),
                  isDrawer: true,
                ),
              ),
            ),
      floatingActionButton: FloatingSosButton(
        onPressed: () => showQuickSosDialog(context),
      ),
      body: Column(
        children: [
          PortalHeader(
            isLoggedIn: true,
            userFullName: _userFullName,
            userRoleLabel: _userRole,
            unreadNotifications: _notifFeed.unread,
            activeNav: _portalSection == 'home' ? 'home' : 'workspace',
            onTapMenuDrawer: isDesktop
                ? null
                : () => _portalScaffoldKey.currentState?.openDrawer(),
            onTapHome: () {
              setState(() {
                _portalSection = 'home';
                _selectedDetailCase = null;
                _portalSearchQuery = '';
              });
            },
            onTapAbout: () => showPortalAboutDialog(
              context,
              onTapReport: () => _selectPortalSection('create'),
            ),
            onTapReport: () => _selectPortalSection('create'),
            onTapOldReports: () => _selectPortalSection('all_cases'),
            onTapCounseling: () => _selectPortalSection('all_cases'),
            onTapSafeZones: () {
              setState(() {
                _portalSection = 'home';
                _selectedDetailCase = null;
                _portalUtilityToExpand = 1;
              });
            },
            onTapHandbook: () {
              setState(() {
                _portalSection = 'home';
                _selectedDetailCase = null;
                _portalUtilityToExpand = 2;
              });
            },
            onTapSos: () => _selectPortalSection('sos'),
            onTapNotifications: () => _selectPortalSection('notifications'),
            onTapLogin: () => Navigator.of(context).pushReplacementNamed('/auth'),
            onTapRegister: () => Navigator.of(context).pushReplacementNamed('/register'),
            onTapAccount: _showAccountDialog,
            onTapLogout: () {
              ApiSession.instance.logout();
              Navigator.of(context).pushReplacementNamed('/');
            },
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isDesktop) sidebarWidget,
                Expanded(child: workspaceBody),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationsSectionPage() {
    final items = _notifFeed.items;
    return Container(
      decoration: PortalTheme.cardDecoration(),
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.notifications_active_rounded, color: PortalColors.navy),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  s.isVi ? 'THÔNG BÁO HỆ THỐNG & SLA' : 'SYSTEM & SLA NOTIFICATIONS',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: PortalColors.navy,
                  ),
                ),
              ),
              if (_notifFeed.unread > 0)
                TextButton.icon(
                  onPressed: _markAllNotificationsRead,
                  icon: const Icon(Icons.done_all_rounded, size: 17),
                  label: Text(s.isVi ? 'Đánh dấu đã đọc' : 'Mark all read'),
                ),
              IconButton(
                tooltip: s.isVi ? 'Làm mới' : 'Refresh',
                onPressed: _loadNotifications,
                icon: const Icon(Icons.refresh_rounded, color: PortalColors.navy),
              ),
            ],
          ),
          const Divider(height: 24, color: PortalColors.divider),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  s.isVi ? 'Hiện chưa có thông báo mới.' : 'No notifications yet.',
                  style: const TextStyle(color: PortalColors.textMuted),
                ),
              ),
            )
          else
            Column(
              children: [
                for (final n in items)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: n.isRead ? PortalColors.canvas : PortalColors.skyTint,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: n.isRead ? PortalColors.border : PortalColors.skyBorder,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          n.isCritical
                              ? Icons.emergency_rounded
                              : n.isAlert
                                  ? Icons.warning_amber_rounded
                                  : Icons.notifications_rounded,
                          size: 20,
                          color: n.isCritical
                              ? PortalColors.sosRed
                              : n.isAlert
                                  ? PortalColors.warningOrange
                                  : PortalColors.primaryBlue,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                n.content,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: n.isRead ? FontWeight.w500 : FontWeight.w700,
                                  color: PortalColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                n.timeAgo(isVi: s.isVi),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: PortalColors.textMuted,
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
        ],
      ),
    );
  }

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
                            if (_notifFeed.unread > 0)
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
                    ApiSession.instance.logout();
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
          ApiSession.instance.logout();
          Navigator.of(context).pop();
          Navigator.of(context).pushReplacementNamed('/auth');
        },
      ),
    );
  }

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
            UploadedFile(name: name, size: EvidenceFiles.formatBytes(size), bytes: bytes),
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
        final cleanGps = locationStr.replaceAll('Tọa độ GPS: ', '').replaceAll('GPS: ', '').trim();
        _gpsCoordsDisplay = cleanGps.isNotEmpty ? cleanGps : locationStr;
        _locationController.text = locationStr;
      });
    }
  }

  Future<void> _openMapPicker() async {
    final parts = _gpsCoordsDisplay.split(',');
    final initLat = parts.length == 2 ? double.tryParse(parts[0].trim()) : null;
    final initLng = parts.length == 2 ? double.tryParse(parts[1].trim()) : null;
    final picked = await showDialog<PickedLocation>(
      context: context,
      builder: (ctx) => LocationPickerDialog(
        initial: PickedLocation(
          latitude: initLat ?? 10.870389,
          longitude: initLng ?? 106.778278,
          addressText: _searchMapController.text,
        ),
        apiBaseUrl: ApiEndpoints.baseUrl,
        userAgentPackageName: 'com.uel.svps',
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (picked.hasCoordinates) {
        _gpsCoordsDisplay =
            '${picked.latitude!.toStringAsFixed(6)}, ${picked.longitude!.toStringAsFixed(6)}';
      }
      final addr = (picked.addressText ?? '').trim();
      if (addr.isNotEmpty) {
        _searchMapController.text = addr;
        _locationController.text = addr;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(s.isVi ? 'Đã cập nhật vị trí từ bản đồ!' : 'Location updated from map!'),
        backgroundColor: const Color(0xFF033877),
      ),
    );
  }

  void _openGoogleMapsSearchDialog() {
    registerGMapEmbedView('gmap-interactive-view');
    final searchCtrl = TextEditingController(text: _searchMapController.text);

    final quickPlaces = [
      {
        'name': s.isVi ? 'Trường Đại học Kinh tế - Luật (UEL)' : 'University of Economics and Law (UEL)',
        'address': s.isVi ? '669 Quốc lộ 1A, Khu phố 3, Linh Xuân, TP. Thủ Đức' : '669 Highway 1A, Linh Xuan, Thu Duc City',
        'gps': '10.870389, 106.778278',
        'tag': s.isVi ? 'Trường Đại học Kinh tế - Luật (UEL)' : 'University of Economics and Law (UEL)',
      },
      {
        'name': s.isVi ? 'KTX khu B' : 'Dormitory Zone B',
        'address': s.isVi ? 'Khu đô thị ĐHQG-HCM, Đông Hòa, TP. Dĩ An' : 'VNU-HCM Urban Area, Dong Hoa, Di An',
        'gps': '10.884100, 106.803500',
        'tag': s.isVi ? 'KTX khu B' : 'Dormitory Zone B',
      },
      {
        'name': s.isVi ? 'KTX khu A' : 'Dormitory Zone A',
        'address': s.isVi ? 'Đường Tạ Quang Bửu, Linh Trung, TP. Thủ Đức' : 'Ta Quang Buu St, Linh Trung, Thu Duc City',
        'gps': '10.878500, 106.803000',
        'tag': s.isVi ? 'KTX khu A' : 'Dormitory Zone A',
      },
      {
        'name': s.isVi ? 'Trường Đại học Sư phạm Kỹ thuật (UTE)' : 'University of Technology and Education (UTE)',
        'address': s.isVi ? '1 Võ Văn Ngân, Linh Chiểu, TP. Thủ Đức' : '1 Vo Van Ngan, Linh Chieu, Thu Duc City',
        'gps': '10.851000, 106.772000',
        'tag': s.isVi ? 'Trường Đại học Sư phạm Kỹ thuật (UTE)' : 'University of Technology and Education (UTE)',
      },
    ];

    Map<String, String> selectedPlace = quickPlaces.firstWhere(
      (p) => p['name']!.toLowerCase() == _searchMapController.text.trim().toLowerCase(),
      orElse: () => quickPlaces.first,
    );
    updateGMapEmbedUrl(selectedPlace['gps']!);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960, maxHeight: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF033877).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.map_rounded, color: Color(0xFF033877), size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.isVi ? 'Google Maps - Tra cứu và Xác định vị trí' : 'Google Maps - Search & Location Picker',
                                style: const TextStyle(
                                  color: Color(0xFF033877),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 17,
                                ),
                              ),
                              Text(
                                s.isVi ? 'Xem bản đồ trực quan, tra cứu địa điểm hoặc chọn vị trí nhanh' : 'Interactive visual map, search places or select quick spots',
                                style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: searchCtrl,
                                autofocus: true,
                                onSubmitted: (val) {
                                  final q = val.trim();
                                  if (q.isNotEmpty) {
                                    final matched = quickPlaces.firstWhere(
                                      (p) => p['name']!.toLowerCase().contains(q.toLowerCase()) || q.toLowerCase().contains(p['name']!.toLowerCase()),
                                      orElse: () => <String, String>{},
                                    );
                                    if (matched.isNotEmpty) {
                                      setDialogState(() {
                                        selectedPlace = matched;
                                        searchCtrl.text = matched['name']!;
                                      });
                                      updateGMapEmbedUrl(matched['gps']!);
                                    } else {
                                      setDialogState(() {
                                        selectedPlace = {
                                          'name': q,
                                          'address': q,
                                          'gps': _gpsCoordsDisplay,
                                          'tag': q,
                                        };
                                      });
                                      updateGMapEmbedUrl(q);
                                    }
                                  }
                                },
                                decoration: InputDecoration(
                                  hintText: s.isVi ? 'Nhập tên địa điểm, phòng học, tòa nhà, địa chỉ...' : 'Enter location name, room, building, address...',
                                  prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF033877)),
                                  suffixIcon: searchCtrl.text.isNotEmpty
                                      ? IconButton(
                                          icon: const Icon(Icons.close_rounded, size: 18),
                                          onPressed: () {
                                            searchCtrl.clear();
                                            setDialogState(() {});
                                          },
                                        )
                                      : null,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(color: Color(0xFF033877), width: 1.5),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            ElevatedButton.icon(
                              onPressed: () {
                                final q = searchCtrl.text.trim();
                                if (q.isNotEmpty) {
                                  final matched = quickPlaces.firstWhere(
                                    (p) => p['name']!.toLowerCase().contains(q.toLowerCase()) || q.toLowerCase().contains(p['name']!.toLowerCase()),
                                    orElse: () => <String, String>{},
                                  );
                                  if (matched.isNotEmpty) {
                                    setDialogState(() {
                                      selectedPlace = matched;
                                      searchCtrl.text = matched['name']!;
                                    });
                                    updateGMapEmbedUrl(matched['gps']!);
                                  } else {
                                    setDialogState(() {
                                      selectedPlace = {
                                        'name': q,
                                        'address': q,
                                        'gps': _gpsCoordsDisplay,
                                        'tag': q,
                                      };
                                    });
                                    updateGMapEmbedUrl(q);
                                  }
                                }
                              },
                              icon: const Icon(Icons.travel_explore_rounded, size: 18, color: Colors.white),
                              label: Text(s.isVi ? 'Tìm trên Map' : 'Search Map', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF033877),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              Text(
                                s.isVi ? 'Vị trí nhanh:' : 'Quick spots:',
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
                              ),
                              const SizedBox(width: 8),
                              ...quickPlaces.map((p) {
                                final isSelected = p['name'] == selectedPlace['name'];
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ActionChip(
                                    label: Text(
                                      p['tag']!,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: isSelected ? Colors.white : const Color(0xFF033877),
                                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                      ),
                                    ),
                                    backgroundColor: isSelected ? const Color(0xFF033877) : const Color(0xFF033877).withValues(alpha: 0.06),
                                    side: BorderSide(
                                      color: isSelected ? const Color(0xFF033877) : const Color(0xFFCBD5E1),
                                      width: isSelected ? 1.5 : 1.0,
                                    ),
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    onPressed: () {
                                      setDialogState(() {
                                        selectedPlace = p;
                                        searchCtrl.text = p['name']!;
                                      });
                                      updateGMapEmbedUrl(p['gps']!);
                                    },
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                          color: const Color(0xFFF1F5F9),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: kIsWeb
                            ? const HtmlElementView(viewType: 'gmap-interactive-view')
                            : const Center(child: Text('Google Maps View (Web)')),
                      ),
                    ),
                  ),

                  Container(
                    margin: const EdgeInsets.only(top: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF8FAFC),
                      border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                      borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.pin_drop_rounded, color: Color(0xFFEA4335), size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                selectedPlace['name']!,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Color(0xFF0F172A)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                '${selectedPlace['address']!} • Tọa độ GPS: ${selectedPlace['gps']!}',
                                style: const TextStyle(fontSize: 12, color: Color(0xFF15803D), fontWeight: FontWeight.w600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                          child: Text(s.isVi ? 'Đóng' : 'Close', style: const TextStyle(color: Color(0xFF64748B))),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          onPressed: () {
                            setState(() {
                              _searchMapController.text = selectedPlace['name']!;
                              _gpsCoordsDisplay = selectedPlace['gps']!;
                              _locationController.text = '${selectedPlace['name']!} (GPS: ${selectedPlace['gps']!})';
                            });
                            Navigator.pop(ctx);
                          },
                          icon: const Icon(Icons.check_circle_rounded, size: 18, color: Colors.white),
                          label: Text(s.isVi ? 'Xác nhận vị trí này' : 'Confirm this location', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF033877),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _pickFiles() async {
    final picked = await EvidenceFiles.pick();
    if (picked.isNotEmpty && mounted) setState(() => _uploadedFiles.addAll(picked));
  }

  void _removeFile(UploadedFile file) {
    setState(() => _uploadedFiles.remove(file));
  }

  Future<void> _submitReport() async {
    final desc = _reportController.text.trim();
    if (desc.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.isVi ? 'Vui lòng nhập nội dung báo cáo sự việc!' : 'Please enter incident report details!'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final locQuery = _searchMapController.text.trim();
      final locDetail = _detailedLocation.trim();
      final fullLocation = [locQuery, locDetail, 'GPS: $_gpsCoordsDisplay']
          .where((e) => e.isNotEmpty)
          .join(' - ');

      final incType = _incidentCategory;

      final prepared = await EvidenceFiles.prepareForUpload(_uploadedFiles);
      final processedFiles = prepared.ready;
      if (prepared.skipped.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Không đọc được tệp: ${prepared.skipped.join(", ")} (đã bỏ qua).')));
      }

      await _caseService.submitReport(
        description: desc,
        location: fullLocation,
        // Ẩn danh thể hiện bằng việc không gửi user_id, không cần loại báo cáo riêng
        reportType: 'staff_report',
        incidentType: incType,
        priority: _priorityLevel,
        anonymous: _isAnonymous,
        files: processedFiles,
        victim: _people.victim,
        accused: _people.accused,
        accusedDescription: _people.accusedDescription,
      );

      _reportController.clear();
      _uploadedFiles.clear();
      _people = ReportPeople.empty;
      _isAnonymous = false;
      _loadCases();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(s.isVi ? 'Đã gửi báo cáo vi phạm thành công!' : 'Incident report submitted successfully!'),
            backgroundColor: const Color(0xFF033877),
          ),
        );
        setState(() => _selectedIndex = 3);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(s.isVi ? 'Lỗi khi gửi báo cáo: $e' : 'Error submitting report: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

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
                      Expanded(
                        child: Text(
                          s.isVi ? 'BÁO CÁO VI PHẠM VÀ SỰ CỐ HỌC ĐƯỜNG' : 'CAMPUS VIOLATION & INCIDENT REPORT',
                          style: const TextStyle(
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
                Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _buildTeacherActionCard(
                              title: _isRecordingAudio
                                  ? (s.isVi ? 'Đang ghi âm...' : 'Recording...')
                                  : (s.isVi ? 'Ghi âm thành file' : 'Record to file'),
                              icon: _isRecordingAudio ? Icons.stop_circle_rounded : Icons.mic_rounded,
                              color: _isRecordingAudio ? const Color(0xFFEF4444) : const Color(0xFF033877),
                              onTap: _toggleAudioRecording,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: _buildTeacherActionCard(
                              title: s.isVi ? 'Tải file lên' : 'Upload file',
                              icon: Icons.upload_file_rounded,
                              color: const Color(0xFF033877),
                              onTap: _pickFiles,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: _buildTeacherActionCard(
                              title: s.isVi ? 'Chụp hình' : 'Take photo',
                              icon: Icons.camera_alt_rounded,
                              color: const Color(0xFF10B981),
                              onTap: _captureImage,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                  children: [
                    const Icon(Icons.hub_outlined, color: Color(0xFF033877), size: 20),
                    const SizedBox(width: 8),
                    Text(
                      s.isVi ? 'Phân loại vụ việc' : 'Incident Classification',
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                IncidentTypeDropdown(
                  value: _incidentCategory,
                  isVi: s.isVi,
                  onChanged: (code) => setState(() => _incidentCategory = code),
                ),
                const SizedBox(height: 22),
                ReportPeopleFields(
                  value: _people,
                  isVi: s.isVi,
                  search: _caseService.searchPeople,
                  onChanged: (v) => setState(() => _people = v),
                ),
                const SizedBox(height: 22),

                Row(
                  children: [
                    const Icon(Icons.location_on, color: Color(0xFF033877), size: 20),
                    const SizedBox(width: 8),
                    Text(
                      s.isVi ? 'Địa điểm và Vị trí' : 'Location & Position',
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 6,
                      child: TextField(
                        controller: _searchMapController,
                        readOnly: true,
                        onTap: _openGoogleMapsSearchDialog,
                        style: const TextStyle(color: Color(0xFF1E293B), fontSize: 14),
                        decoration: InputDecoration(
                          labelText: s.isVi ? 'Tìm kiếm Google Maps' : 'Search Google Maps',
                          labelStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
                          prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF033877), size: 20),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.close_rounded, size: 16, color: Color(0xFF94A3B8)),
                            onPressed: () {
                              setState(() => _searchMapController.clear());
                            },
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(color: Color(0xFF033877), width: 1.5),
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 4,
                      child: CustomDropdownField(
                        label: s.isVi ? 'Vị trí chi tiết' : 'Detailed Location',
                        value: [
                          'Tòa A',
                          'Tòa B',
                          s.isVi ? 'Khuôn viên trường' : 'Campus grounds',
                          s.isVi ? 'Căn tin' : 'Cafeteria',
                          s.isVi ? 'Thư viện' : 'Library',
                          s.isVi ? 'Hội trường lớn' : 'Grand Auditorium',
                          s.isVi ? 'Sân thể thao' : 'Sports field',
                          s.isVi ? 'Bãi giữ xe' : 'Parking area',
                        ].contains(_detailedLocation)
                            ? _detailedLocation
                            : 'Tòa A',
                        prefixIcon: Icons.apartment_rounded,
                        items: [
                          'Tòa A',
                          'Tòa B',
                          s.isVi ? 'Khuôn viên trường' : 'Campus grounds',
                          s.isVi ? 'Căn tin' : 'Cafeteria',
                          s.isVi ? 'Thư viện' : 'Library',
                          s.isVi ? 'Hội trường lớn' : 'Grand Auditorium',
                          s.isVi ? 'Sân thể thao' : 'Sports field',
                          s.isVi ? 'Bãi giữ xe' : 'Parking area',
                        ],
                        onChanged: (val) {
                          setState(() => _detailedLocation = val);
                        },
                        onClear: () {
                          setState(() => _detailedLocation = 'Tòa A');
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF86EFAC)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Color(0xFF16A34A),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.my_location_rounded, color: Color(0xFF16A34A), size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.isVi ? 'Định vị GPS:' : 'GPS Location:',
                              style: const TextStyle(
                                color: Color(0xFF166534),
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              (s.isVi ? 'Tọa độ GPS: ' : 'GPS Coordinates: ') + _gpsCoordsDisplay,
                              style: const TextStyle(
                                color: Color(0xFF15803D),
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ElevatedButton.icon(
                            onPressed: _openMapPicker,
                            icon: const Icon(Icons.map_rounded, color: Colors.white, size: 16),
                            label: Text(
                              s.isVi ? 'Chọn trên bản đồ' : 'Pick on Map',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF033877),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: _fetchCurrentLocation,
                            icon: const Icon(Icons.my_location_rounded, color: Colors.white, size: 16),
                            label: Text(
                              s.isVi ? 'Lấy GPS' : 'Get GPS',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF16A34A),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                const SizedBox(height: 22),

                Row(
                              children: [
                                const Icon(Icons.description, color: Color(0xFF033877), size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  s.isVi ? 'Nội dung phản ánh sự việc *' : 'Incident Description *',
                                  style: const TextStyle(
                                    color: Color(0xFF0F172A),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              s.isVi
                                  ? 'Mô tả sự việc, đối tượng liên quan (hoặc gõ tóm tắt nếu trong tình huống khẩn cấp).'
                                  : 'Describe the incident, involved individuals (or write a summary in emergency situations).',
                              style: const TextStyle(
                                color: Color(0xFF64748B),
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _reportController,
                              maxLines: 6,
                              minLines: 4,
                              style: const TextStyle(color: Color(0xFF1E293B), fontSize: 14, height: 1.5),
                              decoration: InputDecoration(
                                hintText: s.isVi
                                    ? 'Nhập nội dung sự việc tại đây...\n'
                                      'Ví dụ: Bạn Nam lớp 11A bị nhóm học sinh chặn đường tại khu vực căn tin...'
                                    : 'Enter incident details here...\n'
                                      'For example: Student Nam in class 11A was intercepted by a group at the cafeteria...',
                                hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13.5, height: 1.5),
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
                                contentPadding: const EdgeInsets.all(14),
                                suffixIcon: Align(
                                  alignment: Alignment.bottomRight,
                                  widthFactor: 1.0,
                                  heightFactor: 1.0,
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 8, right: 8),
                                    child: Tooltip(
                                      message: s.isVi ? 'Nói để nhập văn bản' : 'Speech to text',
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(20),
                                        onTap: _toggleSTT,
                                        child: Padding(
                                          padding: const EdgeInsets.all(6),
                                          child: Icon(
                                            _isListening ? Icons.mic : Icons.mic_none_rounded,
                                            color: _isListening ? const Color(0xFFEF4444) : const Color(0xFF64748B),
                                            size: 22,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),

                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.shield_outlined, color: Color(0xFF64748B), size: 20),
                                  const SizedBox(width: 12),
                                  Text(
                                    s.isVi ? 'Ẩn danh' : 'Anonymous',
                                    style: const TextStyle(
                                      color: Color(0xFF1E293B),
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const Spacer(),
                                  Switch(
                                    value: _isAnonymous,
                                    activeThumbColor: Colors.white,
                                    activeTrackColor: const Color(0xFF033877),
                                    onChanged: (val) {
                                      setState(() => _isAnonymous = val);
                                    },
                                  ),
                                ],
                              ),
                            ),

                            if (_uploadedFiles.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Text(
                                    s.isVi ? 'Các file đã tải lên' : 'Uploaded files',
                                    style: const TextStyle(
                                      color: Color(0xFF033877),
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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
                              ..._uploadedFiles.map(
                                (file) => Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: const Color(0xFFE2E8F0)),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        file.isAudio ? Icons.audio_file_rounded : Icons.insert_drive_file_rounded,
                                        color: const Color(0xFF033877),
                                        size: 18,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          file.name,
                                          style: const TextStyle(color: Color(0xFF1E293B), fontSize: 13, fontWeight: FontWeight.w600),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: s.isVi ? 'Xóa' : 'Remove',
                                        icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 18),
                                        onPressed: () => _removeFile(file),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],

                            const SizedBox(height: 20),

                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: ElevatedButton.icon(
                                onPressed: _isSubmitting ? null : _submitReport,
                                icon: _isSubmitting
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                      )
                                    : const Icon(Icons.send_rounded, size: 18),
                                label: Text(
                                  _isSubmitting
                                      ? (s.isVi ? 'Đang gửi...' : 'Submitting...')
                                      : (s.isVi ? 'Gửi báo cáo sự việc' : 'Submit Incident Report'),
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF033877),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  elevation: 0,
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
        color: Colors.white,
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
                    shape: icon == Icons.mic_rounded || icon == Icons.stop_circle_rounded ? BoxShape.circle : BoxShape.rectangle,
                    borderRadius: icon == Icons.mic_rounded || icon == Icons.stop_circle_rounded ? null : BorderRadius.circular(8),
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
      return ChoiceLabels.isHighRisk(c.priority) || c.reportType == 'sos' || c.riskScore >= 0.65;
    }).toList();

    final totalPages = (sosCases.length / _pageSize).ceil();
    final safePage = _sosPage > totalPages && totalPages > 0 ? totalPages : _sosPage;
    final startIndex = (safePage - 1) * _pageSize;
    final pagedSos = sosCases.skip(startIndex).take(_pageSize).toList();
    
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
                              child: Text('#${c.id}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${ChoiceLabels.incident(c.incidentType, isVi: s.isVi)} - ${c.reporterName} (${c.location})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                                  const SizedBox(height: 3),
                                  Text(c.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            if (c.currentAssignment != null) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFFBFDBFE)),
                                ),
                                child: Text(
                                  c.currentAssignment!.assigneeName,
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF1D4ED8)),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            PriorityBadge(c, isVi: s.isVi),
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

              if (totalPages > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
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
                          'Trang $safePage / $totalPages',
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
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCaseManagement() {
    final query = _casesSearchQuery.trim().toLowerCase();
    final currentUid = int.tryParse(ApiSession.instance.userId ?? '');
    final filteredCases = _dbCases.where((c) {
      switch (_casesStatusFilter) {
        case 'mine':
          if (currentUid == null || c.currentAssignment?.assigneeId != currentUid) return false;
        case 'unassigned':
          if (c.currentAssignment != null) return false;
        case 'in_progress':
          if (c.status != 'in_progress' && c.status != 'escalated') return false;
        case 'urgent':
          if (c.reportType != 'sos' && !ChoiceLabels.isHighRisk(c.priority)) return false;
        case 'review':
          if (!c.needsConfirmation) return false;
        case 'done':
          if (!ChoiceLabels.isDone(c.status)) return false;
      }
      if (query.isNotEmpty) {
        final matchesId = c.id.toString().contains(query);
        final matchesType = c.incidentType.contains(query) ||
            ChoiceLabels.incident(c.incidentType, isVi: s.isVi).toLowerCase().contains(query);
        final matchesReporter = c.reporterName.toLowerCase().contains(query);
        final matchesLoc = c.location.toLowerCase().contains(query);
        final matchesDesc = c.description.toLowerCase().contains(query);
        if (!matchesId && !matchesType && !matchesReporter && !matchesLoc && !matchesDesc) {
          return false;
        }
      }
      return true;
    }).toList();
    if (_casesStatusFilter == 'review') {
      // Việc cần làm trước: mức cao nhất (mức tạm hoặc AI gợi ý), AI không chắc, vụ cũ trước (giống server)
      int top(CaseModel c) => [CaseModel.levelRank(c.priority), CaseModel.levelRank(c.aiSuggestedLevel)]
          .reduce((a, b) => a > b ? a : b);
      filteredCases.sort((a, b) {
        final byLevel = top(b).compareTo(top(a));
        if (byLevel != 0) return byLevel;
        if (a.aiNeedsReview != b.aiNeedsReview) return a.aiNeedsReview ? -1 : 1;
        return a.createdAt.compareTo(b.createdAt);
      });
    }

    final totalPages = (filteredCases.length / _pageSize).ceil();
    final safePage = _casesPage > totalPages && totalPages > 0 ? totalPages : _casesPage;
    final startIndex = (safePage - 1) * _pageSize;
    final pagedCases = filteredCases.skip(startIndex).take(_pageSize).toList();
    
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

            Row(
              children: [
                Expanded(
                    child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <String, String>{
                      'all': s.isVi ? 'Tất cả' : 'All',
                      'mine': s.isVi
                          ? 'Của tôi (${currentUid == null ? 0 : _dbCases.where((c) => c.currentAssignment?.assigneeId == currentUid).length})'
                          : 'Assigned to me',
                      if (_canManageDispatch)
                        'unassigned': s.isVi
                            ? 'Chưa phân công (${_dbCases.where((c) => c.currentAssignment == null).length})'
                            : 'Unassigned',
                      'in_progress': s.isVi ? 'Đang thụ lý' : 'In progress',
                      'urgent': s.isVi ? 'Khẩn cấp / SOS' : 'Urgent / SOS',
                      'review': s.isVi
                          ? 'Cần xác nhận mức (${_dbCases.where((c) => c.needsConfirmation).length})'
                          : 'To confirm (${_dbCases.where((c) => c.needsConfirmation).length})',
                      'done': s.isVi ? 'Đã giải quyết' : 'Resolved',
                    }.entries.map((e) {
                      final status = e.key;
                      final isSel = _casesStatusFilter == status;
                      return ChoiceChip(
                        label: Text(e.value),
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
                                      Flexible(
                                        flex: 0,
                                        child: Text(
                                          ChoiceLabels.incident(c.incidentType, isVi: s.isVi),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          '• ${c.reporterName}${c.location.isNotEmpty ? ' (${c.location})' : ''}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                                        ),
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
                                color: c.currentAssignment != null
                                    ? const Color(0xFFEFF6FF)
                                    : const Color(0xFFFFF7ED),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                c.currentAssignment != null
                                    ? c.currentAssignment!.assigneeName
                                    : 'Chưa phân công',
                                style: TextStyle(
                                  color: c.currentAssignment != null
                                      ? const Color(0xFF1D4ED8)
                                      : const Color(0xFFC2410C),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            PriorityBadge(c, isVi: s.isVi),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: ChoiceLabels.isDone(c.status)
                                    ? const Color(0xFFECFDF5)
                                    : c.status == 'in_progress'
                                        ? const Color(0xFFFEF3C7)
                                        : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                ChoiceLabels.status(c.status, isVi: s.isVi),
                                style: TextStyle(
                                  color: ChoiceLabels.isDone(c.status)
                                      ? const Color(0xFF059669)
                                      : c.status == 'in_progress'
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

              if (totalPages > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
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
                          'Trang $safePage / $totalPages',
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
                ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDateTime(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '—';
    final parsed = DateTime.tryParse(trimmed)?.toLocal();
    if (parsed == null) return trimmed;
    final dd = parsed.day.toString().padLeft(2, '0');
    final mm = parsed.month.toString().padLeft(2, '0');
    final hh = parsed.hour.toString().padLeft(2, '0');
    final min = parsed.minute.toString().padLeft(2, '0');
    return '$dd/$mm/${parsed.year} $hh:$min';
  }

  Widget _buildCaseDetailPage(CaseModel c) {
    final isResolved = ChoiceLabels.isDone(_detailCaseStatus);
    final isProcessing = _detailCaseStatus == 'in_progress';
    final isEscalated = _detailCaseStatus == 'escalated';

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
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _selectedDetailCase = null),
                    icon: const Icon(Icons.arrow_back_rounded, size: 16),
                    label: const Text('Quay lại danh sách'),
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
                      'Quản lý hồ sơ  /  #CASE-${c.id.toString().padLeft(4, '0')}',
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
                            ChoiceLabels.incident(c.incidentType, isVi: s.isVi),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Thời gian tiếp nhận: ${_formatDateTime(c.createdAt)}  •  Địa điểm: ${c.location.isNotEmpty ? c.location : "Khuôn viên trường"}',
                            style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        ChoiceLabels.status(_detailCaseStatus, isVi: s.isVi).toUpperCase(),
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: levelColor(c.priority),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'MỨC ${ChoiceLabels.level(c.priority, isVi: s.isVi).toUpperCase()}${c.priorityConfirmed ? '' : ' (TẠM)'}',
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

              PriorityReviewCard(c: c, isVi: s.isVi, onReview: () => _reviewPriority(c)),
              const SizedBox(height: 18),

              CaseDispatchCard(
                c: c,
                caseService: _caseService,
                canManageDispatch: _canManageDispatch,
                onCaseUpdated: _applyCaseUpdate,
              ),
              const SizedBox(height: 18),

              _buildAdminCard(
                title: 'THÔNG TIN VỤ VIỆC',
                subtitle: 'Nội dung người báo gửi và các thông tin liên quan',
                icon: Icons.assignment_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildAdminFieldGrid([
                      _AdminFieldItem(label: 'NGƯỜI BÁO CÁO', value: c.isAnonymous ? 'Ẩn danh' : '${c.reporterName}${c.reporterId.isNotEmpty ? ' (${c.reporterId})' : ''}'),
                      _AdminFieldItem(label: 'HÌNH THỨC', value: ChoiceLabels.reportType(c.reportType, isVi: s.isVi)),
                      _AdminFieldItem(label: 'NẠN NHÂN', value: c.victim?.label ?? 'Không ghi'),
                      _AdminFieldItem(
                          label: 'NGƯỜI BỊ PHẢN ÁNH',
                          value: c.accusedLabel.isEmpty ? 'Không ghi' : c.accusedLabel),
                      _AdminFieldItem(label: 'LOẠI VI PHẠM', value: ChoiceLabels.incident(c.incidentType, isVi: s.isVi)),
                      _AdminFieldItem(
                          label: 'MỨC XỬ LÝ',
                          value: '${ChoiceLabels.level(c.priority, isVi: s.isVi)}'
                              '${c.priorityConfirmed ? ' (đã xác nhận)' : ' (tạm, chưa xác nhận)'}'),
                      _AdminFieldItem(label: 'ĐỊA ĐIỂM', value: c.location.isNotEmpty ? c.location : 'Chưa xác định'),
                      _AdminFieldItem(label: 'THỜI GIAN GỬI', value: _formatDateTime(c.createdAt)),
                    ]),
                    if (c.latitude != null && c.longitude != null) ...[
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          const Icon(Icons.map_rounded, size: 16, color: Color(0xFF033877)),
                          const SizedBox(width: 6),
                          Text(
                            s.isVi ? 'BẢN ĐỒ VỊ TRÍ SỰ VIỆC:' : 'INCIDENT LOCATION MAP:',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
                          ),
                          const Spacer(),
                          Text(
                            '${c.latitude!.toStringAsFixed(6)}, ${c.longitude!.toStringAsFixed(6)}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF033877)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          height: 220,
                          decoration: BoxDecoration(
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: FlutterMap(
                            key: ValueKey('case_map_${c.id}_${c.latitude}_${c.longitude}'),
                            options: MapOptions(
                              initialCenter: LatLng(c.latitude!, c.longitude!),
                              initialZoom: 16.5,
                            ),
                            children: [
                              TileLayer(
                                urlTemplate: 'https://mt1.google.com/vt/lyrs=m&x={x}&y={y}&z={z}&hl=vi',
                                userAgentPackageName: 'com.uel.svps',
                              ),
                              MarkerLayer(
                                markers: [
                                  Marker(
                                    point: LatLng(c.latitude!, c.longitude!),
                                    width: 44,
                                    height: 44,
                                    child: const Icon(
                                      Icons.location_pin,
                                      color: Color(0xFFDC2626),
                                      size: 42,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),

                    const Text(
                      'NỘI DUNG PHẢN ÁNH:',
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

                    const Text(
                      'TỆP ĐÍNH KÈM:',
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
                        child: const Text('Không có tệp đính kèm.', style: TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8))),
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

              CaseExplanationCard(c: c, isVi: s.isVi),
              const SizedBox(height: 18),

              _buildAdminCard(
                title: 'XỬ LÝ HỒ SƠ',
                subtitle: 'Cập nhật trạng thái và ghi chú; ghi chú được lưu vào lịch sử xử lý bên dưới',
                icon: Icons.manage_accounts_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Trạng thái:',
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
                              // Giá trị phải nằm trong danh sách, nếu không DropdownButton sẽ báo lỗi
                              // (CSDL có thể chứa trạng thái lạ do nhập từ admin/seed).
                              value: _caseStatusOptions.containsKey(_detailCaseStatus) ? _detailCaseStatus : null,
                              hint: Text(ChoiceLabels.status(_detailCaseStatus, isVi: s.isVi)),
                              items: _caseStatusOptions.entries
                                  .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                                  .toList(),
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
                      'Ghi chú xử lý:',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF1E293B)),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _detailNotesController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        hintText: 'Ví dụ: đã gặp hai bạn, đã báo phụ huynh, hướng xử lý tiếp theo...',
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
                          label: Text(_isUpdatingStatus ? 'Đang lưu...' : 'Lưu'),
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
                          child: const Text('Quay lại danh sách'),
                        ),
                      ],
                    ),
                    if (c.history.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      const Text('Lịch sử xử lý:',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF1E293B))),
                      const SizedBox(height: 6),
                      for (final h in c.history)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 5),
                              child: Icon(Icons.circle, size: 7, color: Color(0xFF94A3B8)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text.rich(TextSpan(style: const TextStyle(fontSize: 12.5, height: 1.4), children: [
                                TextSpan(
                                    text: '${_formatDateTime(h.createdAt)} · ${h.user.isNotEmpty ? h.user : 'Hệ thống'} – ${h.action}. ',
                                    style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF334155))),
                                TextSpan(text: h.description, style: const TextStyle(color: Color(0xFF475569))),
                              ])),
                            ),
                          ]),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),

              CaseChatPanel(
                caseId: c.id,
                caseService: _caseService,
                isAnonymous: c.isAnonymous,
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }


  /// Thẻ "Độ tự tin của AI": xác suất nhãn được chọn, phân bố xác suất các nhãn, cờ khẩn cấp.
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


