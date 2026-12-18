import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:map_location_picker/map_location_picker.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../auth/domain/auth_models.dart';
import '../data/case_service.dart';
import '../data/evidence_files.dart';
import '../data/notification_service.dart';
import 'web_utils/web_utils.dart';
import 'widgets/account_profile_dialog.dart';
import 'widgets/report_form_fields.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/localization/app_language.dart';
import '../../../core/constants/choice_labels.dart';
import '../../../core/network/api_session.dart';
import '../../../core/theme/portal_theme.dart';
import '../../portal/presentation/widgets/counseling_chat_panel.dart';
import '../../portal/presentation/widgets/floating_sos_button.dart';
import '../../portal/presentation/widgets/portal_footer.dart';
import '../../portal/presentation/widgets/portal_header.dart';
import '../../portal/presentation/widgets/portal_home_content.dart';
import '../../portal/presentation/widgets/portal_inline_pages.dart';
import '../../portal/presentation/widgets/quick_report_dialogs.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final GlobalKey<ScaffoldState> _portalScaffoldKey = GlobalKey<ScaffoldState>();
  String _portalSection = 'home';
  String _historyFilter = 'all';
  String _portalSearchQuery = '';
  int? _portalUtilityToExpand;

  int _selectedIndex = 0;

  final CaseService _caseService = CaseService();
  final List<UploadedFile> _uploadedFiles = [];
  List<CaseModel> _historyCases = [];
  bool _isLoadingHistory = false;
  bool _isSubmitting = false;

  final TextEditingController _reportController = TextEditingController(
    text: '',
  );
  final TextEditingController _locationController = TextEditingController(
    text: 'Phòng 302, Tòa A',
  );
  /// Mã loại vụ việc người báo chọn; ChoiceLabels.autoDetect ('') = để AI tự nhận diện.
  String _incidentCategory = ChoiceLabels.autoDetect;
  ReportPeople _people = ReportPeople.empty;
  final TextEditingController _searchMapController = TextEditingController(
    text: 'Trường Đại học Kinh tế - Luật (UEL)',
  );
  String _detailedLocation = 'Tòa A';
  String _gpsCoordsDisplay = '10.870389, 106.778278';
  bool _isAnonymous = false;
  AppStrings get s => AppLanguage.instance.s;

  // Thông tin thật được nạp từ phiên đăng nhập
  String _userFullName = '';
  String _userEmail = '';
  String _userIdCode = '';
  String _userDepartment = '';
  String _userRole = 'Sinh viên';

  bool _isVietnamese = true;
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
    try {
      await _notificationService.markAllRead();
    } catch (_) {}
    await _loadNotifications();
  }
  bool _isLoggedIn = true;

  late stt.SpeechToText _speechToText;
  bool _speechEnabled = false;
  bool _isListening = false;
  bool _isRecordingAudio = false;

  int _historyPage = 1;
  static const int _historyPageSize = 50;

  bool _initializedUser = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedUser) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is AuthSession) {
        setState(() {
          _userFullName = args.fullName;
          _userEmail = args.email;
          _userIdCode = args.userId;
          _userDepartment = args.department ?? '';
          _userRole = args.role == AuthRole.teacher ? 'Giảng viên' : 'Sinh viên';
        });
        _fetchHistory();
      }
      _initializedUser = true;
    }
  }

  @override
  void initState() {
    super.initState();
    _isVietnamese = AppLanguage.instance.isVietnamese;
    AppLanguage.instance.localeNotifier.addListener(_onLocaleChanged);
    _speechToText = stt.SpeechToText();
    _initSpeech();
    _fetchHistory();
    _fetchCurrentLocation();
    _flushPendingSos();
  }

  Future<void> _flushPendingSos() async {
    final sent = await OfflineSosQueueService.instance.flush(_caseService);
    if (sent > 0 && mounted) {
      _fetchHistory();
      _showInfoSnack('Đã gửi lại $sent tín hiệu SOS lưu tạm trước đó.');
    }
  }

  ({double lat, double lng})? _parseDisplayCoords() {
    final parts = _gpsCoordsDisplay.split(',');
    if (parts.length != 2) return null;
    final lat = double.tryParse(parts[0].trim());
    final lng = double.tryParse(parts[1].trim());
    if (lat == null || lng == null) return null;
    return (lat: lat, lng: lng);
  }

  Future<void> _openMapPicker({bool forSos = false}) async {
    final coords = _parseDisplayCoords();
    final picked = await showDialog<PickedLocation>(
      context: context,
      builder: (ctx) => LocationPickerDialog(
        initial: PickedLocation(
          latitude: coords?.lat ?? 10.870389,
          longitude: coords?.lng ?? 106.778278,
          addressText: forSos ? _locationController.text : _searchMapController.text,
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
        if (forSos) {
          _locationController.text = addr;
        } else {
          _searchMapController.text = addr;
        }
      }
    });
    _showSuccessSnack(
      s.isVi ? 'Đã cập nhật vị trí từ bản đồ!' : 'Location updated from map!',
    );
  }

  Future<void> _fetchHistory() async {
    setState(() => _isLoadingHistory = true);
    try {
      final cases = await _caseService.fetchCases();
      _loadNotifications();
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
        onError: (_) {
          if (mounted) {
            setState(() => _isListening = false);
          }
        },
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') &&
              mounted &&
              _isListening) {
            setState(() => _isListening = false);
          }
        },
      );
      setState(() {});
    } catch (_) {
      _speechEnabled = false;
    }
  }

  void _onLocaleChanged() {
    if (mounted) {
      setState(() {
        _isVietnamese = AppLanguage.instance.isVietnamese;
      });
    }
  }

  @override
  void dispose() {
    AppLanguage.instance.localeNotifier.removeListener(_onLocaleChanged);
    _reportController.dispose();
    _locationController.dispose();
    _searchMapController.dispose();
    if (_isListening) _speechToText.stop();
    super.dispose();
  }

  Future<void> _toggleSTT() async {
    if (!_speechEnabled) {
      _showErrorSnack(
        'Trình duyệt không hỗ trợ Nhận dạng giọng nói. Hãy dùng Google Chrome hoặc Microsoft Edge.',
      );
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
        localeId: _isVietnamese ? 'vi-VN' : 'en-US',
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
      _showSuccessSnack('Đã ghi âm thành file: $name');
    });

    if (!mounted) return;
    if (!started) {
      _showErrorSnack('Không thể truy cập micro trên trình duyệt này.');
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
        _showSuccessSnack('Đã thêm ảnh chụp: $name');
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

  void _showEditLocationDialog() {
    final editController = TextEditingController(text: _locationController.text);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.edit_location_alt_rounded, color: Color(0xFF0A3878)),
            SizedBox(width: 8),
            Text('Sửa địa điểm / Vị trí', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0A3878))),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Nhập hoặc điều chỉnh địa điểm chi tiết:', style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
            const SizedBox(height: 10),
            TextField(
              controller: editController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Nhập vị trí hoặc địa điểm cụ thể...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy', style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _locationController.text = editController.text.trim();
              });
              Navigator.pop(ctx);
              _showSuccessSnack('Đã cập nhật vị trí mới!');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0A3878),
              foregroundColor: Colors.white,
            ),
            child: const Text('Lưu vị trí'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickFiles() async {
    final picked = await EvidenceFiles.pick();
    if (picked.isNotEmpty && mounted) setState(() => _uploadedFiles.addAll(picked));
  }

  void _removeFile(UploadedFile file) {
    setState(() => _uploadedFiles.remove(file));
    _showInfoSnack('Đã xóa "${file.name}".');
  }

  void _showAccountPopup(BuildContext ctx) {
    if (_isLoggedIn) {
      _showAccountProfileDialog(ctx);
    } else {
      Navigator.of(context).pushNamedAndRemoveUntil('/auth', (route) => false);
    }
  }

  void _showAccountProfileDialog(BuildContext ctx) {
    showDialog(
      context: ctx,
      builder: (dCtx) => AccountProfileDialog(
        userFullName: _userFullName,
        userEmail: _userEmail,
        userIdCode: _userIdCode,
        userDepartment: _userDepartment,
        userRole: _userRole,
        onLogout: _logoutAndReturnToAuth,
      ),
    );
  }

  void _logoutAndReturnToAuth() {
    ApiSession.instance.logout();
    setState(() => _isLoggedIn = false);
    _showInfoSnack('Đã đăng xuất tài khoản.');
    Navigator.of(context).pushNamedAndRemoveUntil('/auth', (route) => false);
  }

  Future<void> _submitReport() async {
    final desc = _reportController.text.trim();
    if (desc.isEmpty) {
      _showErrorSnack(s.isVi ? 'Vui lòng nhập nội dung báo cáo trước khi gửi.' : 'Please enter report description before submitting.');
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

      final coords = _parseDisplayCoords();
      final createdCase = await _caseService.submitReport(
        description: desc,
        location: fullLocation,
        reportType: 'report',
        incidentType: incType,
        priority: 'medium',
        anonymous: _isAnonymous,
        latitude: coords?.lat,
        longitude: coords?.lng,
        files: processedFiles,
        victim: _people.victim,
        accused: _people.accused,
        accusedDescription: _people.accusedDescription,
      );

      setState(() {
        _isSubmitting = false;
        _reportController.clear();
        _uploadedFiles.clear();
        _people = ReportPeople.empty;
        _isAnonymous = false;
      });

      _fetchHistory();

      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: Color(0xFF1AA06A),
                size: 26,
              ),
              const SizedBox(width: 10),
              Text(
                s.isVi ? 'Gửi báo cáo thành công!' : 'Report Submitted Successfully!',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0A2F5D),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.isVi
                    ? 'Đã gửi báo cáo #${createdCase.id} (${createdCase.evidences.length} tệp đính kèm). Cán bộ sẽ xem xét sớm.'
                    : 'Report #${createdCase.id} sent (${createdCase.evidences.length} attachments). Staff will review it soon.',
              ),
              if (createdCase.isAnonymous && createdCase.anonymousCode.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  s.isVi
                      ? 'Mã theo dõi ẩn danh của bạn (hãy lưu lại để tra cứu & chat 1-1):'
                      : 'Your anonymous tracking code (save to track & chat):',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: PortalColors.navy,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: PortalColors.skyTint,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: PortalColors.primaryBlue),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: SelectableText(
                          createdCase.anonymousCode,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: PortalColors.navy,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.copy_rounded, color: PortalColors.navy),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: createdCase.anonymousCode));
                          _showInfoSnack('Đã sao chép ${createdCase.anonymousCode}');
                        },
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
                backgroundColor: const Color(0xFF033877),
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
      _showErrorSnack(s.isVi ? 'Lỗi khi gửi báo cáo: $e' : 'Error submitting report: $e');
    }
  }

  Future<void> _submitSos() async {
    setState(() => _isSubmitting = true);
    ({double lat, double lng})? coords;
    String location = _locationController.text.trim();
    final desc = _reportController.text.trim().isNotEmpty
        ? _reportController.text.trim()
        : 'Yêu cầu cấp cứu / KHẨN CẤP (SOS)';

    try {
      _showInfoSnack('Đang tự động lấy vị trí định vị GPS khẩn cấp...');
      coords = await getCoordinatesWeb();
      if (coords != null) {
        final gpsText = 'Tọa độ GPS: ${coords.lat.toStringAsFixed(6)}, ${coords.lng.toStringAsFixed(6)}';
        location = location.isEmpty ? gpsText : '$location ($gpsText)';
        _locationController.text = location;
      } else if (location.isEmpty) {
        location = 'Vị trí chưa xác định';
      }

      final createdCase = await _caseService.submitReport(
        description: desc,
        location: location,
        reportType: 'sos',
        incidentType: ChoiceLabels.autoDetect,
        priority: 'high',
        latitude: coords?.lat,
        longitude: coords?.lng,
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
            'Yêu cầu khẩn cấp #${createdCase.id} đã được gửi. Cán bộ phụ trách đã được thông báo.',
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
      OfflineSosQueueService.instance.enqueue(
        description: desc,
        location: location.isEmpty ? 'Khuôn viên UEL' : location,
        anonymous: false,
        latitude: coords?.lat,
        longitude: coords?.lng,
      );
      setState(() => _isSubmitting = false);
      _showErrorSnack(
        s.isVi
            ? 'Mất kết nối máy chủ. Tín hiệu SOS đã được lưu tạm và sẽ tự gửi lại khi có mạng.'
            : 'Connection failed. SOS queued locally and will retry automatically.',
      );
    }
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

  void _selectPortalSection(String id) {
    setState(() {
      _portalSection = id;
      switch (id) {
        case 'report':
          _selectedIndex = 0;
        case 'sos':
          _selectedIndex = 1;
          _fetchCurrentLocation();
        case 'all_cases':
          _selectedIndex = 2;
          _historyFilter = 'all';
          _historyPage = 1;
          _fetchHistory();
        case 'in_progress_cases':
          _selectedIndex = 2;
          _historyFilter = 'in_progress';
          _historyPage = 1;
          _fetchHistory();
        case 'resolved_cases':
          _selectedIndex = 2;
          _historyFilter = 'done';
          _historyPage = 1;
          _fetchHistory();
        case 'notifications':
          _loadNotifications();
        case 'chat':
          _selectedIndex = 3;
        default:
          break;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 1024;
    final isMobile = width < 720;

    Widget contentBody;
    if (_portalSection == 'home') {
      contentBody = PortalHomeContent(
        searchQuery: _portalSearchQuery,
        externalUtilityIndex: _portalUtilityToExpand,
        onTapCreateReport: () => _selectPortalSection('report'),
        onTapSos: () => _selectPortalSection('sos'),
        onTapTrackCode: (code) => showAnonymousTrackDialog(context, initialCode: code),
        onTapCounseling: () => _selectPortalSection('chat'),
        onTapSafeZones: () => _selectPortalSection('safe_zones'),
        onTapHandbook: () => _selectPortalSection('handbook'),
      );
    } else if (_portalSection == 'safe_zones') {
      contentBody = PortalSafeZonesPage(
        onBackHome: () => _selectPortalSection('home'),
      );
    } else if (_portalSection == 'handbook') {
      contentBody = PortalHandbookPage(
        onBackHome: () => _selectPortalSection('home'),
        onTapReport: () => _selectPortalSection('report'),
      );
    } else if (_portalSection == 'notifications') {
      contentBody = _buildNotificationsSectionPage();
    } else {
      contentBody = _buildMainPanel();
    }

    return Scaffold(
      key: _portalScaffoldKey,
      backgroundColor: PortalColors.canvas,
      floatingActionButton: FloatingSosButton(
        onPressed: () => _selectPortalSection('sos'),
      ),
      body: Column(
        children: [
          PortalHeader(
            isLoggedIn: _isLoggedIn,
            userFullName: _userFullName,
            userRoleLabel: _userRole,
            unreadNotifications: _notifFeed.unread,
            activeNav: switch (_portalSection) {
              'home' => 'home',
              'report' => 'report',
              'all_cases' || 'in_progress_cases' || 'resolved_cases' => 'old_reports',
              'chat' || 'safe_zones' || 'handbook' || 'sos' => 'support',
              _ => 'home',
            },
            onTapHome: () {
              setState(() {
                _portalSection = 'home';
                _portalSearchQuery = '';
              });
            },
            onTapAbout: () => showPortalAboutDialog(
              context,
              onTapReport: () => _selectPortalSection('report'),
            ),
            onTapReport: () => _selectPortalSection('report'),
            onTapOldReports: () => _selectPortalSection('all_cases'),
            onTapCounseling: () => _selectPortalSection('chat'),
            onTapSafeZones: () => _selectPortalSection('safe_zones'),
            onTapHandbook: () => _selectPortalSection('handbook'),
            onTapSos: () => _selectPortalSection('sos'),
            onTapNotifications: () => _selectPortalSection('notifications'),
            onTapLogin: () => Navigator.of(context).pushReplacementNamed('/auth'),
            onTapRegister: () => Navigator.of(context).pushReplacementNamed('/register'),
            onTapAccount: () => _showAccountPopup(context),
            onTapLogout: () {
              ApiSession.instance.logout();
              Navigator.of(context).pushReplacementNamed('/');
            },
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: width >= 1280
                              ? 64
                              : width >= 768
                                  ? 36
                                  : 16,
                          vertical: isMobile ? 20 : (isDesktop ? 28 : 20),
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: _portalSection == 'home' ? 1400 : 1232,
                            ),
                            child: contentBody,
                          ),
                        ),
                      ),
                      const PortalFooter(),
                    ],
                  ),
                ),
              ),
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
                  _isVietnamese ? 'THÔNG BÁO HỒ SƠ & HỆ THỐNG' : 'CASE & SYSTEM NOTIFICATIONS',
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
                  label: Text(_isVietnamese ? 'Đánh dấu đã đọc' : 'Mark all read'),
                ),
              IconButton(
                tooltip: _isVietnamese ? 'Làm mới' : 'Refresh',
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
                  _isVietnamese ? 'Hiện chưa có thông báo mới.' : 'No notifications yet.',
                  style: const TextStyle(color: PortalColors.textMuted),
                ),
              ),
            )
          else
            Column(
              children: [
                for (final n in items)
                  InkWell(
                    onTap: n.isRead
                        ? null
                        : () async {
                            try {
                              await _notificationService.markRead(n.id);
                              await _loadNotifications();
                            } catch (_) {}
                          },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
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
                                  n.timeAgo(isVi: _isVietnamese),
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
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildMainPanel() {
    final titles = [
      _isVietnamese ? 'BÁO CÁO VI PHẠM VÀ SỰ VIỆC AN TOÀN' : 'CAMPUS VIOLATION & SAFETY REPORT',
      _isVietnamese ? 'PHÁT TÍN HIỆU CỨU HỘ KHẨN CẤP (SOS)' : 'EMERGENCY RESCUE BEACON (SOS)',
      _isVietnamese ? 'LỊCH SỬ BÁO CÁO CỦA BẠN' : 'YOUR REPORT HISTORY',
      _isVietnamese ? 'TƯ VẤN TRỰC TUYẾN VỚI CHUYÊN VIÊN' : 'ONLINE COUNSELING WITH SPECIALIST',
    ];


    final isSos = _selectedIndex == 1;
    final isHistory = _selectedIndex == 2;

    final body = switch (_selectedIndex) {
      1 => _buildSosPanel(),
      2 => _buildHistoryPanel(),
      3 => _buildChatPanel(),
      _ => _buildReportPanel(),
    };

    return Container(
      width: double.infinity,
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
                    color: isSos
                        ? const Color(0xFFEF4444)
                        : const Color(0xFFE85D26),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titles[_selectedIndex.clamp(0, 3)],
                        style: TextStyle(
                          color: isSos
                              ? const Color(0xFFDC2626)
                              : const Color(0xFF0A3878),
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.3,
                        ),
                      ),

                    ],
                  ),
                ),
                if (isHistory)
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded, color: Color(0xFF0A3878)),
                    tooltip: 'Làm mới lịch sử',
                    onPressed: _fetchHistory,
                  ),
              ],
            ),
          ),
          body,
        ],
      ),
    );
  }

  Widget _buildReportPanel() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _AudioRecordCard(
                  isListening: _isRecordingAudio,
                  title: _isRecordingAudio
                      ? (s.isVi ? 'Đang ghi âm...' : 'Recording...')
                      : (s.isVi ? 'Ghi âm thành file' : 'Record to file'),
                  onTap: _toggleAudioRecording,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _ReportOptionCard(
                  title: s.isVi ? 'Tải file lên' : 'Upload file',
                  icon: Icons.upload_file_rounded,
                  color: const Color(0xFF033877),
                  onTap: _pickFiles,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _ReportOptionCard(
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
                            onPressed: () => _openMapPicker(),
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
    );
  }

  Widget _buildSosPanel() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3F3),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFFFCDD2), width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: Color(0xFFCF3C3C),
                      size: 24,
                    ),
                    SizedBox(width: 8),
                    Text(
                      _isVietnamese ? 'BÁO CÁO KHẨN CẤP (SOS)' : 'EMERGENCY BEACON (SOS)',
                      style: TextStyle(
                        color: Color(0xFFCF3C3C),
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                Text(
                  _isVietnamese ? 'Khi bấm nút SOS, hệ thống sẽ tự động định vị GPS hiện tại của bạn và gửi tín hiệu cứu hộ tức thì tới Ban Quản Lý.' : 'When pressing SOS, the system will automatically locate your GPS position and send an instant rescue alert to School Security.',
                  style: TextStyle(
                    color: Color(0xFF53709F),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A3878).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.my_location_rounded, color: Color(0xFF0A3878), size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Vị trí định vị SOS',
                        style: TextStyle(
                          color: Color(0xFF0A3878),
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _locationController.text.isNotEmpty
                            ? _locationController.text
                            : 'Tự động định vị GPS khi bấm SOS',
                        style: const TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 12,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _openMapPicker(forSos: true),
                      icon: const Icon(Icons.map_rounded, size: 16),
                      label: Text(
                        _isVietnamese ? 'Chọn trên bản đồ' : 'Pick on Map',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0A3878),
                        side: const BorderSide(color: Color(0xFF0A3878)),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: _showEditLocationDialog,
                      icon: const Icon(Icons.edit_location_alt_rounded, size: 16),
                      label: Text(
                        _isVietnamese ? 'Sửa địa chỉ' : 'Edit address',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0A3878),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        elevation: 1,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Center(
            child: GestureDetector(
              onTap: _isSubmitting ? null : _submitSos,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFF4D4D), Color(0xFFDC2626)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFDC2626).withValues(alpha: 0.4),
                      blurRadius: 24,
                      spreadRadius: 6,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_isSubmitting)
                      const CircularProgressIndicator(color: Colors.white, strokeWidth: 3)
                    else ...[
                      const Icon(Icons.sos_rounded, color: Colors.white, size: 56),
                      const SizedBox(height: 4),
                      const Text(
                        'NHẤN ĐỂ GỬI',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatIncidentTypeVi(String code) => ChoiceLabels.incident(code, isVi: _isVietnamese);

  String _formatStatusVi(String code) => ChoiceLabels.status(code, isVi: _isVietnamese);

  String _formatDescriptionVi(String desc, String type) {
    if (desc.startsWith('Detailed report #') || desc.contains('The student experienced uncomfortable situations')) {
      final viType = _formatIncidentTypeVi(type);
      return 'Báo cáo chi tiết về hành vi $viType đã được gửi đến ban quản lý và cố vấn học tập.';
    }
    return desc;
  }

  Widget _buildHistoryPanel() {
    final filteredCases = _historyCases.where((c) {
      if (_historyFilter == 'done') return ChoiceLabels.isDone(c.status);
      if (_historyFilter == 'in_progress') return !ChoiceLabels.isDone(c.status);
      return true;
    }).toList();

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: Text(_isVietnamese ? 'Tất cả (${_historyCases.length})' : 'All (${_historyCases.length})'),
                  selected: _historyFilter == 'all',
                  onSelected: (_) => setState(() {
                    _historyFilter = 'all';
                    _historyPage = 1;
                  }),
                ),
                ChoiceChip(
                  label: Text(_isVietnamese ? 'Đang xử lý' : 'In Progress'),
                  selected: _historyFilter == 'in_progress',
                  onSelected: (_) => setState(() {
                    _historyFilter = 'in_progress';
                    _historyPage = 1;
                  }),
                ),
                ChoiceChip(
                  label: Text(_isVietnamese ? 'Đã xử lý' : 'Resolved'),
                  selected: _historyFilter == 'done',
                  onSelected: (_) => setState(() {
                    _historyFilter = 'done';
                    _historyPage = 1;
                  }),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_isLoadingHistory)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (filteredCases.isEmpty)
              Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  _isVietnamese ? 'Chưa có báo cáo nào phù hợp.' : 'No matching reports.',
                  style: TextStyle(color: Color(0xFF64748B)),
                ),
              )
            else ...[
              Builder(
                builder: (context) {
                  final totalPages = (filteredCases.length / _historyPageSize).ceil();
                  final safePage = _historyPage > totalPages && totalPages > 0 ? totalPages : _historyPage;
                  final startIndex = (safePage - 1) * _historyPageSize;
                  final pagedHistory = filteredCases.skip(startIndex).take(_historyPageSize).toList();
                  
                  return Column(
                    children: [
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: pagedHistory.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (ctx, index) {
                          final item = pagedHistory[index];
                  final isResolved = ChoiceLabels.isDone(item.status);
                  final isProcessing = item.status == 'in_progress' || item.status == 'escalated';

                  final statusColor = isResolved
                      ? const Color(0xFF10B981)
                      : isProcessing
                          ? const Color(0xFFE85D26)
                          : const Color(0xFF0A3878);

                  final viType = _formatIncidentTypeVi(item.incidentType);
                  final viStatus = _formatStatusVi(item.status);
                  final viDesc = _formatDescriptionVi(item.description, item.incidentType);

                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '#${item.id} • $viType',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5,
                                      color: Color(0xFF0F2942),
                                    ),
                                  ),
                                ),
                                if (item.location.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  const Icon(
                                    Icons.location_on_outlined,
                                    size: 14,
                                    color: Color(0xFF64748B),
                                  ),
                                  Text(
                                    item.location,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF475569),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3.5,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                viStatus,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11.5,
                                  color: statusColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          viDesc,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: Color(0xFF334155),
                            height: 1.45,
                          ),
                        ),
                        if (item.evidences.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: item.evidences
                                .map(
                                  (e) => Chip(
                                    avatar: Icon(
                                      e.fileType == 'image'
                                          ? Icons.image_rounded
                                          : e.fileType == 'audio'
                                          ? Icons.audiotrack_rounded
                                          : Icons.insert_drive_file_rounded,
                                      size: 15,
                                      color: const Color(0xFF0A3878),
                                    ),
                                    label: Text(
                                      e.fileName,
                                      style: const TextStyle(fontSize: 11, color: Color(0xFF1E293B)),
                                    ),
                                    backgroundColor: const Color(0xFFF1F5F9),
                                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
              if (totalPages > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton(
                        onPressed: safePage > 1 ? () => setState(() => _historyPage = safePage - 1) : null,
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
                        onPressed: safePage < totalPages ? () => setState(() => _historyPage = safePage + 1) : null,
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
          );
        },
      ),
    ],
  ],
),
);
}

Widget _buildChatPanel() {
    return const Padding(
      padding: EdgeInsets.all(16),
      child: CounselingChatPanel(),
    );
  }

}


class _AudioRecordCard extends StatelessWidget {
  const _AudioRecordCard({
    required this.isListening,
    required this.title,
    required this.onTap,
  });
  final bool isListening;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _ReportOptionCard(
      title: title,
      icon: isListening ? Icons.stop_circle_rounded : Icons.mic_rounded,
      color: isListening ? const Color(0xFFEF4444) : const Color(0xFF0A3878),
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
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: const TextStyle(
                      color: Color(0xFF1E293B),
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


