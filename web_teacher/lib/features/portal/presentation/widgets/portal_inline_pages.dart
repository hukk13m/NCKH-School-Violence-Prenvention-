import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:map_location_picker/map_location_picker.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/choice_labels.dart';
import '../../../../core/localization/app_language.dart';
import '../../../../core/network/api_session.dart';
import '../../../../core/theme/portal_theme.dart';
import '../../../dashboard/data/case_service.dart';
import '../../../dashboard/presentation/web_utils/web_utils.dart';
import '../../data/portal_news_data.dart';
import 'counseling_chat_panel.dart';

// =============================================================================
// SHARED 1022 TWO-COLUMN INLINE PAGE SHELL (giống ảnh mẫu 1022 — KHÔNG pop-up)
// =============================================================================

class _PortalTwoColumnShell extends StatelessWidget {
  const _PortalTwoColumnShell({
    required this.mainTitle,
    required this.mainChild,
    required this.guideTitle,
    required this.guideChild,
    this.mainHeaderColor = PortalColors.primaryBlue,
    this.onBackHome,
  });

  final String mainTitle;
  final Widget mainChild;
  final String guideTitle;
  final Widget guideChild;
  final Color mainHeaderColor;
  final VoidCallback? onBackHome;

  @override
  Widget build(BuildContext context) {
    final isVi = AppLanguage.instance.isVietnamese;
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 960;

        final mainCard = Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: PortalColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: mainHeaderColor,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        mainTitle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                    if (onBackHome != null)
                      TextButton.icon(
                        onPressed: onBackHome,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          minimumSize: const Size(0, 30),
                        ),
                        icon: const Icon(Icons.arrow_back_rounded, size: 16),
                        label: Text(
                          isVi ? 'Về trang chủ' : 'Back Home',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(22),
                child: mainChild,
              ),
            ],
          ),
        );

        final guideCard = Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: PortalColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: const Color(0xFFE9ECEF),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                child: Text(
                  guideTitle,
                  style: const TextStyle(
                    color: PortalColors.textDark,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: guideChild,
              ),
            ],
          ),
        );

        if (isDesktop) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 68, child: mainCard),
              const SizedBox(width: 24),
              Expanded(flex: 32, child: guideCard),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            mainCard,
            const SizedBox(height: 20),
            guideCard,
          ],
        );
      },
    );
  }
}

class _FormRow1022 extends StatelessWidget {
  const _FormRow1022({
    required this.label,
    required this.field,
    this.requiredField = false,
    this.helperText,
  });

  final String label;
  final Widget field;
  final bool requiredField;
  final String? helperText;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 600;
        final labelWidget = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              TextSpan(
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: PortalColors.textPrimary,
                ),
                children: [
                  TextSpan(text: label),
                  if (requiredField)
                    const TextSpan(
                      text: ' *',
                      style: TextStyle(
                        color: PortalColors.sosRed,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
            if (helperText != null) ...[
              const SizedBox(height: 4),
              Text(
                helperText!,
                style: const TextStyle(
                  fontSize: 12,
                  color: PortalColors.textMuted,
                  height: 1.35,
                ),
              ),
            ],
          ],
        );

        if (isWide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 190,
                child: Padding(
                  padding: const EdgeInsets.only(top: 10, right: 14),
                  child: labelWidget,
                ),
              ),
              Expanded(child: field),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            labelWidget,
            const SizedBox(height: 6),
            field,
          ],
        );
      },
    );
  }
}

// =============================================================================
// 1. TRANG GỬI TIN BÁO NỘI TUYẾN (đúng bố cục ảnh 2 — KHÔNG pop-up)
// =============================================================================

class PortalSubmitReportPage extends StatefulWidget {
  const PortalSubmitReportPage({
    super.key,
    required this.onBackHome,
    required this.onOpenTrackWithCode,
  });

  final VoidCallback onBackHome;
  final ValueChanged<String> onOpenTrackWithCode;

  @override
  State<PortalSubmitReportPage> createState() => _PortalSubmitReportPageState();
}

class _PortalSubmitReportPageState extends State<PortalSubmitReportPage> {
  final _descCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _caseService = CaseService();

  String _incidentType = ChoiceLabels.autoDetect;
  bool _isAnonymous = true;
  bool _sending = false;
  bool _locating = false;
  double? _lat;
  double? _lng;
  List<PlacePrediction> _predictions = const [];
  final List<UploadedFile> _files = [];
  String? _error;
  CaseModel? _submittedCase;

  @override
  void dispose() {
    _descCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFiles() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf', 'mp4', 'mp3', 'wav', 'm4a', 'doc', 'docx'],
      );
      if (files.isEmpty || !mounted) return;
      final added = <UploadedFile>[];
      for (final f in files) {
        final length = f.lengthSync() ?? await f.length() ?? 0;
        final bytes = await f.readAsBytes();
        final sizeKb = (length / 1024).toStringAsFixed(1);
        final ext = (f.extension ?? '').toLowerCase();
        added.add(
          UploadedFile(
            name: f.name,
            size: '$sizeKb KB',
            bytes: bytes,
            path: f.path,
            isAudio: ext == 'mp3' || ext == 'wav' || ext == 'm4a',
          ),
        );
      }
      if (!mounted) return;
      setState(() => _files.addAll(added));
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Không thể chọn tệp: $e');
      }
    }
  }

  Future<void> _useGps() async {
    setState(() => _locating = true);
    final coords = await getCoordinatesWeb();
    if (!mounted) return;
    if (coords == null) {
      setState(() {
        _locating = false;
        _error = 'Trình duyệt chưa cấp quyền vị trí GPS. Bạn có thể nhập địa điểm thủ công.';
      });
      return;
    }
    setState(() {
      _lat = coords.lat;
      _lng = coords.lng;
      _error = null;
    });
    final addr = await _caseService.reverseGeocode(coords.lat, coords.lng);
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (addr != null && addr.isNotEmpty) {
        _locationCtrl.text = addr;
      } else {
        _locationCtrl.text =
            'GPS (${coords.lat.toStringAsFixed(5)}, ${coords.lng.toStringAsFixed(5)})';
      }
    });
  }

  Future<void> _onLocationChanged(String value) async {
    if (value.trim().length < 3) {
      if (_predictions.isNotEmpty) setState(() => _predictions = const []);
      return;
    }
    final list = await _caseService.searchPlaces(value, limit: 4);
    if (mounted) setState(() => _predictions = list);
  }

  Future<void> _selectPlace(PlacePrediction p) async {
    _locationCtrl.text = p.description;
    setState(() {
      _predictions = const [];
      _lat = p.lat;
      _lng = p.lng;
    });
    if ((p.lat == null || p.lng == null) && p.placeId.isNotEmpty) {
      final detail = await _caseService.resolvePlaceDetail(p.placeId);
      if (mounted && detail != null) {
        setState(() {
          _lat = detail.lat;
          _lng = detail.lng;
          if (detail.address.isNotEmpty) _locationCtrl.text = detail.address;
        });
      }
    }
  }

  Future<void> _submit() async {
    final isVi = AppLanguage.instance.isVietnamese;
    final desc = _descCtrl.text.trim();
    if (desc.isEmpty) {
      setState(() => _error =
          isVi ? 'Vui lòng nhập nội dung tin báo.' : 'Please enter details.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final anon = !ApiSession.instance.isLoggedIn ? true : _isAnonymous;
      final created = await _caseService.submitReport(
        description: desc,
        location: _locationCtrl.text.trim().isNotEmpty
            ? _locationCtrl.text.trim()
            : 'Khuôn viên UEL',
        reportType: 'Report',
        incidentType: _incidentType,
        priority: 'medium',
        anonymous: anon,
        latitude: _lat,
        longitude: _lng,
        files: _files,
      );
      if (!mounted) return;
      setState(() {
        _sending = false;
        _submittedCase = created;
        _descCtrl.clear();
        _locationCtrl.clear();
        _files.clear();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVi = AppLanguage.instance.isVietnamese;

    return _PortalTwoColumnShell(
      mainTitle: isVi ? 'GỬI TIN BÁO' : 'SUBMIT SAFETY REPORT',
      onBackHome: widget.onBackHome,
      mainChild: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Kết quả gửi thành công hiển thị nội tuyến (KHÔNG pop-up)
          if (_submittedCase != null) ...[
            _InlineSuccessBanner(
              createdCase: _submittedCase!,
              isSos: false,
              isVi: isVi,
              onTrack: () =>
                  widget.onOpenTrackWithCode(_submittedCase!.anonymousCode),
            ),
            const SizedBox(height: 20),
          ],

          _FormRow1022(
            label: isVi ? 'Nội dung tin báo' : 'Report details',
            requiredField: true,
            field: TextField(
              controller: _descCtrl,
              maxLines: 5,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                hintText: isVi
                    ? 'Vui lòng nhập chi tiết nội dung tin báo *'
                    : 'Please describe the incident in detail *',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: const BorderSide(color: PortalColors.filterBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: const BorderSide(color: PortalColors.filterBorder),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),

          _FormRow1022(
            label: isVi ? 'Phân loại sự việc' : 'Incident category',
            field: DropdownButtonFormField<String>(
              initialValue: _incidentType,
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: const BorderSide(color: PortalColors.filterBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: const BorderSide(color: PortalColors.filterBorder),
                ),
              ),
              items: [
                DropdownMenuItem<String>(
                  value: ChoiceLabels.autoDetect,
                  child: Text(
                    isVi ? 'Để AI tự động nhận diện' : 'Auto-detect with AI',
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
                ...ChoiceLabels.incidentTypes.entries.map(
                  (e) => DropdownMenuItem<String>(
                    value: e.key,
                    child: Text(
                      isVi ? e.value.$1 : e.value.$2,
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _incidentType = v);
              },
            ),
          ),
          const SizedBox(height: 18),

          _FormRow1022(
            label: isVi ? 'Tài liệu đính kèm' : 'Attachments',
            helperText: isVi
                ? '* Hỗ trợ định dạng word, pdf, png, jpg, mp4, âm thanh'
                : '* Supports word, pdf, png, jpg, mp4, audio',
            field: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                OutlinedButton(
                  onPressed: _pickFiles,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: PortalColors.textPrimary,
                    side: const BorderSide(color: PortalColors.filterBorder),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  child: Text(
                    isVi ? 'Chọn tệp tin' : 'Choose files',
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
                if (_files.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _files.asMap().entries.map((entry) {
                      return Chip(
                        label: Text(
                          '${entry.value.name} (${entry.value.size})',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                        deleteIcon: const Icon(Icons.close, size: 16),
                        onDeleted: () =>
                            setState(() => _files.removeAt(entry.key)),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),

          _FormRow1022(
            label: isVi ? 'Địa điểm xảy ra sự việc' : 'Incident location',
            requiredField: true,
            field: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _locationCtrl,
                        onChanged: _onLocationChanged,
                        style: const TextStyle(fontSize: 14),
                        decoration: InputDecoration(
                          hintText: isVi
                              ? 'Vui lòng nhập chi tiết địa điểm (tòa nhà, phòng học, khu vực...)'
                              : 'Enter building, room, or area...',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(4),
                            borderSide: const BorderSide(
                              color: PortalColors.filterBorder,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(4),
                            borderSide: const BorderSide(
                              color: PortalColors.filterBorder,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    TextButton.icon(
                      onPressed: _locating ? null : _useGps,
                      style: TextButton.styleFrom(
                        foregroundColor: PortalColors.royalBlue,
                      ),
                      icon: _locating
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.location_on_outlined, size: 18),
                      label: Text(
                        isVi ? 'Chọn vị trí' : 'Use GPS',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_predictions.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: PortalColors.border),
                    ),
                    child: Column(
                      children: _predictions
                          .map(
                            (p) => ListTile(
                              dense: true,
                              leading: const Icon(
                                Icons.place_outlined,
                                size: 16,
                                color: PortalColors.primaryBlue,
                              ),
                              title: Text(
                                p.description,
                                style: const TextStyle(fontSize: 13),
                              ),
                              onTap: () => _selectPlace(p),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          _FormRow1022(
            label: isVi ? 'Bảo mật người gửi' : 'Sender privacy',
            field: ApiSession.instance.isLoggedIn
                ? CheckboxListTile(
                    value: _isAnonymous,
                    onChanged: (v) => setState(() => _isAnonymous = v ?? true),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      isVi
                          ? 'Gửi dưới dạng ẩn danh (nhận mã ANON-xxxx bảo mật)'
                          : 'Submit anonymously (receive private ANON-xxxx code)',
                      style: const TextStyle(fontSize: 13.5),
                    ),
                  )
                : Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: PortalColors.skyTint,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: PortalColors.skyBorder),
                    ),
                    child: Text(
                      isVi
                          ? 'Bạn chưa đăng nhập — tin báo sẽ tự động gửi ở chế độ Ẩn danh và cấp mã ANON-xxxx để theo dõi.'
                          : 'Guest mode — report will be submitted anonymously with an ANON-xxxx tracking code.',
                      style: const TextStyle(
                        fontSize: 13,
                        color: PortalColors.royalBlue,
                      ),
                    ),
                  ),
          ),

          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(
                color: PortalColors.sosRed,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],

          const SizedBox(height: 22),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: _sending ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: PortalColors.primaryBlue,
                foregroundColor: Colors.white,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              icon: _sending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 17),
              label: Text(
                isVi ? 'Gửi tin báo' : 'Submit Report',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
      guideTitle: isVi ? 'Hướng dẫn gửi tin báo' : 'Submission Guide',
      guideChild: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _GuideStepRich(
            step: isVi ? 'Bước 1: ' : 'Step 1: ',
            body: isVi
                ? 'Sinh viên/người chứng kiến nhập nội dung tin báo, địa điểm xảy ra sự việc và đính kèm hình ảnh, âm thanh hoặc tệp tin chứng cứ (nếu có).'
                : 'Describe the incident, specify the location, and attach any evidence files (images, audio, documents).',
          ),
          const SizedBox(height: 14),
          Text.rich(
            TextSpan(
              style: const TextStyle(
                fontSize: 13.5,
                color: PortalColors.textPrimary,
                height: 1.55,
              ),
              children: [
                TextSpan(
                  text: isVi ? 'Bước 2: ' : 'Step 2: ',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(
                  text: isVi
                      ? 'Có thể gửi hoàn toàn ẩn danh hoặc đăng nhập tài khoản trường. '
                      : 'You may report anonymously or sign in with your university account. ',
                ),
                TextSpan(
                  text: isVi
                      ? 'Thông tin cá nhân của người gửi sẽ được bảo mật tuyệt đối và chỉ nhằm mục đích xác minh, bảo vệ an toàn học đường.'
                      : 'All personal information is strictly confidential and used solely for safety verification.',
                  style: const TextStyle(
                    color: PortalColors.sosRed,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _GuideStepRich(
            step: isVi ? 'Bước 3: ' : 'Step 3: ',
            body: isVi
                ? 'Nhấn nút "Gửi tin báo". Hệ thống AI phân tuyến 3 cấp sẽ tiếp nhận ngay lập tức và cấp mã ANON-xxxx để bạn theo dõi tiến độ xử lý.'
                : 'Click "Submit Report". Our 3-tier AI routing dispatches the case immediately and issues an ANON-xxxx code for tracking.',
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 2. TRANG TRA CỨU HỒ SƠ ẨN DANH NỘI TUYẾN (KHÔNG pop-up)
// =============================================================================

class PortalTrackCasePage extends StatefulWidget {
  const PortalTrackCasePage({
    super.key,
    required this.onBackHome,
    this.initialCode = '',
    this.onGoWorkspace,
  });

  final VoidCallback onBackHome;
  final String initialCode;
  final VoidCallback? onGoWorkspace;

  @override
  State<PortalTrackCasePage> createState() => _PortalTrackCasePageState();
}

class _PortalTrackCasePageState extends State<PortalTrackCasePage> {
  late final TextEditingController _codeCtrl;
  final TextEditingController _supplementCtrl = TextEditingController();
  final _caseService = CaseService();

  bool _loading = false;
  bool _supplementing = false;
  CaseModel? _foundCase;
  String? _error;
  String? _successMsg;

  @override
  void initState() {
    super.initState();
    _codeCtrl = TextEditingController(text: widget.initialCode);
    if (widget.initialCode.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _lookup());
    }
  }

  @override
  void didUpdateWidget(covariant PortalTrackCasePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialCode.isNotEmpty &&
        widget.initialCode != oldWidget.initialCode) {
      _codeCtrl.text = widget.initialCode;
      _lookup();
    }
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _supplementCtrl.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    final code = _codeCtrl.text.trim();
    if (code.isEmpty) {
      setState(() => _error = 'Vui lòng nhập mã ANON-xxxx.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _successMsg = null;
      _foundCase = null;
    });
    try {
      final result = await _caseService.trackAnonymousCase(code);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _foundCase = result;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _sendSupplement() async {
    final note = _supplementCtrl.text.trim();
    final code = _codeCtrl.text.trim().toUpperCase();
    if (note.isEmpty || code.isEmpty) return;
    setState(() {
      _supplementing = true;
      _error = null;
      _successMsg = null;
    });
    try {
      final updated = await _caseService.supplementAnonymousCase(
        anonymousCode: code,
        note: note,
      );
      if (!mounted) return;
      _supplementCtrl.clear();
      setState(() {
        _supplementing = false;
        _foundCase = updated;
        _successMsg = 'Đã bổ sung thông tin vào hồ sơ ẩn danh thành công.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _supplementing = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVi = AppLanguage.instance.isVietnamese;
    return _PortalTwoColumnShell(
      mainTitle: isVi
          ? 'TRA CỨU TIN BÁO & HỒ SƠ ẨN DANH'
          : 'TRACK ANONYMOUS REPORT',
      onBackHome: widget.onBackHome,
      mainChild: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _codeCtrl,
                  onSubmitted: (_) => _lookup(),
                  decoration: InputDecoration(
                    hintText: isVi
                        ? 'Nhập mã theo dõi (VD: ANON-4F8A)...'
                        : 'Enter tracking code (e.g. ANON-4F8A)...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                height: 46,
                child: ElevatedButton(
                  onPressed: _loading ? null : _lookup,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: PortalColors.primaryBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  child: _loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(isVi ? 'Tra cứu' : 'Search'),
                ),
              ),
            ],
          ),
          if (ApiSession.instance.isLoggedIn && widget.onGoWorkspace != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: widget.onGoWorkspace,
                icon: const Icon(Icons.folder_shared_outlined, size: 18),
                label: Text(
                  isVi
                      ? 'Mở danh sách toàn bộ báo cáo của tài khoản tôi'
                      : 'Open my account report history',
                ),
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: PortalColors.sosBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: PortalColors.sosBorder),
              ),
              child: Text(
                _error!,
                style: const TextStyle(
                  color: PortalColors.sosRedDark,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (_successMsg != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: PortalColors.successBg,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                _successMsg!,
                style: const TextStyle(
                  color: Color(0xFF15803D),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (_foundCase != null) ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: PortalColors.surfaceLow,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: PortalColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Hồ sơ #CASE-${_foundCase!.id}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: PortalColors.navy,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: PortalColors.infoBg,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          _foundCase!.status.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: PortalColors.infoBlue,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Địa điểm: ${_foundCase!.location}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: PortalColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _foundCase!.description,
                    style: const TextStyle(
                      fontSize: 14,
                      color: PortalColors.textPrimary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Divider(height: 1, color: PortalColors.border),
                  const SizedBox(height: 14),
                  Text(
                    isVi
                        ? 'Bổ sung thông tin mới cho hồ sơ này:'
                        : 'Add follow-up details to this case:',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _supplementCtrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: isVi
                          ? 'Nhập thêm diễn biến mới hoặc chi tiết cần cán bộ lưu ý...'
                          : 'Add new updates or context...',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton(
                      onPressed: _supplementing ? null : _sendSupplement,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: PortalColors.primaryBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                      ),
                      child: Text(
                        _supplementing
                            ? (isVi ? 'Đang gửi...' : 'Sending...')
                            : (isVi ? 'Gửi bổ sung' : 'Send update'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      guideTitle: isVi ? 'Hướng dẫn tra cứu' : 'Tracking Guide',
      guideChild: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _GuideStepRich(
            step: '1. ',
            body: isVi
                ? 'Nhập chính xác mã ANON-xxxx được cấp sau khi gửi tin báo ẩn danh.'
                : 'Enter the exact ANON-xxxx code issued when you submitted your report.',
          ),
          const SizedBox(height: 12),
          _GuideStepRich(
            step: '2. ',
            body: isVi
                ? 'Theo dõi trạng thái tiếp nhận, cán bộ phụ trách và bổ sung diễn biến mới mà không cần đăng nhập.'
                : 'Track case status and add new details securely without logging in.',
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 3. TRANG GIỚI THIỆU SOS UEL NỘI TUYẾN (KHÔNG pop-up)
// =============================================================================

class PortalAboutPage extends StatelessWidget {
  const PortalAboutPage({
    super.key,
    required this.onBackHome,
    required this.onTapReport,
    this.onTapSos,
    this.onTapTrack,
  });

  final VoidCallback onBackHome;
  final VoidCallback onTapReport;
  final VoidCallback? onTapSos;
  final VoidCallback? onTapTrack;

  @override
  Widget build(BuildContext context) {
    final isVi = AppLanguage.instance.isVietnamese;
    return _PortalTwoColumnShell(
      mainTitle: isVi
          ? 'GIỚI THIỆU CỔNG AN TOÀN HỌC ĐƯỜNG — SOS UEL (SVPS)'
          : 'ABOUT SOS UEL — CAMPUS SAFETY PORTAL (SVPS)',
      onBackHome: onBackHome,
      mainChild: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Khối tiêu đề thương hiệu SOS UEL kèm logo tròn UEL
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFEEF5FF), Color(0xFFF8FAFC)],
              ),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: PortalColors.skyBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: PortalColors.skyBorder),
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/portal/uel_logo.png',
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Center(
                        child: Text(
                          'UEL',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: PortalColors.navy,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isVi
                            ? 'HỆ THỐNG SOS UEL — PHÒNG CHỐNG BẠO LỰC HỌC ĐƯỜNG (SVPS)'
                            : 'SOS UEL — SCHOOL VIOLENCE PREVENTION SYSTEM (SVPS)',
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: PortalColors.navyDark,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        isVi
                            ? 'Nền tảng tiếp nhận tin báo đa phương thức, đánh giá rủi ro bằng AI và điều phối hỗ trợ khẩn cấp 24/7 cho sinh viên Trường Đại học Kinh tế - Luật (ĐHQG-HCM).'
                            : 'A 24/7 multimodal reporting, AI risk triage, and emergency student support platform for the University of Economics and Law (VNU-HCM).',
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: PortalColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 2. 4 chỉ số cam kết cốt lõi
          LayoutBuilder(
            builder: (context, c) {
              final cols = c.maxWidth >= 600 ? 4 : 2;
              final stats = [
                (
                  '24/7',
                  isVi ? 'Tiếp nhận liên tục' : 'Always-On Intake',
                  PortalColors.primaryBlue,
                ),
                (
                  '< 15p',
                  isVi ? 'Phản hồi SOS khẩn' : 'SOS Response SLA',
                  PortalColors.sosRed,
                ),
                (
                  '3 Tuyến',
                  isVi ? 'Điều phối chuyên môn' : '3-Tier Routing',
                  const Color(0xFF0D9488),
                ),
                (
                  '100%',
                  isVi ? 'Ẩn danh ANON-xxxx' : 'ANON Privacy',
                  const Color(0xFFD97706),
                ),
              ];
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: stats.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: cols == 4 ? 1.85 : 2.2,
                ),
                itemBuilder: (_, idx) {
                  final st = stats[idx];
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: PortalColors.surfaceLow,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: PortalColors.border),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          st.$1,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: st.$3,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          st.$2,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: PortalColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
          const SizedBox(height: 24),

          // 3. Sứ mệnh & Mục tiêu
          _AboutSectionHeading(
            icon: Icons.flag_outlined,
            title: isVi ? '1. Mục tiêu & Sứ mệnh' : '1. Mission & Objectives',
          ),
          const SizedBox(height: 8),
          Text(
            isVi
                ? 'SOS UEL được xây dựng nhằm tạo ra một kênh lên tiếng an toàn, minh bạch và không rào cản cho sinh viên khi đối mặt hoặc chứng kiến bạo lực thể chất, bạo lực tinh thần, bắt nạt mạng (cyberbullying), quấy rối hoặc khủng hoảng tâm lý. Mọi tin báo đều được bảo vệ nghiêm ngặt và xử lý đúng người, đúng chuyên môn, đúng thời điểm.'
                : 'SOS UEL provides a safe, barrier-free channel for students facing or witnessing physical violence, emotional bullying, cyberbullying, harassment, or mental health distress—ensuring every report reaches qualified responders promptly.',
            style: const TextStyle(
              fontSize: 14,
              color: PortalColors.textPrimary,
              height: 1.65,
            ),
          ),
          const SizedBox(height: 22),

          // 4. Quy trình phân tuyến xử lý 3 cấp (AI RiskScore)
          _AboutSectionHeading(
            icon: Icons.route_rounded,
            title: isVi
                ? '2. Quy trình phân tuyến thông minh 3 cấp (AI RiskScore)'
                : '2. 3-Tier AI RiskScore Dispatch Model',
          ),
          const SizedBox(height: 10),
          _AboutTierCard(
            badge: isVi ? 'TUYẾN 1' : 'TIER 1',
            badgeColor: const Color(0xFF1565C0),
            title: isVi
                ? 'Giảng viên & Cố vấn học tập (RiskScore < 0.65 · Định danh)'
                : 'Faculty & Academic Advisors (RiskScore < 0.65 · Identified)',
            desc: isVi
                ? 'Tiếp nhận các mâu thuẫn học đường mức Thấp – Trung bình, lắng nghe, hòa giải và hỗ trợ sớm ngay tại lớp/khoa.'
                : 'Handles low-to-medium identified campus conflicts with early mediation and mentoring.',
          ),
          const SizedBox(height: 10),
          _AboutTierCard(
            badge: isVi ? 'TUYẾN 2' : 'TIER 2',
            badgeColor: const Color(0xFF0D9488),
            title: isVi
                ? 'Chuyên viên Tâm lý & Phòng CTSV (0.65 – 0.80 · Bắt nạt mạng · 100% ca Ẩn danh)'
                : 'Counselors & Student Affairs (0.65 – 0.80 · Cyberbullying · All Anonymous)',
            desc: isVi
                ? 'Bảo vệ danh tính tuyệt đối cho mọi hồ sơ ẩn danh ANON-xxxx, mở phòng chat tư vấn 1-1 bảo mật và hỗ trợ pháp lý – tâm lý.'
                : 'Protects anonymous ANON-xxxx reporters, provides 1-on-1 confidential counseling, and coordinates evidence review.',
          ),
          const SizedBox(height: 10),
          _AboutTierCard(
            badge: isVi ? 'TUYẾN 3' : 'TIER 3',
            badgeColor: PortalColors.sosRed,
            title: isVi
                ? 'Tổ Phản ứng nhanh & Ban Giám hiệu (RiskScore ≥ 0.80 hoặc SOS Khẩn cấp)'
                : 'Rapid Response & Leadership (RiskScore ≥ 0.80 or Emergency SOS)',
            desc: isVi
                ? 'Kích hoạt định vị GPS tức thì, điều phối an ninh & y tế tiếp cận hiện trường dưới 15 phút; tự động cảnh báo leo thang nếu quá hạn SLA.'
                : 'Activates instant GPS dispatch for security & medical aid under 15 minutes with automatic SLA escalation.',
          ),
          const SizedBox(height: 22),

          // 5. Công nghệ AI Đa phương thức
          _AboutSectionHeading(
            icon: Icons.auto_awesome_outlined,
            title: isVi
                ? '3. Công nghệ AI Đa phương thức tích hợp'
                : '3. Multimodal AI Analysis Engine',
          ),
          const SizedBox(height: 10),
          _InfoHighlightRow(
            icon: Icons.text_snippet_outlined,
            title: isVi
                ? 'Phân tích văn bản tiếng Việt (PhoBERT)'
                : 'Vietnamese NLP (PhoBERT)',
            desc: isVi
                ? 'Nhận diện hành vi bạo lực, đe dọa, cô lập, tự hại và tự động phân loại mức độ rủi ro.'
                : 'Detects bullying, threats, exclusion, and self-harm signals in Vietnamese text.',
          ),
          const SizedBox(height: 12),
          _InfoHighlightRow(
            icon: Icons.graphic_eq_rounded,
            title: isVi
                ? 'Nhận diện giọng nói & âm thanh khẩn cấp (Faster-Whisper + Acoustic)'
                : 'Speech & Scream Detection (Faster-Whisper + Acoustic)',
            desc: isVi
                ? 'Chuyển lời nói trong file ghi âm/video thành văn bản và phát hiện tiếng la hét hoặc đỉnh âm lượng bất thường.'
                : 'Transcribes audio/video evidence and flags screams or sudden acoustic spikes.',
          ),
          const SizedBox(height: 12),
          _InfoHighlightRow(
            icon: Icons.document_scanner_outlined,
            title: isVi
                ? 'Đọc chứng cứ hình ảnh (OCR) & Tổng hợp đa bằng chứng'
                : 'Image OCR & Multi-Evidence Risk Fusion',
            desc: isVi
                ? 'Trích xuất nội dung từ ảnh chụp màn hình tin nhắn bắt nạt mạng, tổng hợp điểm rủi ro theo cơ chế Worst-case + cộng hưởng có trần.'
                : 'Extracts text from cyberbullying screenshots and fuses multi-evidence risk scores safely.',
          ),
          const SizedBox(height: 24),

          // 6. Hành động nhanh
          const Divider(height: 1, color: PortalColors.divider),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed: onTapReport,
                style: ElevatedButton.styleFrom(
                  backgroundColor: PortalColors.primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                icon: const Icon(Icons.send_rounded, size: 17),
                label: Text(isVi ? 'Gửi tin báo ngay' : 'Submit Report Now'),
              ),
              if (onTapSos != null)
                ElevatedButton.icon(
                  onPressed: onTapSos,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: PortalColors.sosRed,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  icon: const Icon(Icons.sos_rounded, size: 18),
                  label: Text(isVi ? 'Phát tín hiệu SOS' : 'Emergency SOS'),
                ),
              if (onTapTrack != null)
                OutlinedButton.icon(
                  onPressed: onTapTrack,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: PortalColors.royalBlue,
                    side: const BorderSide(color: PortalColors.skyBorder),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  icon: const Icon(Icons.search_rounded, size: 17),
                  label: Text(isVi ? 'Tra cứu mã ANON' : 'Track ANON Code'),
                ),
            ],
          ),
        ],
      ),
      guideTitle: isVi
          ? 'Đơn vị vận hành & Cam kết bảo mật'
          : 'Operations & Privacy',
      guideChild: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _GuideStepRich(
            step: isVi ? 'Cơ quan chủ quản: ' : 'Institution: ',
            body: isVi
                ? 'Trường Đại học Kinh tế - Luật (ĐHQG-HCM).'
                : 'University of Economics and Law (VNU-HCM).',
          ),
          const SizedBox(height: 12),
          _GuideStepRich(
            step: isVi ? 'Đơn vị trực tiếp nhận: ' : 'Operating Units: ',
            body: isVi
                ? 'Phòng Công tác Sinh viên (P. A.104), Tổ Tư vấn Tâm lý Học đường và Đội An ninh Khuôn viên.'
                : 'Student Affairs Office (A.104), Campus Counseling Team, and 24/7 Campus Security.',
          ),
          const SizedBox(height: 12),
          _GuideStepRich(
            step: isVi ? 'Địa chỉ: ' : 'Address: ',
            body: isVi
                ? 'Số 669 Quốc lộ 1, P. Linh Xuân, TP. Thủ Đức, TP. Hồ Chí Minh.'
                : '669 National Highway 1, Linh Xuan, Thu Duc City, HCMC.',
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: PortalColors.divider),
          const SizedBox(height: 14),
          _GuideStepRich(
            step: isVi ? 'Hotline An ninh & SOS 24/7: ' : '24/7 SOS Hotline: ',
            body: '(028) 3724 4555',
          ),
          const SizedBox(height: 10),
          const _GuideStepRich(
            step: 'Email: ',
            body: 'ctsv@uel.edu.vn · tamly@uel.edu.vn',
          ),
          const SizedBox(height: 10),
          _GuideStepRich(
            step: isVi ? 'Khẩn cấp quốc gia: ' : 'National Hotlines: ',
            body: isVi
                ? '111 (Bảo vệ trẻ em) · 113 (Công an) · 115 (Cấp cứu)'
                : '111 (Child Protection) · 113 (Police) · 115 (EMS)',
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: PortalColors.divider),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: PortalColors.skyTint,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: PortalColors.skyBorder),
            ),
            child: Text(
              isVi
                  ? 'Cam kết bảo mật: Nhà trường nghiêm cấm mọi hành vi tiết lộ danh tính hoặc trả đũa người phản ánh. Hồ sơ ẩn danh ANON-xxxx chỉ cán bộ có thẩm quyền mới được quyền tiếp cận.'
                  : 'Privacy Guarantee: Retaliation or disclosure of reporter identity is strictly prohibited. Anonymous ANON-xxxx cases are restricted to authorized specialists only.',
              style: const TextStyle(
                fontSize: 12.5,
                color: PortalColors.royalBlue,
                height: 1.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AboutSectionHeading extends StatelessWidget {
  const _AboutSectionHeading({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 19, color: PortalColors.navy),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: PortalColors.navyDark,
            ),
          ),
        ),
      ],
    );
  }
}

class _AboutTierCard extends StatelessWidget {
  const _AboutTierCard({
    required this.badge,
    required this.badgeColor,
    required this.title,
    required this.desc,
  });

  final String badge;
  final Color badgeColor;
  final String title;
  final String desc;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: PortalColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: badgeColor.withValues(alpha: 0.35)),
            ),
            child: Text(
              badge,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: badgeColor,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.8,
                    fontWeight: FontWeight.w700,
                    color: PortalColors.textDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  desc,
                  style: const TextStyle(
                    fontSize: 13,
                    color: PortalColors.textSecondary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 4. TRANG SOS KHẨN CẤP NỘI TUYẾN (KHÔNG pop-up)
// =============================================================================

class PortalSosPage extends StatefulWidget {
  const PortalSosPage({
    super.key,
    required this.onBackHome,
    required this.onOpenTrackWithCode,
  });

  final VoidCallback onBackHome;
  final ValueChanged<String> onOpenTrackWithCode;

  @override
  State<PortalSosPage> createState() => _PortalSosPageState();
}

class _PortalSosPageState extends State<PortalSosPage> {
  final _locationCtrl = TextEditingController(text: 'Tòa A · Khuôn viên UEL');
  final _noteCtrl = TextEditingController();
  final _caseService = CaseService();

  double? _lat;
  double? _lng;
  bool _locating = false;
  bool _sending = false;
  String? _error;
  CaseModel? _sentSos;

  @override
  void initState() {
    super.initState();
    _resolveGps();
  }

  @override
  void dispose() {
    _locationCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _resolveGps() async {
    setState(() => _locating = true);
    final coords = await getCoordinatesWeb();
    if (!mounted) return;
    if (coords != null) {
      setState(() {
        _lat = coords.lat;
        _lng = coords.lng;
      });
      final addr = await _caseService.reverseGeocode(coords.lat, coords.lng);
      if (mounted && addr != null && addr.isNotEmpty) {
        _locationCtrl.text = addr;
      }
    }
    if (mounted) setState(() => _locating = false);
  }

  Future<void> _sendSos() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final created = await _caseService.submitReport(
        description: _noteCtrl.text.trim().isNotEmpty
            ? _noteCtrl.text.trim()
            : 'Tín hiệu SOS khẩn cấp cần hỗ trợ ngay lập tức.',
        location: _locationCtrl.text.trim().isNotEmpty
            ? _locationCtrl.text.trim()
            : 'Khuôn viên UEL',
        reportType: 'SOS',
        incidentType: ChoiceLabels.autoDetect,
        priority: 'critical',
        anonymous: !ApiSession.instance.isLoggedIn,
        latitude: _lat,
        longitude: _lng,
      );
      if (!mounted) return;
      setState(() {
        _sending = false;
        _sentSos = created;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVi = AppLanguage.instance.isVietnamese;
    return _PortalTwoColumnShell(
      mainTitle: isVi
          ? 'PHÁT TÍN HIỆU SOS KHẨN CẤP 24/7'
          : '24/7 EMERGENCY SOS BEACON',
      mainHeaderColor: PortalColors.sosRed,
      onBackHome: widget.onBackHome,
      mainChild: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_sentSos != null) ...[
            _InlineSuccessBanner(
              createdCase: _sentSos!,
              isSos: true,
              isVi: isVi,
              onTrack: () =>
                  widget.onOpenTrackWithCode(_sentSos!.anonymousCode),
            ),
            const SizedBox(height: 18),
          ],
          _FormRow1022(
            label: isVi ? 'Vị trí hiện tại' : 'Current location',
            requiredField: true,
            field: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _locationCtrl,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(
                        Icons.location_on_rounded,
                        color: PortalColors.sosRed,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDialog<PickedLocation>(
                      context: context,
                      builder: (ctx) => LocationPickerDialog(
                        initial: PickedLocation(
                          latitude: _lat ?? 10.870389,
                          longitude: _lng ?? 106.778278,
                          addressText: _locationCtrl.text,
                        ),
                        apiBaseUrl: ApiEndpoints.baseUrl,
                        userAgentPackageName: 'com.uel.svps',
                      ),
                    );
                    if (picked == null || !mounted) return;
                    setState(() {
                      if (picked.hasCoordinates) {
                        _lat = picked.latitude;
                        _lng = picked.longitude;
                      }
                      final addr = (picked.addressText ?? '').trim();
                      if (addr.isNotEmpty) {
                        _locationCtrl.text = addr;
                      }
                    });
                  },
                  icon: const Icon(Icons.map_rounded, size: 17),
                  label: Text(isVi ? 'Bản đồ' : 'Map'),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: _locating ? null : _resolveGps,
                  icon: _locating
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location_rounded, size: 17),
                  label: Text(
                    _lat != null
                        ? 'GPS OK'
                        : (isVi ? 'Lấy GPS' : 'Get GPS'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _FormRow1022(
            label: isVi ? 'Mô tả nhanh tình huống' : 'Quick note',
            field: TextField(
              controller: _noteCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: isVi
                    ? 'VD: Đang có xô xát / cần bảo vệ hỗ trợ gấp...'
                    : 'Briefly describe the emergency...',
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(
                color: PortalColors.sosRed,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: _sending ? null : _sendSos,
              style: ElevatedButton.styleFrom(
                backgroundColor: PortalColors.sosRed,
                foregroundColor: Colors.white,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              icon: _sending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.sos_rounded, size: 19),
              label: Text(
                isVi ? 'GỬI SOS NGAY' : 'SEND SOS NOW',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
      guideTitle: isVi ? 'Hướng dẫn xử lý khẩn cấp' : 'Emergency Protocol',
      guideChild: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _GuideStepRich(
            step: isVi ? 'Phản hồi < 15 phút: ' : 'SLA < 15 mins: ',
            body: isVi
                ? 'Tín hiệu SOS được chuyển thẳng đến Tổ phản ứng nhanh tuyến 3 (An ninh & Phòng CTSV).'
                : 'SOS alerts route directly to Tier 3 Rapid Response.',
          ),
          const SizedBox(height: 12),
          _GuideStepRich(
            step: isVi ? 'Hotline khẩn cấp: ' : 'Emergency Hotline: ',
            body: '(028) 3724 4555 · 113 (Công an) · 115 (Cấp cứu)',
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 5. TRANG TƯ VẤN TÂM LÝ 1-1 NỘI TUYẾN (KHÔNG pop-up)
// =============================================================================

class PortalCounselingPage extends StatelessWidget {
  const PortalCounselingPage({super.key, required this.onBackHome});

  final VoidCallback onBackHome;

  @override
  Widget build(BuildContext context) {
    final isVi = AppLanguage.instance.isVietnamese;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: PortalColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: PortalColors.primaryBlue,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    isVi
                        ? 'TƯ VẤN TÂM LÝ HỌC ĐƯỜNG 1-1'
                        : '1-ON-1 CAMPUS COUNSELING',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: onBackHome,
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  icon: const Icon(Icons.arrow_back_rounded, size: 16),
                  label: Text(isVi ? 'Về trang chủ' : 'Back Home'),
                ),
              ],
            ),
          ),
          const SizedBox(
            height: 620,
            child: CounselingChatPanel(),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 6. TRANG ĐIỂM AN TOÀN & CẨM NANG (tham khảo từ flutter_application_mobile)
// =============================================================================

class _PortalSafeZonePoint {
  const _PortalSafeZonePoint({
    required this.name,
    required this.address,
    required this.hours,
    required this.description,
    required this.location,
    required this.icon,
    required this.color,
  });

  final String name;
  final String address;
  final String hours;
  final String description;
  final LatLng location;
  final IconData icon;
  final Color color;
}

class PortalSafeZonesPage extends StatefulWidget {
  const PortalSafeZonesPage({super.key, required this.onBackHome});

  final VoidCallback onBackHome;

  @override
  State<PortalSafeZonesPage> createState() => _PortalSafeZonesPageState();
}

class _PortalSafeZonesPageState extends State<PortalSafeZonesPage> {
  static const LatLng _campusCenter = LatLng(10.8705, 106.7784);
  static const List<_PortalSafeZonePoint> _zones = [
    _PortalSafeZonePoint(
      name: 'Phòng Công tác Sinh viên (P. A.104)',
      address: 'Tầng 1, Khu A — Trường ĐH Kinh tế - Luật',
      hours: '07:30 – 17:00 (Thứ 2 – Thứ 6)',
      description: 'Tiếp nhận tin báo trực tiếp, hỗ trợ học vụ và bảo vệ sinh viên.',
      location: LatLng(10.8706, 106.7785),
      icon: Icons.support_agent_rounded,
      color: Color(0xFF0D4D8A),
    ),
    _PortalSafeZonePoint(
      name: 'Tổ Tư vấn Tâm lý Học đường',
      address: 'Phòng Tham vấn, Khu A — UEL',
      hours: '08:00 – 20:00 (Thứ 2 – Thứ 7)',
      description: 'Tham vấn tâm lý 1-1 bảo mật, giải tỏa căng thẳng và tổn thương.',
      location: LatLng(10.8709, 106.7781),
      icon: Icons.psychology_rounded,
      color: Color(0xFF7C3AED),
    ),
    _PortalSafeZonePoint(
      name: 'Chốt Bảo vệ Cổng Chính & Khu B',
      address: 'Số 669 Quốc lộ 1, P. Linh Xuân, TP. Thủ Đức',
      hours: 'Trực an ninh 24/7',
      description: 'Tiếp cận khẩn cấp hiện trường xô xát, hỗ trợ di chuyển an toàn.',
      location: LatLng(10.8698, 106.7789),
      icon: Icons.shield_rounded,
      color: Color(0xFF1AA06A),
    ),
    _PortalSafeZonePoint(
      name: 'Trạm Y tế Trường UEL',
      address: 'Tầng trệt, Khu B — UEL',
      hours: '07:30 – 17:00 (Hỗ trợ sơ cứu khẩn)',
      description: 'Sơ cứu vết thương, ổn định sức khỏe thể chất và chuyển viện khi cần.',
      location: LatLng(10.8702, 106.7779),
      icon: Icons.local_hospital_rounded,
      color: Color(0xFFDC2626),
    ),
  ];

  final MapController _mapController = MapController();
  _PortalSafeZonePoint? _focusedZone;

  void _focusOnZone(_PortalSafeZonePoint zone) {
    setState(() => _focusedZone = zone);
    _mapController.move(zone.location, 17.5);
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isVi = AppLanguage.instance.isVietnamese;

    return _PortalTwoColumnShell(
      mainTitle: isVi
          ? 'ĐIỂM AN TOÀN (SAFE ZONES) TẠI KHUÔN VIÊN UEL'
          : 'UEL CAMPUS SAFE ZONES',
      onBackHome: widget.onBackHome,
      mainChild: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 300,
              decoration: BoxDecoration(
                border: Border.all(color: PortalColors.border),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: const MapOptions(
                      initialCenter: _campusCenter,
                      initialZoom: 16.5,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://mt1.google.com/vt/lyrs=m&x={x}&y={y}&z={z}&hl=vi',
                        userAgentPackageName: 'com.uel.svps',
                      ),
                      MarkerLayer(
                        markers: _zones.map((z) {
                          final isSelected = _focusedZone?.name == z.name;
                          return Marker(
                            point: z.location,
                            width: isSelected ? 46 : 38,
                            height: isSelected ? 46 : 38,
                            child: Tooltip(
                              message: z.name,
                              child: GestureDetector(
                                onTap: () => _focusOnZone(z),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: z.color,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2.5,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: z.color.withValues(alpha: 0.35),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    z.icon,
                                    color: Colors.white,
                                    size: isSelected ? 22 : 18,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: Material(
                      color: Colors.white,
                      shape: const CircleBorder(),
                      elevation: 3,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () {
                          setState(() => _focusedZone = null);
                          _mapController.move(_campusCenter, 16.5);
                        },
                        child: const Padding(
                          padding: EdgeInsets.all(10),
                          child: Icon(
                            Icons.my_location_rounded,
                            size: 20,
                            color: PortalColors.navy,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          ..._zones.map(
            (z) {
              final isSelected = _focusedZone?.name == z.name;
              return InkWell(
                onTap: () => _focusOnZone(z),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? z.color.withValues(alpha: 0.06)
                        : PortalColors.surfaceLow,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected ? z.color : PortalColors.border,
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: z.color.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          z.icon,
                          color: z.color,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              z.name,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: PortalColors.textDark,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${z.address}  ·  ${z.hours}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: PortalColors.royalBlue,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              z.description,
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: PortalColors.textSecondary,
                                height: 1.45,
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
        ],
      ),
      guideTitle: isVi ? 'Đường dây nóng khẩn cấp' : 'Emergency Hotlines',
      guideChild: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _GuideStepRich(
            step: 'An ninh UEL 24/7: ',
            body: '(028) 3724 4555',
          ),
          SizedBox(height: 10),
          _GuideStepRich(
            step: 'Tổng đài bảo vệ trẻ em / học sinh: ',
            body: '111 (miễn phí 24/7)',
          ),
          SizedBox(height: 10),
          _GuideStepRich(
            step: 'Cảnh sát phản ứng nhanh: ',
            body: '113',
          ),
        ],
      ),
    );
  }
}

class PortalHandbookPage extends StatelessWidget {
  const PortalHandbookPage({
    super.key,
    required this.onBackHome,
    required this.onTapReport,
  });

  final VoidCallback onBackHome;
  final VoidCallback onTapReport;

  @override
  Widget build(BuildContext context) {
    final isVi = AppLanguage.instance.isVietnamese;
    const items = [
      (
        '1. Nhận diện & lưu bằng chứng bắt nạt mạng',
        'Không xóa tin nhắn/bài đăng gốc. Chụp ảnh màn hình rõ tài khoản, nội dung, ngày giờ và sao chép đường dẫn bài viết trước khi chặn đối tượng.',
      ),
      (
        '2. Ứng phó khi bị đe dọa hoặc cô lập tại lớp học',
        'Giữ bình tĩnh, di chuyển tới khu vực đông người hoặc Điểm an toàn gần nhất. Ghi lại thời điểm, nhân chứng và gửi tin báo ẩn danh trên SVPS.',
      ),
      (
        '3. Quyền bảo mật khi tố giác ẩn danh',
        'Sinh viên có quyền giữ kín danh tính bằng mã ANON-xxxx. Nhà trường nghiêm cấm mọi hành vi trả đũa hoặc tiết lộ thông tin người báo cáo.',
      ),
    ];

    return _PortalTwoColumnShell(
      mainTitle: isVi
          ? 'CẨM NANG PHÒNG CHỐNG BẠO LỰC HỌC ĐƯỜNG'
          : 'CAMPUS SAFETY HANDBOOK',
      onBackHome: onBackHome,
      mainChild: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...items.map(
            (e) => Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: PortalColors.surfaceLow,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: PortalColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    e.$1,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: PortalColors.navy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    e.$2,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: PortalColors.textPrimary,
                      height: 1.55,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: onTapReport,
            style: ElevatedButton.styleFrom(
              backgroundColor: PortalColors.primaryBlue,
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            icon: const Icon(Icons.send_rounded, size: 17),
            label: Text(isVi ? 'Gửi tin báo ngay' : 'Submit Report'),
          ),
        ],
      ),
      guideTitle: isVi ? 'Lưu ý quan trọng' : 'Important Notes',
      guideChild: const _GuideStepRich(
        step: 'Nguyên tắc 3 KHÔNG: ',
        body:
            'Không im lặng chịu đựng · Không tự ý đối đầu khi mất an toàn · Không chia sẻ nội dung bôi nhọ trên mạng xã hội.',
      ),
    );
  }
}

// =============================================================================
// 7. TRANG ĐỌC CHI TIẾT BÀI BÁO NỘI TUYẾN (KHÔNG pop-up)
// =============================================================================

class PortalArticleDetailPage extends StatelessWidget {
  const PortalArticleDetailPage({
    super.key,
    required this.item,
    required this.onBack,
    required this.onTapReport,
  });

  final PortalNewsItem item;
  final VoidCallback onBack;
  final VoidCallback onTapReport;

  @override
  Widget build(BuildContext context) {
    final isVi = AppLanguage.instance.isVietnamese;
    return _PortalTwoColumnShell(
      mainTitle: '${item.badge(isVi).toUpperCase()} — ${item.sourceName}',
      onBackHome: onBack,
      mainChild: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.title(isVi),
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: PortalColors.textDark,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 14,
                color: PortalColors.textMuted,
              ),
              const SizedBox(width: 6),
              Text(
                '${item.publishedDate}  ·  ${item.effectiveAuthor(isVi)}',
                style: const TextStyle(
                  fontSize: 13,
                  color: PortalColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: item.imageUrl.isNotEmpty
                ? Image.network(
                    item.imageUrl,
                    height: 300,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Image.asset(
                      item.effectiveAsset,
                      height: 300,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  )
                : Image.asset(
                    item.effectiveAsset,
                    height: 300,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
          ),
          const SizedBox(height: 18),
          Text(
            item.content(isVi),
            style: const TextStyle(
              fontSize: 15,
              color: PortalColors.textPrimary,
              height: 1.7,
            ),
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              OutlinedButton.icon(
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded, size: 17),
                label: Text(isVi ? 'Quay lại danh sách' : 'Back to list'),
              ),
              if (item.articleUrl.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => openUrl(item.articleUrl),
                  icon: const Icon(Icons.open_in_new_rounded, size: 17),
                  label: Text(isVi ? 'Đọc bài báo gốc' : 'Open original article'),
                ),
              ElevatedButton.icon(
                onPressed: onTapReport,
                style: ElevatedButton.styleFrom(
                  backgroundColor: PortalColors.primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                ),
                icon: const Icon(Icons.send_rounded, size: 17),
                label: Text(
                  isVi ? 'Gửi tin báo liên quan' : 'Report Related Issue',
                ),
              ),
            ],
          ),
        ],
      ),
      guideTitle: isVi ? 'Thông tin nguồn bài viết' : 'Article Info',
      guideChild: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _GuideStepRich(
            step: isVi ? 'Chuyên mục: ' : 'Category: ',
            body: item.badge(isVi),
          ),
          const SizedBox(height: 10),
          _GuideStepRich(
            step: isVi ? 'Nguồn: ' : 'Source: ',
            body: item.sourceName,
          ),
          const SizedBox(height: 10),
          _GuideStepRich(
            step: isVi ? 'Ngày đăng: ' : 'Published: ',
            body: item.publishedDate,
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// SMALL HELPERS
// =============================================================================

class _InlineSuccessBanner extends StatelessWidget {
  const _InlineSuccessBanner({
    required this.createdCase,
    required this.isSos,
    required this.isVi,
    required this.onTrack,
  });

  final CaseModel createdCase;
  final bool isSos;
  final bool isVi;
  final VoidCallback onTrack;

  @override
  Widget build(BuildContext context) {
    final code = createdCase.anonymousCode;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: PortalColors.successBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: PortalColors.successGreen),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: Color(0xFF15803D),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isSos
                      ? (isVi
                          ? 'Đã phát tín hiệu SOS #CASE-${createdCase.id} thành công!'
                          : 'SOS #CASE-${createdCase.id} sent!')
                      : (isVi
                          ? 'Đã gửi tin báo #CASE-${createdCase.id} thành công!'
                          : 'Report #CASE-${createdCase.id} submitted!'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF15803D),
                  ),
                ),
              ),
            ],
          ),
          if (code.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  '${isVi ? 'Mã theo dõi ẩn danh' : 'Anonymous Code'}: ',
                  style: const TextStyle(fontSize: 13.5),
                ),
                SelectableText(
                  code,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: PortalColors.navy,
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: isVi ? 'Sao chép mã' : 'Copy',
                  icon: const Icon(Icons.copy_rounded, size: 17),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: code));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Đã sao chép mã $code')),
                    );
                  },
                ),
                const Spacer(),
                TextButton(
                  onPressed: onTrack,
                  child: Text(isVi ? 'Tra cứu ngay →' : 'Track now →'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _GuideStepRich extends StatelessWidget {
  const _GuideStepRich({required this.step, required this.body});

  final String step;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        style: const TextStyle(
          fontSize: 13.5,
          color: PortalColors.textPrimary,
          height: 1.55,
        ),
        children: [
          TextSpan(
            text: step,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          TextSpan(text: body),
        ],
      ),
    );
  }
}

class _InfoHighlightRow extends StatelessWidget {
  const _InfoHighlightRow({
    required this.icon,
    required this.title,
    required this.desc,
  });

  final IconData icon;
  final String title;
  final String desc;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: PortalColors.skyTint,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: PortalColors.royalBlue, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: PortalColors.textDark,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                desc,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: PortalColors.textSecondary,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
