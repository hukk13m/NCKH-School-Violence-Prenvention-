import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:map_location_picker/map_location_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../../core/config/api_config.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../core/i18n/language_controller.dart';
import '../../auth/domain/auth_models.dart';
import '../../chat/presentation/counseling_hub_screen.dart';
import '../../chat/presentation/counselor_chat_screen.dart';
import '../../sos/data/sos_offline_queue.dart';
import '../../sos/data/sos_user_store.dart';
import '../../sos/presentation/sos_entry_screen.dart';
import '../../sos/services/cadebot_voice_service.dart';
import '../data/case_service.dart';
import '../services/audio_recorder_service.dart';
import 'account_tab.dart';
import 'dashboard_nav_bar.dart';
import 'home_tab.dart';
import 'notifications_tab.dart';
import 'report_classification_section.dart';
import 'web_utils.dart';

enum _ReportListFilter { all, submitted, resolved, sos }

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with SingleTickerProviderStateMixin {
  int _selectedIndex = 0;
  int _mobileTabIndex = 0;
  int? _hoveredIndex;
  final ValueNotifier<int> _mobileUiNotifier = ValueNotifier<int>(0);

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _mobileUiNotifier.value++;
  }

  final CaseService _caseService = CaseService();
  final AudioRecorderService _audioRecorder = AudioRecorderService();
  final List<UploadedFile> _uploadedFiles = [];
  List<CaseModel> _historyCases = [];
  List<NotificationModel> _notifications = [];
  int _unreadNotifCount = 0;
  bool _isLoadingHistory = false;
  bool _isSubmitting = false;
  bool _isAnonymous = false;
  bool _isTrackingAnon = false;
  bool _initializedArgs = false;

  final TextEditingController _reportController = TextEditingController(
    text: '',
  );
  final TextEditingController _locationController = TextEditingController(
    text: '',
  );
  final TextEditingController _trackCodeController = TextEditingController(
    text: '',
  );

  // Coordinates come from the map picker and are cleared as soon as the user
  // edits the location text by hand, so a stale pin is never submitted.
  PickedLocation? _pickedLocation;
  String? _pickedDisplay;
  String _incidentCategory = MobileIncidentTypes.autoDetect;
  ReportPeople _reportPeople = ReportPeople.empty;

  // User Profile State
  String _authUserId = '';
  String _userFullName = 'Người dùng UEL';
  String _userEmail = 'user@uel.edu.vn';
  String _userIdCode = '';
  String _userDepartment = 'Khoa Kinh tế';
  String _userRole = 'Sinh viên UEL';

  String get _effectiveUserId =>
      _authUserId.trim().isNotEmpty ? _authUserId.trim() : _userIdCode.trim();

  _ReportListFilter _reportFilter = _ReportListFilter.all;

  bool get _isVietnamese => LanguageController.instance.isVietnamese;
  bool get _isTeacherRole =>
      _userRole.toLowerCase().contains('giảng') ||
      _userRole.toLowerCase().contains('teacher');
  bool get _hasNotification => _unreadNotifCount > 0;
  bool _isLoggedIn = true;

  // Audio Recording State
  bool _isRecordingAudio = false;

  // Speech-to-Text State
  late stt.SpeechToText _speechToText;
  bool _speechEnabled = false;
  bool _isListening = false;
  String _sttBaseText = '';
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  // GlobalKeys for header popup positioning
  final GlobalKey _langKey = GlobalKey();
  final GlobalKey _notifKey = GlobalKey();

  final List<_SidebarItem> _items = const [
    _SidebarItem(
      title: 'Báo cáo',
      icon: Icons.report_problem_outlined,
      subtitle: 'Gửi thông tin mới',
    ),
    _SidebarItem(
      title: 'SOS Khẩn cấp',
      icon: Icons.sos_outlined,
      subtitle: 'Cấp cứu / Khẩn cấp',
    ),
    _SidebarItem(
      title: 'Xem báo cáo cũ',
      icon: Icons.history_edu_outlined,
      subtitle: 'Lịch sử đã gửi',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _locationController.addListener(_onLocationTextChanged);
    _speechToText = stt.SpeechToText();
    _initSpeech();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.14).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _fetchHistory();
    _fetchNotifications();
    _flushSosQueue();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedArgs) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is AuthSession) {
        setState(() {
          if (args.fullName.isNotEmpty) {
            _userFullName = args.fullName;
          } else if (args.email.isNotEmpty) {
            _userFullName = args.email.split('@').first;
          }
          if (args.email.isNotEmpty) _userEmail = args.email;
          if (args.userId.isNotEmpty) {
            _authUserId = args.userId.trim();
            _userIdCode = args.userId;
          }
          _userRole = args.role == AuthRole.teacher
              ? 'Giảng viên UEL'
              : 'Sinh viên UEL';
          // Lưu để SOS nền có thể mở khi app bị thoát.
          SosUserStore().save(userId: _effectiveUserId, userName: _userFullName);
        });
        _fetchHistory();
        _fetchNotifications();
      }
      _initializedArgs = true;
    }
  }

  Future<void> _openSos() async {
    final result = await Navigator.of(context).push<int>(
      MaterialPageRoute<int>(
        builder: (_) =>
            SosEntryScreen(userId: _effectiveUserId, userName: _userFullName),
      ),
    );
    if (!mounted) return;
    if (result != null) {
      setState(() {
        _mobileTabIndex = result.clamp(0, 4).toInt();
        if (_mobileTabIndex == 2) _mobileTabIndex = 0;
        _selectedIndex = result == 1 ? 2 : 0;
      });
      if (_mobileTabIndex == 3) _fetchNotifications();
    }
    _fetchHistory();
  }

  Future<void> _openCreateReportScreen(AppDashboardStrings strings) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ListenableBuilder(
          listenable: Listenable.merge([
            _mobileUiNotifier,
            LanguageController.instance,
          ]),
          builder: (ctx, _) {
            final currentStrings = AppDashboardStrings(
              LanguageController.instance.locale,
            );
            return Scaffold(
              backgroundColor: const Color(0xFFF5F9FF),
              appBar: AppBar(
                backgroundColor: const Color(0xFF0D4D8A),
                foregroundColor: Colors.white,
                elevation: 0,
                title: Text(
                  currentStrings.createReportTitle,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: _buildReportPanel(currentStrings),
                ),
              ),
            );
          },
        ),
      ),
    );
    if (mounted) _fetchHistory();
  }

  Future<void> _openCounselingHub() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CounselingHubScreen(
          userId: _effectiveUserId,
          isTeacherOrCounselor: _isTeacherRole,
        ),
      ),
    );
    _fetchHistory();
    _fetchNotifications();
  }

  void _openCaseChat(int caseId, {String? anonymousCode}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CounselorChatScreen(
          caseId: caseId,
          userId: _effectiveUserId,
          anonymousCode: anonymousCode,
          isTeacherOrCounselor: _isTeacherRole,
        ),
      ),
    );
  }

  Future<void> _fetchNotifications() async {
    try {
      final res = await _caseService.fetchNotifications(
        userId: _effectiveUserId.isEmpty ? null : _effectiveUserId,
      );
      if (!mounted) return;
      setState(() {
        _notifications = res.items;
        _unreadNotifCount = res.unreadCount;
      });
    } catch (_) {}
  }

  Future<void> _flushSosQueue() async {
    try {
      await SosOfflineQueue().flush(_caseService);
    } catch (_) {
      // Không có mạng hoặc server chưa sẵn sàng; lần mở sau sẽ thử lại.
    }
  }

  Future<void> _fetchHistory() async {
    final uid = _effectiveUserId;
    if (uid.isEmpty) {
      if (mounted) {
        setState(() {
          _historyCases = [];
          _isLoadingHistory = false;
        });
      }
      return;
    }
    setState(() => _isLoadingHistory = true);
    try {
      final cases = await _caseService.fetchCases(userId: uid);
      if (mounted) {
        setState(() {
          _historyCases = cases;
          _isLoadingHistory = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingHistory = false);
      }
    }
  }

  Future<void> _initSpeech() async {
    try {
      _speechEnabled = await _speechToText.initialize(
        onError: (error) {
          if (mounted) {
            setState(() {
              _isListening = false;
            });
            _pulseController.stop();
          }
        },
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') &&
              mounted &&
              _isListening) {
            setState(() {
              _isListening = false;
            });
            _pulseController.stop();
          }
        },
      );
      setState(() {});
    } catch (_) {
      _speechEnabled = false;
    }
  }

  @override
  void dispose() {
    _locationController.removeListener(_onLocationTextChanged);
    _reportController.dispose();
    _locationController.dispose();
    _trackCodeController.dispose();
    _pulseController.dispose();
    if (_isListening) _speechToText.stop();
    if (_isRecordingAudio) {
      _audioRecorder.cancel();
      _isRecordingAudio = false;
    }
    _mobileUiNotifier.dispose();
    _audioRecorder.dispose();
    super.dispose();
  }

  // Ghi âm bằng chứng thành file .m4a để đính kèm báo cáo.
  Future<void> _toggleAudioRecording() async {
    if (_isRecordingAudio) {
      await _stopAudioRecording();
    } else {
      await _startAudioRecording();
    }
  }

  Future<void> _startAudioRecording() async {
    // Service nhận diện giọng nói đang giữ micro; tạm nhường lại để ghi âm.
    await CadeBotVoiceService().pauseVoiceListening();
    // Chờ Android giải phóng AudioRecord trước khi recorder mở micro.
    await Future<void>.delayed(const Duration(milliseconds: 250));

    final bool started;
    try {
      started = await _audioRecorder.start();
    } catch (e) {
      await CadeBotVoiceService().resumeVoiceListening();
      if (mounted) _showErrorSnack('Không thể bắt đầu ghi âm: $e');
      return;
    }

    if (!mounted) {
      await CadeBotVoiceService().resumeVoiceListening();
      return;
    }
    if (!started) {
      await CadeBotVoiceService().resumeVoiceListening();
      _showErrorSnack(
        'Không thể truy cập Microphone. Vui lòng cấp quyền micro cho ứng dụng.',
      );
      return;
    }

    setState(() => _isRecordingAudio = true);
    _showInfoSnack(
      'Đang ghi âm giọng nói... Bấm lại nút để dừng và lưu file.',
    );
  }

  Future<void> _stopAudioRecording() async {
    final recorded = await _audioRecorder.stop();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await CadeBotVoiceService().resumeVoiceListening();

    if (!mounted) return;
    setState(() => _isRecordingAudio = false);

    if (recorded == null) {
      _showErrorSnack('Không lưu được file ghi âm. Vui lòng thử lại.');
      return;
    }

    setState(() {
      _uploadedFiles.add(
        UploadedFile(
          name: recorded.name,
          size: 'Bản ghi âm',
          isAudio: true,
          path: recorded.path,
          blobUrl: recorded.blobUrl,
        ),
      );
    });
    _showSuccessSnack('Đã ghi âm và lưu file: ${recorded.name}');
  }

  // Speech-to-Text: Converts Voice directly real-time inside TextField
  Future<void> _toggleSTT() async {
    if (!_speechEnabled) {
      _showErrorSnack(
        kIsWeb
            ? 'Trình duyệt không hỗ trợ Nhận dạng giọng nói (STT). Hãy dùng Google Chrome hoặc Microsoft Edge.'
            : (_isVietnamese
                  ? 'Thiết bị chưa cấp quyền micro hoặc không hỗ trợ nhận dạng giọng nói (STT).'
                  : 'Microphone permission is missing or Speech-to-Text is unavailable on this device.'),
      );
      return;
    }
    if (_isListening) {
      await _speechToText.stop();
      setState(() {
        _isListening = false;
      });
      _pulseController.stop();
    } else {
      _sttBaseText = _reportController.text;
      setState(() {
        _isListening = true;
      });
      _pulseController.repeat(reverse: true);
      await _speechToText.listen(
        listenOptions: stt.SpeechListenOptions(
          localeId: _isVietnamese ? 'vi-VN' : 'en-US',
          partialResults: true,
          listenFor: const Duration(minutes: 5),
          pauseFor: const Duration(seconds: 5),
        ),
        onResult: (result) {
          if (!mounted) return;
          final recognized = result.recognizedWords.trim();
          if (recognized.isNotEmpty) {
            final prefix = _sttBaseText;
            final needSpace = prefix.isNotEmpty && !prefix.endsWith(' ');
            final fullText = prefix + (needSpace ? ' ' : '') + recognized;
            _reportController.text = fullText;
            _reportController.selection = TextSelection.fromPosition(
              TextPosition(offset: fullText.length),
            );
          }
          if (result.finalResult) {
            _sttBaseText = _reportController.text;
          }
        },
      );
    }
  }

  // Open Interactive Map Picker
  Future<void> _openMapPicker() async {
    final result = await showDialog<PickedLocation>(
      context: context,
      builder: (ctx) => LocationPickerDialog(
        userAgentPackageName: 'com.example.flutter_application_mobile',
        apiBaseUrl: resolveApiBaseUrl(),
        initial: _pickedLocation,
      ),
    );

    if (result != null) {
      setState(() {
        _pickedLocation = result;
        _pickedDisplay = result.display;
        _locationController.text = result.display;
      });
      _showSuccessSnack('Đã chọn vị trí: ${result.display}');
    }
  }

  void _onLocationTextChanged() {
    if (_pickedLocation == null) return;
    if (_locationController.text == _pickedDisplay) return;
    _pickedLocation = null;
    _pickedDisplay = null;
  }

  // Xin quyền camera (và micro nếu quay video) trước khi mở camera hệ thống.
  Future<bool> _ensureCameraPermissions({required bool needAudio}) async {
    final cameraStatus = await Permission.camera.request();
    if (!cameraStatus.isGranted) {
      if (mounted) {
        _showPermissionError(
          label: 'camera',
          permanentlyDenied: cameraStatus.isPermanentlyDenied,
        );
      }
      return false;
    }

    if (needAudio) {
      final micStatus = await Permission.microphone.request();
      if (!micStatus.isGranted) {
        if (mounted) {
          _showPermissionError(
            label: 'micro',
            permanentlyDenied: micStatus.isPermanentlyDenied,
          );
        }
        return false;
      }
    }
    return true;
  }

  void _showPermissionError({
    required String label,
    required bool permanentlyDenied,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          permanentlyDenied
              ? 'Quyền $label đã bị từ chối vĩnh viễn. Vui lòng bật lại trong Cài đặt thiết bị.'
              : 'Bạn cần cấp quyền $label để sử dụng tính năng này.',
        ),
        behavior: SnackBarBehavior.floating,
        action: permanentlyDenied
            ? SnackBarAction(label: 'Cài đặt', onPressed: openAppSettings)
            : null,
      ),
    );
  }

  // Chụp ảnh bằng camera hệ thống.
  Future<void> _capturePhoto() async {
    final granted = await _ensureCameraPermissions(needAudio: false);
    if (!granted || !mounted) return;

    await CadeBotVoiceService().pauseVoiceListening();
    if (!mounted) return;

    XFile? picked;
    try {
      picked = await ImagePicker().pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
        maxWidth: 2048,
      );
    } catch (e) {
      if (mounted) _showErrorSnack('Không thể mở camera: $e');
    } finally {
      await CadeBotVoiceService().resumeVoiceListening();
    }

    if (!mounted || picked == null) return;
    await _addPickedMedia(picked, isVideo: false);
  }

  // Quay video bằng camera hệ thống, tối đa 2 phút.
  Future<void> _recordVideo() async {
    final granted = await _ensureCameraPermissions(needAudio: true);
    if (!granted || !mounted) return;

    await CadeBotVoiceService().pauseVoiceListening();
    if (!mounted) return;

    XFile? picked;
    try {
      picked = await ImagePicker().pickVideo(
        source: ImageSource.camera,
        maxDuration: const Duration(minutes: 2),
      );
    } catch (e) {
      if (mounted) _showErrorSnack('Không thể mở camera quay video: $e');
    } finally {
      await CadeBotVoiceService().resumeVoiceListening();
    }

    if (!mounted || picked == null) return;
    await _addPickedMedia(picked, isVideo: true);
  }

  Future<void> _addPickedMedia(XFile picked, {required bool isVideo}) async {
    final length = await picked.length();
    Uint8List? bytes;
    if (kIsWeb) {
      try {
        bytes = await picked.readAsBytes();
      } catch (_) {
        bytes = null;
      }
    }

    var name = picked.name.trim();
    if (name.isEmpty || !name.contains('.')) {
      final dot = picked.path.lastIndexOf('.');
      final ext = dot >= 0 ? picked.path.substring(dot) : (isVideo ? '.mp4' : '.jpg');
      name =
          'camera_${DateTime.now().millisecondsSinceEpoch}$ext';
    }
    if (!mounted) return;

    setState(
      () => _uploadedFiles.add(
        UploadedFile(
          name: name,
          size: _formatBytes(length),
          bytes: bytes,
          path: kIsWeb ? null : picked.path,
        ),
      ),
    );
    _showSuccessSnack('Đã thêm tệp: $name');
  }

  // File Upload
  Future<void> _pickFiles() async {
    final picked = await FilePicker.pickFiles(type: FileType.any);
    if (picked.isEmpty) return;

    final files = <UploadedFile>[];
    for (final file in picked.where((f) => f.name.isNotEmpty)) {
      final length = file.lengthSync() ?? await file.length() ?? 0;
      files.add(
        UploadedFile(
          name: file.name,
          size: _formatBytes(length),
          // Trên mobile giữ đường dẫn để gửi bằng multipart, tránh nạp cả
          // video lớn vào bộ nhớ. Trên web buộc phải đọc bytes.
          bytes: kIsWeb ? await file.readAsBytes() : null,
          path: kIsWeb ? null : file.path,
        ),
      );
    }

    if (!mounted || files.isEmpty) return;
    setState(() => _uploadedFiles.addAll(files));
  }

  // Download (Web)
  void _downloadFile(UploadedFile file) {
    if (file.blobUrl != null) {
      downloadFileWeb(file.blobUrl, file.name);
    } else {
      _showInfoSnack(
        '"${file.name}" (${file.size}) - File đã được lưu trên máy chủ.',
      );
    }
  }

  void _removeFile(UploadedFile file) {
    setState(() => _uploadedFiles.remove(file));
    _showInfoSnack('Đã xóa "${file.name}".');
  }

  // Language dropdown
  void _showLanguageMenu(BuildContext ctx) {
    final rb = _langKey.currentContext!.findRenderObject() as RenderBox;
    final overlay =
        Navigator.of(ctx).overlay!.context.findRenderObject() as RenderBox;
    final pos = RelativeRect.fromRect(
      Rect.fromPoints(
        rb.localToGlobal(Offset.zero, ancestor: overlay),
        rb.localToGlobal(rb.size.bottomRight(Offset.zero), ancestor: overlay),
      ),
      Offset.zero & overlay.size,
    );
    showMenu<String>(
      context: ctx,
      position: pos,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 8,
      items: [
        _langMenuItem('vi', 'Tiếng Việt', _isVietnamese),
        _langMenuItem('en', 'English', !_isVietnamese),
      ],
    ).then((val) {
      if (val != null) {
        LanguageController.instance.setLocale(val == 'vi' ? AppLocale.vi : AppLocale.en);
        setState(() {});
      }
    });
  }

  PopupMenuItem<String> _langMenuItem(String val, String label, bool selected) {
    return PopupMenuItem<String>(
      value: val,
      child: Row(
        children: [
          Text(
            val == 'vi' ? 'VI' : 'EN',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              color: selected
                  ? const Color(0xFF0B6EDB)
                  : const Color(0xFF8AA5C7),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              color: selected
                  ? const Color(0xFF0B6EDB)
                  : const Color(0xFF0A2F5D),
            ),
          ),
          if (selected) ...[
            const Spacer(),
            const Icon(Icons.check_rounded, size: 16, color: Color(0xFF0B6EDB)),
          ],
        ],
      ),
    );
  }

  // Notification popup (tải từ API /api/communications/notifications/)
  Future<void> _showNotificationPopup(BuildContext ctx) async {
    await _fetchNotifications();
    if (!ctx.mounted) return;
    final strings = AppDashboardStrings(LanguageController.instance.locale);

    IconData iconFor(String type) {
      if (type.contains('urgent') || type.contains('sos')) {
        return Icons.warning_amber_rounded;
      }
      if (type.contains('high')) return Icons.priority_high_rounded;
      if (type.contains('status')) return Icons.check_circle_rounded;
      return Icons.notifications_rounded;
    }

    Color colorFor(String type) {
      if (type.contains('urgent') || type.contains('sos')) {
        return const Color(0xFFCF3C3C);
      }
      if (type.contains('high')) return const Color(0xFFD97706);
      if (type.contains('status')) return const Color(0xFF1AA06A);
      return const Color(0xFF0B6EDB);
    }

    Future<void> handleTap(NotificationModel n) async {
      if (!n.isRead) {
        await _caseService.markNotificationRead(n.id);
        await _fetchNotifications();
      }
    }

    final notifCtx = _notifKey.currentContext;
    if (notifCtx != null && notifCtx.mounted) {
      final rb = notifCtx.findRenderObject() as RenderBox;
      final overlayState = Navigator.of(ctx).overlay;
      if (overlayState == null) return;
      final overlay = overlayState.context.findRenderObject() as RenderBox;
      final pos = RelativeRect.fromRect(
        Rect.fromPoints(
          rb.localToGlobal(Offset.zero, ancestor: overlay),
          rb.localToGlobal(rb.size.bottomRight(Offset.zero), ancestor: overlay),
        ),
        Offset.zero & overlay.size,
      );
      showMenu<void>(
        context: ctx,
        position: pos,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        constraints: const BoxConstraints(minWidth: 320, maxWidth: 360),
        elevation: 10,
        items: [
          PopupMenuItem<void>(
            enabled: false,
            height: 40,
            child: Text(
              strings.notificationsTooltip,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: Color(0xFF0A2F5D),
              ),
            ),
          ),
          const PopupMenuDivider(height: 1),
          if (_notifications.isEmpty)
            PopupMenuItem<void>(
              enabled: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  strings.notificationsEmpty,
                  style: const TextStyle(color: Color(0xFF53709F), fontSize: 13),
                ),
              ),
            )
          else
            ..._notifications.take(10).map(
              (n) => PopupMenuItem<void>(
                onTap: () => handleTap(n),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: colorFor(n.type).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          iconFor(n.type),
                          color: colorFor(n.type),
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              n.content,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: const Color(0xFF0A2F5D),
                                fontWeight: n.isRead
                                    ? FontWeight.w400
                                    : FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              n.createdAt.split('T').first,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF8AA5C7),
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
        ],
      );
    } else {
      showDialog(
        context: ctx,
        builder: (dCtx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            strings.notificationsTooltip,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: Color(0xFF0A2F5D),
            ),
          ),
          content: SizedBox(
            width: 340,
            child: _notifications.isEmpty
                ? Text(
                    strings.notificationsEmpty,
                    style: const TextStyle(color: Color(0xFF53709F)),
                  )
                : ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 340),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: _notifications
                            .take(15)
                            .map(
                              (n) => ListTile(
                                dense: true,
                                onTap: () async {
                                  await handleTap(n);
                                  if (dCtx.mounted) Navigator.pop(dCtx);
                                },
                                leading: Icon(
                                  iconFor(n.type),
                                  color: colorFor(n.type),
                                ),
                                title: Text(
                                  n.content,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: n.isRead
                                        ? FontWeight.w400
                                        : FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  n.createdAt.split('T').first,
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx),
              child: const Text('Đóng'),
            ),
          ],
        ),
      );
    }
  }

  // Account Popup / Profile Dialog
  void _showAccountPopup(BuildContext ctx) {
    if (_isLoggedIn) {
      _showAccountProfileDialog(ctx);
    } else {
      Navigator.of(context).pushNamedAndRemoveUntil('/auth', (route) => false);
    }
  }

  void _showAccountProfileDialog(BuildContext ctx) {
    final nameCtrl = TextEditingController(text: _userFullName);
    final emailCtrl = TextEditingController(text: _userEmail);
    final idCtrl = TextEditingController(text: _userIdCode);
    final deptCtrl = TextEditingController(text: _userDepartment);

    showDialog(
      context: ctx,
      builder: (dCtx) => StatefulBuilder(
        builder: (dCtx, setDialogState) {
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            child: Container(
              width: 520,
              padding: const EdgeInsets.all(22),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: const Color(
                            0xFF0B6EDB,
                          ).withValues(alpha: 0.12),
                          child: const Icon(
                            Icons.manage_accounts_rounded,
                            color: Color(0xFF0B6EDB),
                            size: 30,
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Text(
                            'Tài khoản & Hồ sơ cá nhân',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0A2F5D),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Color(0xFF8AA5C7),
                          ),
                          onPressed: () => Navigator.pop(dCtx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Divider(height: 1),
                    const SizedBox(height: 18),

                    // Profile Edit Form
                    const Text(
                      'Chỉnh sửa thông tin Hồ sơ',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0A2F5D),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: 'Họ và tên',
                        prefixIcon: const Icon(Icons.person_outline_rounded),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: emailCtrl,
                      decoration: InputDecoration(
                        labelText: 'Email',
                        prefixIcon: const Icon(Icons.email_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: idCtrl,
                            decoration: InputDecoration(
                              labelText: 'MSSV / Mã cán bộ',
                              prefixIcon: const Icon(Icons.badge_outlined),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: deptCtrl,
                            decoration: InputDecoration(
                              labelText: 'Khoa / Đơn vị',
                              prefixIcon: const Icon(Icons.school_outlined),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Action Buttons: Logout & Save
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(dCtx);
                              _logoutAndReturnToAuth();
                            },
                            icon: const Icon(Icons.logout_rounded, size: 18),
                            label: const Text('Đăng xuất'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFCF3C3C),
                              side: const BorderSide(color: Color(0xFFCF3C3C)),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              setState(() {
                                _userFullName = nameCtrl.text.trim();
                                _userEmail = emailCtrl.text.trim();
                                _userIdCode = idCtrl.text.trim();
                                _userDepartment = deptCtrl.text.trim();
                              });
                              Navigator.pop(dCtx);
                              _showSuccessSnack(
                                'Đã cập nhật thông tin Hồ sơ thành công!',
                              );
                            },
                            icon: const Icon(Icons.save_rounded, size: 18),
                            label: const Text('Lưu thay đổi'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0B6EDB),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _logoutAndReturnToAuth() {
    setState(() => _isLoggedIn = false);
    _showInfoSnack('Đã đăng xuất tài khoản.');
    Navigator.of(context).pushNamedAndRemoveUntil('/auth', (route) => false);
  }

  // Submit Report
  Future<void> _submitReport() async {
    final desc = _reportController.text.trim();
    if (desc.isEmpty) {
      _showErrorSnack('Vui lòng nhập nội dung báo cáo trước khi gửi.');
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final location = _locationController.text.trim();

      final processedFiles = <UploadedFile>[];
      for (final f in _uploadedFiles) {
        Uint8List? bytes = f.bytes;
        if (bytes == null && (f.path == null || f.path!.isEmpty)) {
          if (f.blobUrl != null) {
            try {
              final res = await http.get(Uri.parse(f.blobUrl!));
              if (res.statusCode == 200) {
                bytes = res.bodyBytes;
              }
            } catch (_) {}
          }
        }
        if (bytes == null && (f.path == null || f.path!.isEmpty)) {
          throw Exception('Không đọc được tệp "${f.name}". Vui lòng chọn lại.');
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

      final createdCase = await _caseService.submitReport(
        description: desc,
        location: location,
        reportType: 'Report',
        incidentType: _incidentCategory,
        priority: 'Normal',
        userId: _effectiveUserId.isEmpty ? null : _effectiveUserId,
        isAnonymous: _isAnonymous,
        latitude: _pickedLocation?.latitude,
        longitude: _pickedLocation?.longitude,
        victim: _reportPeople.victim,
        accused: _reportPeople.accused,
        accusedDescription: _reportPeople.accusedDescription,
        files: processedFiles,
      );

      setState(() {
        _isSubmitting = false;
        _reportController.clear();
        _uploadedFiles.clear();
        _incidentCategory = MobileIncidentTypes.autoDetect;
        _reportPeople = ReportPeople.empty;
      });

      _fetchHistory();

      if (!mounted) return;
      final anonCode = createdCase.anonymousCode;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.check_circle_rounded,
                color: Color(0xFF1AA06A),
                size: 26,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Gửi báo cáo thành công!',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0A2F5D),
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Báo cáo #${createdCase.id} đã được ghi nhận với ${createdCase.evidences.length} tệp đính kèm.',
              ),
              if (createdCase.isAnonymous &&
                  anonCode != null &&
                  anonCode.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F8FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF0B6EDB)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Mã theo dõi ẩn danh của bạn (hãy lưu lại):',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0A2F5D),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: SelectableText(
                              anonCode,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.1,
                                color: Color(0xFF0B6EDB),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Sao chép mã',
                            icon: const Icon(
                              Icons.copy_rounded,
                              size: 18,
                              color: Color(0xFF0B6EDB),
                            ),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: anonCode));
                              _showSuccessSnack('Đã sao chép mã $anonCode');
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0B6EDB),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      setState(() => _isSubmitting = false);
      _showErrorSnack('Lỗi khi gửi báo cáo: $e');
    }
  }

  Future<void> _submitSos() async {
    setState(() => _isSubmitting = true);
    try {
      final desc = _reportController.text.trim().isNotEmpty
          ? _reportController.text.trim()
          : 'Yêu cầu cấp cứu / KHẨN CẤP (SOS)';
      final location = _locationController.text.trim();

      final createdCase = await _caseService.submitReport(
        description: desc,
        location: location,
        reportType: 'SOS',
        priority: 'High',
        userId: _effectiveUserId,
        latitude: _pickedLocation?.latitude,
        longitude: _pickedLocation?.longitude,
      );

      setState(() {
        _isSubmitting = false;
      });

      _fetchHistory();

      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: Color(0xFFCF3C3C),
                size: 26,
              ),
              SizedBox(width: 10),
              Text(
                'SOS đã được gửi!',
                style: TextStyle(
                  color: Color(0xFFCF3C3C),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          content: Text(
            'Yêu cầu khẩn cấp #${createdCase.id} đã được gửi và lưu vào Database PostgreSQL.',
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFCF3C3C),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      setState(() => _isSubmitting = false);
      _showErrorSnack('Lỗi khi gửi SOS: $e');
    }
  }

  // Helpers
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

  void _showErrorSnack(String m) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(m),
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFFCF3C3C),
    ),
  );
  void _showSuccessSnack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(m),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF1AA06A),
        ),
      );
  void _showInfoSnack(String m) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(m), behavior: SnackBarBehavior.floating),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: LanguageController.instance,
      builder: (context, _) {
        final strings = AppDashboardStrings(LanguageController.instance.locale);
        return LayoutBuilder(
          builder: (context, constraints) {
            final isMobile = constraints.maxWidth < 768;

            if (isMobile) {
              return Scaffold(
                backgroundColor: const Color(0xFFF5F9FF),
                body: _buildMobileBody(strings),
                bottomNavigationBar: DashboardNavBar(
                  selectedIndex: _mobileTabIndex,
                  unreadNotificationCount: _unreadNotifCount,
                  onDestinationSelected: (index) {
                    if (index == 2) {
                      _openSos();
                      return;
                    }
                    setState(() => _mobileTabIndex = index);
                    if (index == 1) _fetchHistory();
                    if (index == 3) _fetchNotifications();
                  },
                ),
              );
            }

            // Web / Desktop Layout (>= 768px)
            return Scaffold(
              backgroundColor: const Color(0xFFEAF3FF),
              body: Column(
                children: [
                  _buildHeader(theme),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildSidebar(),
                        Expanded(
                          flex: 8,
                          child: LayoutBuilder(
                            builder: (ctx, c) => SingleChildScrollView(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: c.maxHeight,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(18),
                                  child: _buildMainPanel(strings),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildFooter(theme),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMobileBody(AppDashboardStrings strings) {
    switch (_mobileTabIndex) {
      case 1:
        return Scaffold(
          backgroundColor: const Color(0xFFF4F7FB),
          appBar: AppBar(
            backgroundColor: Colors.white,
            foregroundColor: const Color(0xFF0F172A),
            surfaceTintColor: Colors.white,
            centerTitle: true,
            elevation: 0,
            automaticallyImplyLeading: false,
            title: Text(
              strings.isEn ? 'Reports List' : 'Danh sách tin báo',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 17,
                color: Color(0xFF0F172A),
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: IconButton(
                  tooltip: strings.createReportCta,
                  onPressed: () => _openCreateReportScreen(strings),
                  icon: Container(
                    width: 32,
                    height: 32,
                    decoration: const BoxDecoration(
                      color: Color(0xFFC62828),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.add_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ],
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, color: Color(0xFFE2E8F0)),
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 20),
            child: _buildHistoryPanel(strings),
          ),
        );
      case 3:
        return NotificationsTab(
          notifications: _notifications,
          unreadCount: _unreadNotifCount,
          onRefresh: _fetchNotifications,
          onTapNotification: (n) async {
            if (!n.isRead) {
              await _caseService.markNotificationRead(n.id);
              await _fetchNotifications();
            }
            if (n.caseId != null && mounted) {
              setState(() => _mobileTabIndex = 1);
              _fetchHistory();
            }
          },
          onMarkAllRead: () async {
            await _caseService.markAllNotificationsRead(
              userId: _effectiveUserId.isEmpty ? null : _effectiveUserId,
            );
            await _fetchNotifications();
          },
        );
      case 4:
        return AccountTab(
          userFullName: _userFullName,
          userEmail: _userEmail,
          userIdCode: _userIdCode,
          userDepartment: _userDepartment,
          userRole: _userRole,
          onEditProfile: () => _showAccountProfileDialog(context),
          onOpenCounseling: _openCounselingHub,
          onLogout: _logoutAndReturnToAuth,
        );
      case 0:
      default:
        return HomeTab(
          userId: _effectiveUserId,
          userFullName: _userFullName,
          userRole: _userRole,
          userDepartment: _userDepartment,
          onTapAvatar: () => setState(() => _mobileTabIndex = 4),
          onCreateReport: () => _openCreateReportScreen(strings),
          onOpenCounseling: _openCounselingHub,
        );
    }
  }

  Widget _buildHeader(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.only(left: 18, right: 20, top: 11, bottom: 11),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0D4D8A), Color(0xFF0B3B7A)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.school_rounded,
              color: Color(0xFF0B3B7A),
              size: 26,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Trường Đại học Kinh tế - Luật',
              style: theme.textTheme.titleMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _HeaderAction(
                    label: 'Tải app Mobile',
                    icon: Icons.smartphone_rounded,
                    onTap: () {},
                  ),
                  const SizedBox(width: 8),
                  _HeaderAction(
                    key: _langKey,
                    label: _isVietnamese ? 'Tiếng Việt' : 'English',
                    icon: Icons.language_rounded,
                    onTap: () => _showLanguageMenu(context),
                  ),
                  const SizedBox(width: 8),
                  _HeaderAction(
                    key: _notifKey,
                    label: 'Thông báo',
                    icon: _hasNotification
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_none_rounded,
                    badge: _hasNotification ? '3' : null,
                    onTap: () => _showNotificationPopup(context),
                  ),
                  const SizedBox(width: 8),
                  _HeaderAction(
                    label: 'Hướng dẫn',
                    icon: Icons.help_outline_rounded,
                    onTap: () {},
                  ),
                  const SizedBox(width: 8),
                  _HeaderAction(
                    label: _isLoggedIn ? _userFullName : 'Đăng nhập',
                    icon: _isLoggedIn
                        ? Icons.account_circle_rounded
                        : Icons.login_rounded,
                    onTap: () => _showAccountPopup(context),
                    highlight: _isLoggedIn,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar() {
    return Container(
      width: 360,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0D4D8A), Color(0xFF103F75)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
        child: Column(
          children: [
            const CircleAvatar(
              radius: 36,
              backgroundColor: Colors.white,
              child: Icon(
                Icons.person_rounded,
                size: 42,
                color: Color(0xFF0B3B7A),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _userFullName,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              '$_userRole • $_userDepartment',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.zero,
                itemCount: _items.length,
                itemBuilder: (ctx, index) {
                  final item = _items[index];
                  final selected = _selectedIndex == index;
                  final hovered = _hoveredIndex == index;
                  return MouseRegion(
                    onEnter: (_) => setState(() => _hoveredIndex = index),
                    onExit: (_) => setState(() => _hoveredIndex = null),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeInOut,
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: EdgeInsets.symmetric(
                        horizontal: selected ? 16.0 : 14.0,
                        vertical: selected ? 16.0 : 12.0,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? Colors.white
                            : hovered
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ]
                            : null,
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            if (index == 1) {
                              _openSos();
                              return;
                            }
                            setState(() => _selectedIndex = index);
                            if (index == 2) _fetchHistory();
                          },
                          child: Row(
                            children: [
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      style: TextStyle(
                                        color: selected
                                            ? const Color(0xFF0B3B7A)
                                            : Colors.white,
                                        fontWeight: selected
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        fontSize: selected ? 20 : 17,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      item.subtitle,
                                      style: TextStyle(
                                        color: selected
                                            ? const Color(0xFF4A7CC5)
                                            : Colors.white70,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (selected)
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  color: Color(0xFF0B3B7A),
                                  size: 24,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainPanel(AppDashboardStrings strings) {
    final titles = [strings.reportTab, strings.sosTab, strings.historyTab];
    final body = switch (_selectedIndex) {
      1 => _buildSosPanel(),
      2 => _buildHistoryPanel(strings),
      _ => _buildReportPanel(strings),
    };
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            decoration: const BoxDecoration(
              color: Color(0xFF0D4D8A),
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            child: Text(
              titles[_selectedIndex.clamp(0, 2)],
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          body,
        ],
      ),
    );
  }

  Widget _buildReportPanel(AppDashboardStrings strings) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (context, c) {
              final columns = c.maxWidth < 450 ? 2 : 4;
              const gap = 10.0;
              final cardWidth =
                  (c.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  SizedBox(
                    width: cardWidth,
                    child: _AudioRecordCard(
                      isRecording: _isRecordingAudio,
                      idleLabel: strings.recordVoice,
                      recordingLabel: strings.stopRecording,
                      onTap: _toggleAudioRecording,
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: _ReportOptionCard(
                      title: strings.takePhoto,
                      icon: Icons.photo_camera_rounded,
                      color: const Color(0xFF1AA06A),
                      onTap: _capturePhoto,
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: _ReportOptionCard(
                      title: strings.recordVideo,
                      icon: Icons.videocam_rounded,
                      color: const Color(0xFFCF3C3C),
                      onTap: _recordVideo,
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: _ReportOptionCard(
                      title: strings.uploadFile,
                      icon: Icons.upload_file_rounded,
                      color: const Color(0xFF0B6EDB),
                      onTap: _pickFiles,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF4F8FF),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFDBE7FF)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.locationSectionTitle,
                  style: const TextStyle(
                    color: Color(0xFF0A2F5D),
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _locationController,
                  style: const TextStyle(
                    color: Color(0xFF0A2F5D),
                    fontSize: 14,
                  ),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.white,
                    prefixIcon: IconButton(
                      tooltip: 'Mở bản đồ chọn vị trí (Map Picker)',
                      icon: const Icon(
                        Icons.location_on_rounded,
                        color: Color(0xFF0B6EDB),
                      ),
                      onPressed: _openMapPicker,
                    ),
                    suffixIcon: IconButton(
                      tooltip: 'Mở bản đồ',
                      icon: const Icon(
                        Icons.map_rounded,
                        color: Color(0xFF0B6EDB),
                        size: 20,
                      ),
                      onPressed: _openMapPicker,
                    ),
                    hintText: strings.locationHint,
                    hintStyle: const TextStyle(
                      color: Color(0xFF8AA5C7),
                      fontSize: 13,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE3ECFF)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE3ECFF)),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                ReportClassificationSection(
                  incidentType: _incidentCategory,
                  people: _reportPeople,
                  isEn: strings.isEn,
                  onIncidentTypeChanged: (val) =>
                      setState(() => _incidentCategory = val),
                  onPeopleChanged: (val) =>
                      setState(() => _reportPeople = val),
                  searchPeople: _caseService.searchPeople,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text(
                      strings.reportContentTitle,
                      style: const TextStyle(
                        color: Color(0xFF0A2F5D),
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (_isListening) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF3B30).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.fiber_manual_record,
                              color: Color(0xFFFF3B30),
                              size: 8,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              strings.listeningBadge,
                              style: const TextStyle(
                                color: Color(0xFFFF3B30),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _isListening
                          ? const Color(0xFFFF3B30).withValues(alpha: 0.5)
                          : const Color(0xFFE3ECFF),
                      width: _isListening ? 1.5 : 1.0,
                    ),
                    boxShadow: _isListening
                        ? [
                            BoxShadow(
                              color: const Color(
                                0xFFFF3B30,
                              ).withValues(alpha: 0.08),
                              blurRadius: 8,
                            ),
                          ]
                        : null,
                  ),
                  child: TextField(
                    controller: _reportController,
                    maxLines: 8,
                    minLines: 5,
                    style: const TextStyle(
                      color: Color(0xFF0A2F5D),
                      fontSize: 14,
                      height: 1.5,
                    ),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                      hintText: strings.descriptionHint,
                      hintStyle: const TextStyle(
                        color: Color(0xFF8AA5C7),
                        fontSize: 14,
                        height: 1.5,
                      ),
                      suffixIcon: Align(
                        alignment: Alignment.bottomCenter,
                        widthFactor: 1.0,
                        heightFactor: 1.0,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 6, right: 4),
                          child: ScaleTransition(
                            scale: _isListening
                                ? _pulseAnimation
                                : const AlwaysStoppedAnimation(1.0),
                            child: Tooltip(
                              message: _isListening
                                  ? 'Dừng nhận dạng giọng nói'
                                  : 'Nhận dạng giọng nói (STT)',
                              child: Material(
                                color: _isListening
                                    ? const Color(
                                        0xFFFF3B30,
                                      ).withValues(alpha: 0.1)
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
                                          ? const Color(0xFFFF3B30)
                                          : const Color(0xFFAEC6E8),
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
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        strings.uploadedFilesTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF0A2F5D),
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B6EDB).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${_uploadedFiles.length}',
                        style: const TextStyle(
                          color: Color(0xFF0B6EDB),
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ..._uploadedFiles.map(
                  (file) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE3ECFF)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color:
                                (file.isAudio
                                        ? const Color(0xFF17A1B8)
                                        : file.isVideo
                                        ? const Color(0xFFCF3C3C)
                                        : const Color(0xFF0B6EDB))
                                    .withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            file.isAudio
                                ? Icons.audio_file_rounded
                                : file.isVideo
                                ? Icons.videocam_rounded
                                : Icons.insert_drive_file_rounded,
                            color: file.isAudio
                                ? const Color(0xFF17A1B8)
                                : file.isVideo
                                ? const Color(0xFFCF3C3C)
                                : const Color(0xFF0B6EDB),
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                file.name,
                                style: const TextStyle(
                                  color: Color(0xFF0A2F5D),
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                file.size,
                                style: const TextStyle(
                                  color: Color(0xFF6C8BB8),
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (file.blobUrl != null) ...[
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            tooltip: 'Tải xuống',
                            icon: const Icon(
                              Icons.download_rounded,
                              color: Color(0xFF0B6EDB),
                              size: 18,
                            ),
                            onPressed: () => _downloadFile(file),
                          ),
                          const SizedBox(width: 8),
                        ],
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          tooltip: 'Xóa',
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: Color(0xFFCF3C3C),
                            size: 18,
                          ),
                          onPressed: () => _removeFile(file),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: _isAnonymous
                          ? const Color(0xFF0B6EDB)
                          : const Color(0xFFE3ECFF),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 2,
                    ),
                    secondary: Icon(
                      Icons.visibility_off_rounded,
                      color: _isAnonymous
                          ? const Color(0xFF0B6EDB)
                          : const Color(0xFF8AA5C7),
                    ),
                    title: Text(
                      strings.anonymousToggleTitle,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0A2F5D),
                      ),
                    ),
                    subtitle: Text(
                      strings.anonymousToggleSubtitle,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF53709F),
                      ),
                    ),
                    value: _isAnonymous,
                    onChanged: (v) => setState(() => _isAnonymous = v),
                  ),
                ),
                const SizedBox(height: 14),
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
                      _isSubmitting ? strings.submitting : strings.submitReport,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0B6EDB),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _openCounselingHub,
                    icon: const Icon(Icons.support_agent_rounded, size: 19),
                    label: Text(
                      strings.isEn
                          ? 'Need guidance first? Chat with a Counselor'
                          : 'Chưa muốn gửi đơn? Nhắn với Tư vấn viên',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF0B6EDB),
                      side: const BorderSide(color: Color(0xFFB8D4FA)),
                      backgroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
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

  Widget _buildSosPanel() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3F3),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFFFCDD2), width: 1.5),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: Color(0xFFCF3C3C),
                      size: 20,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Mức độ cấp cứu',
                      style: TextStyle(
                        color: Color(0xFFCF3C3C),
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                Text(
                  'Khẩn cấp: Liên hệ hỗ trợ ngay hoặc báo với quản lý khu vực để xử lý nhanh nhất.',
                  style: TextStyle(
                    color: Color(0xFF53709F),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _ReportOptionCard(
                  title: 'Gọi hỗ trợ',
                  icon: Icons.call_rounded,
                  color: const Color(0xFF0B6EDB),
                  onTap: _isSubmitting ? null : _submitSos,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ReportOptionCard(
                  title: 'Vị trí hiện tại',
                  icon: Icons.location_on_rounded,
                  color: const Color(0xFF17A1B8),
                  onTap: _openMapPicker,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isSubmitting ? null : _submitSos,
              icon: const Icon(Icons.warning_amber_rounded, size: 20),
              label: Text(
                _isSubmitting ? 'Đang gửi SOS...' : 'Gửi SOS vào Database',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFCF3C3C),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _riskColorFor(CaseModel item) {
    final score = item.riskscore;
    if (score == null) {
      return item.aiStatus == 'failed'
          ? const Color(0xFFB42318)
          : const Color(0xFF53709F);
    }
    if (score >= 0.80) return const Color(0xFFCF3C3C);
    if (score >= 0.65) return const Color(0xFFD97706);
    if (score >= 0.35) return const Color(0xFF0B6EDB);
    return const Color(0xFF1AA06A);
  }

  Future<void> _trackAnonymousByCode(AppDashboardStrings strings) async {
    final code = _trackCodeController.text.trim().toUpperCase();
    if (code.isEmpty) {
      _showErrorSnack(strings.trackCodeHint);
      return;
    }
    setState(() => _isTrackingAnon = true);
    try {
      final tracked = await _caseService.trackAnonymousCase(code);
      if (!mounted) return;
      setState(() => _isTrackingAnon = false);
      _showAnonymousCaseDialog(tracked, code, strings);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isTrackingAnon = false);
      _showErrorSnack('$e'.replaceFirst('Exception: ', ''));
    }
  }

  void _showAnonymousCaseDialog(
    CaseModel tracked,
    String code,
    AppDashboardStrings strings,
  ) {
    final noteCtrl = TextEditingController();
    var current = tracked;
    var sending = false;

    showDialog(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (dCtx, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Row(
            children: [
              const Icon(Icons.visibility_off_rounded, color: Color(0xFF0B6EDB)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '#${current.id} · $code',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: Color(0xFF0A2F5D),
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1AA06A).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      current.studentFriendlyStatus(isEnglish: strings.isEn),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        color: Color(0xFF1AA06A),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    current.description,
                    style: const TextStyle(fontSize: 13, height: 1.4),
                  ),
                  if (current.solution.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Hướng xử lý: ${current.solution}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0B3B7A),
                      ),
                    ),
                  ],
                  if (current.history.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Tiến độ xử lý:',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0A2F5D),
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...current.history.take(5).map(
                      (h) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '• ${h.action}: ${h.description}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF53709F),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      hintText: 'Bổ sung thêm thông tin cho mã này...',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx),
              child: const Text('Đóng'),
            ),
            TextButton.icon(
              onPressed: () {
                Navigator.pop(dCtx);
                _openCaseChat(current.id, anonymousCode: code);
              },
              icon: const Icon(Icons.chat_rounded, size: 17),
              label: const Text('Nhắn tư vấn viên'),
            ),
            ElevatedButton(
              onPressed: sending
                  ? null
                  : () async {
                      final note = noteCtrl.text.trim();
                      if (note.isEmpty) return;
                      setModalState(() => sending = true);
                      try {
                        final updated = await _caseService.supplementAnonymousCase(
                          anonymousCode: code,
                          note: note,
                        );
                        noteCtrl.clear();
                        setModalState(() {
                          current = updated;
                          sending = false;
                        });
                        _showSuccessSnack('Đã bổ sung thông tin!');
                      } catch (e) {
                        setModalState(() => sending = false);
                        _showErrorSnack('$e'.replaceFirst('Exception: ', ''));
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0B6EDB),
                foregroundColor: Colors.white,
              ),
              child: Text(sending ? 'Đang gửi...' : 'Bổ sung'),
            ),
          ],
        ),
      ),
    );
  }

  static bool _isSosCase(CaseModel item) =>
      item.reportType.trim().toUpperCase() == 'SOS';

  static bool _isResolvedCase(CaseModel item) {
    final s = item.status.trim().toLowerCase();
    return s == 'resolved' || s == 'closed';
  }

  List<CaseModel> _filteredHistoryCases() {
    switch (_reportFilter) {
      case _ReportListFilter.all:
        return _historyCases;
      case _ReportListFilter.submitted:
        return _historyCases
            .where((c) => !_isSosCase(c) && !_isResolvedCase(c))
            .toList();
      case _ReportListFilter.resolved:
        return _historyCases
            .where((c) => !_isSosCase(c) && _isResolvedCase(c))
            .toList();
      case _ReportListFilter.sos:
        return _historyCases.where(_isSosCase).toList();
    }
  }

  Widget _buildHistoryPanel(AppDashboardStrings strings) {
    final filteredCases = _filteredHistoryCases();
    final filterLabels = <(_ReportListFilter, String, int)>[
      (_ReportListFilter.all, strings.isEn ? 'All' : 'Tất cả', _historyCases.length),
      (
        _ReportListFilter.submitted,
        strings.isEn ? 'Submitted' : 'Đã gửi',
        _historyCases.where((c) => !_isSosCase(c) && !_isResolvedCase(c)).length,
      ),
      (
        _ReportListFilter.resolved,
        strings.isEn ? 'Resolved' : 'Đã xử lý',
        _historyCases.where((c) => !_isSosCase(c) && _isResolvedCase(c)).length,
      ),
      (
        _ReportListFilter.sos,
        strings.isEn ? 'SOS' : 'Tin SOS',
        _historyCases.where(_isSosCase).length,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    strings.historyTitle,
                    style: const TextStyle(
                      color: Color(0xFF0A2F5D),
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.refresh_rounded,
                    color: Color(0xFF0B6EDB),
                    size: 20,
                  ),
                  tooltip: strings.refreshTooltip,
                  onPressed: _fetchHistory,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _trackCodeController,
                    textCapitalization: TextCapitalization.characters,
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      hintText: strings.trackCodeHint,
                      hintStyle: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF8AA5C7),
                      ),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFFE3ECFF)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFFE3ECFF)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _isTrackingAnon
                      ? null
                      : () => _trackAnonymousByCode(strings),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0B6EDB),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    _isTrackingAnon ? '...' : strings.trackCodeBtn,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: filterLabels.map((entry) {
                  final filter = entry.$1;
                  final label = entry.$2;
                  final count = entry.$3;
                  final selected = _reportFilter == filter;
                  final isSosTab = filter == _ReportListFilter.sos;
                  final activeColor = isSosTab
                      ? const Color(0xFFC62828)
                      : const Color(0xFF0B6EDB);
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('$label ($count)'),
                      selected: selected,
                      selectedColor: activeColor,
                      backgroundColor: Colors.white,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : const Color(0xFF0A2F5D),
                      ),
                      side: BorderSide(
                        color: selected
                            ? activeColor
                            : const Color(0xFFDCE7FA),
                      ),
                      onSelected: (_) =>
                          setState(() => _reportFilter = filter),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 10),
            if (_isLoadingHistory)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (filteredCases.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _historyCases.isEmpty
                      ? strings.noHistory
                      : (strings.isEn
                          ? 'No reports in this category yet.'
                          : 'Chưa có tin báo nào trong mục này.'),
                  style: const TextStyle(color: Color(0xFF53709F)),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filteredCases.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (ctx, index) {
                  final item = filteredCases[index];
                  final riskColor = _riskColorFor(item);
                  final teacherRiskText = item.riskscore != null
                      ? '${item.riskLevelLabel(isEnglish: strings.isEn)} (${item.riskscore!.toStringAsFixed(2)})'
                      : item.riskLevelLabel(isEnglish: strings.isEn);
                  final extractedSnippets = _isTeacherRole
                      ? item.evidences
                            .where((e) => e.extractedText.isNotEmpty)
                            .toList()
                      : const <EvidenceModel>[];

                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: item.reportType == 'SOS'
                                          ? const Color(
                                              0xFFCF3C3C,
                                            ).withValues(alpha: 0.1)
                                          : const Color(
                                              0xFF0B6EDB,
                                            ).withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '#${item.id} - ${item.reportType}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                        color: item.reportType == 'SOS'
                                            ? const Color(0xFFCF3C3C)
                                            : const Color(0xFF0B6EDB),
                                      ),
                                    ),
                                  ),
                                  if (item.isAnonymous)
                                    const _HistoryFlagBadge(
                                      icon: Icons.visibility_off_rounded,
                                      label: 'Ẩn danh',
                                      color: Color(0xFF53709F),
                                    ),
                                  if (_isTeacherRole)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: riskColor.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.auto_awesome_rounded,
                                            size: 12,
                                            color: riskColor,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            teacherRiskText,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 11,
                                              color: riskColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  else
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(
                                          0xFF0B6EDB,
                                        ).withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        item.studentFriendlyStatus(
                                          isEnglish: strings.isEn,
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 11,
                                          color: Color(0xFF0B3B7A),
                                        ),
                                      ),
                                    ),
                                  if (item.location.isNotEmpty)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.location_on_rounded,
                                          size: 13,
                                          color: Color(0xFF8AA5C7),
                                        ),
                                        const SizedBox(width: 2),
                                        Flexible(
                                          child: Text(
                                            item.location,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Color(0xFF53709F),
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFF1AA06A,
                                ).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                item.status,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11,
                                  color: Color(0xFF1AA06A),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          item.description,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF0A2F5D),
                            height: 1.4,
                          ),
                        ),
                        if (_isTeacherRole &&
                            (item.hasAcousticAlert || item.needsManualReview)) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (item.hasAcousticAlert)
                                _HistoryFlagBadge(
                                  icon: Icons.graphic_eq_rounded,
                                  label: strings.acousticAlertBadge,
                                  color: const Color(0xFFCF3C3C),
                                ),
                              if (item.needsManualReview)
                                _HistoryFlagBadge(
                                  icon: Icons.visibility_outlined,
                                  label: strings.manualReviewBadge,
                                  color: const Color(0xFFD97706),
                                ),
                            ],
                          ),
                        ],
                        if (item.evidences.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: item.evidences
                                .map(
                                  (e) => Chip(
                                    padding: const EdgeInsets.all(2),
                                    avatar: Icon(
                                      e.fileType == 'image'
                                          ? Icons.image_rounded
                                          : e.fileType == 'audio'
                                          ? Icons.audiotrack_rounded
                                          : e.fileType == 'video'
                                          ? Icons.videocam_rounded
                                          : Icons.insert_drive_file_rounded,
                                      size: 14,
                                    ),
                                    label: Text(
                                      e.fileName,
                                      style: const TextStyle(fontSize: 10),
                                    ),
                                    backgroundColor: const Color(0xFFF4F8FF),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                        if (extractedSnippets.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF4F7FB),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: extractedSnippets
                                  .take(2)
                                  .map(
                                    (ev) => Padding(
                                      padding: const EdgeInsets.only(bottom: 3),
                                      child: Text(
                                        '${ev.fileType == 'image' ? 'OCR' : 'ASR'} (${ev.fileName}): ${ev.extractedText}',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: Color(0xFF425A7D),
                                          height: 1.35,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () => _openCaseChat(
                              item.id,
                              anonymousCode: item.anonymousCode,
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF0B6EDB),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(
                              Icons.support_agent_rounded,
                              size: 16,
                            ),
                            label: Text(
                              strings.isEn
                                  ? 'Chat with Counselor'
                                  : 'Nhắn tư vấn viên',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      );
  }

  Widget _buildFooter(ThemeData theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(color: Color(0xFF0B3B7A)),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: const Text(
              'Hotline: 1900 1234  -  Email: support@uel.edu.vn  -  Địa chỉ: 669 Quốc lộ 1A, TP. Thủ Đức, TP. Hồ Chí Minh',
              style: TextStyle(color: Colors.white70, fontSize: 12),
              softWrap: true,
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          ),
          Text(
            '2026 UEL Support Center',
            style: theme.textTheme.labelMedium?.copyWith(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

// ─── DATA CLASSES ──────────────────────────────────────────────────────────────

class _SidebarItem {
  const _SidebarItem({
    required this.title,
    required this.icon,
    required this.subtitle,
  });
  final String title;
  final IconData icon;
  final String subtitle;
}

// ─── WIDGETS ───────────────────────────────────────────────────────────────────

class _HeaderAction extends StatefulWidget {
  const _HeaderAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.badge,
    this.highlight = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final String? badge;
  final bool highlight;

  @override
  State<_HeaderAction> createState() => _HeaderActionState();
}

class _HeaderActionState extends State<_HeaderAction> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: BoxDecoration(
            color: widget.highlight
                ? Colors.white.withValues(alpha: _hovered ? 0.28 : 0.18)
                : Colors.white.withValues(alpha: _hovered ? 0.15 : 0.08),
            borderRadius: BorderRadius.circular(12),
            border: widget.highlight
                ? Border.all(color: Colors.white.withValues(alpha: 0.4))
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(widget.icon, color: Colors.white, size: 17),
                  if (widget.badge != null)
                    Positioned(
                      top: -6,
                      right: -8,
                      child: Container(
                        width: 15,
                        height: 15,
                        decoration: const BoxDecoration(
                          color: Color(0xFFFF3B30),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            widget.badge!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 7),
              Text(
                widget.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryFlagBadge extends StatelessWidget {
  const _HistoryFlagBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _AudioRecordCard extends StatelessWidget {
  const _AudioRecordCard({
    required this.isRecording,
    required this.idleLabel,
    required this.recordingLabel,
    required this.onTap,
  });
  final bool isRecording;
  final String idleLabel;
  final String recordingLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _ReportOptionCard(
      title: isRecording ? recordingLabel : idleLabel,
      icon: isRecording ? Icons.stop_circle_rounded : Icons.mic_rounded,
      color: isRecording ? const Color(0xFFCF3C3C) : const Color(0xFF17A1B8),
      onTap: onTap,
    );
  }
}

class _ReportOptionCard extends StatelessWidget {
  const _ReportOptionCard({
    required this.title,
    required this.icon,
    required this.color,
    this.onTap,
  });
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 84,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(height: 5),
              Text(
                title,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
