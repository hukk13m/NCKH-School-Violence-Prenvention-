import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/choice_labels.dart';
import '../../../../core/localization/app_language.dart';
import '../../../../core/network/api_session.dart';
import '../../../../core/theme/portal_theme.dart';
import '../../../dashboard/data/case_service.dart';
import '../../../dashboard/presentation/web_utils/web_utils.dart';
import 'counseling_chat_panel.dart';

/// Mở hộp thoại gửi tín hiệu SOS khẩn cấp (dùng được cả khi CHƯA đăng nhập).
Future<void> showQuickSosDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => const _QuickSosDialog(),
  );
}

/// Mở hộp thoại gửi phản ánh ẩn danh nhanh (không bắt buộc đăng nhập).
Future<void> showQuickAnonymousReportDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => const _QuickAnonymousReportDialog(),
  );
}

/// Mở hộp thoại tra cứu hồ sơ bằng mã ẩn danh ANON-xxxx (không cần đăng nhập).
Future<void> showAnonymousTrackDialog(
  BuildContext context, {
  String initialCode = '',
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _AnonymousTrackDialog(initialCode: initialCode),
  );
}

Future<void> _showAnonymousCodeSuccessDialog(
  BuildContext context, {
  required CaseModel createdCase,
  required bool isSos,
}) {
  final isVi = AppLanguage.instance.isVietnamese;
  final code = createdCase.anonymousCode;

  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          Icon(
            isSos ? Icons.sos_rounded : Icons.check_circle_rounded,
            color: isSos ? PortalColors.sosRed : PortalColors.successGreen,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isSos
                  ? (isVi
                      ? 'Đã phát tín hiệu SOS khẩn cấp!'
                      : 'Emergency SOS Sent!')
                  : (isVi
                      ? 'Đã gửi phản ánh thành công!'
                      : 'Report Submitted Successfully!'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isSos
                  ? (isVi
                      ? 'Tín hiệu #CASE-${createdCase.id} đã được đẩy ngay tới Tổ phản ứng nhanh (Phòng CTSV & Chuyên viên trực).'
                      : 'Beacon #CASE-${createdCase.id} was dispatched immediately to the Rapid Response Team.')
                  : (isVi
                      ? 'Hồ sơ #CASE-${createdCase.id} đã được hệ thống tiếp nhận và phân tuyến xử lý.'
                      : 'Case #CASE-${createdCase.id} has been logged and routed.'),
              style: const TextStyle(
                fontSize: 13.5,
                color: PortalColors.textSecondary,
                height: 1.45,
              ),
            ),
            if (code.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                isVi
                    ? 'Lưu lại mã theo dõi ẩn danh của bạn để tra cứu tiến độ & chat 1-1:'
                    : 'Save your anonymous tracking code to check progress & chat:',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: PortalColors.navy,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: PortalColors.skyTint,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: PortalColors.primaryBlue),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        code,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: PortalColors.navy,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: isVi ? 'Sao chép mã' : 'Copy code',
                      icon: const Icon(Icons.copy_rounded, color: PortalColors.navy),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: code));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isVi ? 'Đã sao chép mã $code' : 'Copied $code',
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        ElevatedButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(isVi ? 'Đóng' : 'Close'),
        ),
      ],
    ),
  );
}

class _QuickSosDialog extends StatefulWidget {
  const _QuickSosDialog();

  @override
  State<_QuickSosDialog> createState() => _QuickSosDialogState();
}

class _QuickSosDialogState extends State<_QuickSosDialog> {
  final _locationCtrl = TextEditingController(text: 'Tòa A · Khuôn viên UEL');
  final _noteCtrl = TextEditingController();
  final _caseService = CaseService();
  double? _lat;
  double? _lng;
  bool _locating = false;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _resolveGps();
  }

  Future<void> _resolveGps() async {
    setState(() => _locating = true);
    final coords = await getCoordinatesWeb();
    if (!mounted) return;
    if (coords != null) {
      _lat = coords.lat;
      _lng = coords.lng;
      final addr = await _caseService.reverseGeocode(coords.lat, coords.lng);
      if (mounted && addr != null && addr.isNotEmpty) {
        _locationCtrl.text = addr;
      }
    }
    if (mounted) setState(() => _locating = false);
  }

  @override
  void dispose() {
    _locationCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendSos() async {
    final loc = _locationCtrl.text.trim();
    final desc = _noteCtrl.text.trim();
    final fullDesc = desc.isNotEmpty
        ? desc
        : 'TÍN HIỆU SOS KHẨN CẤP từ Cổng Web SVPS — Cần lực lượng hỗ trợ tại hiện trường ngay.';
    final fullLoc = loc.isNotEmpty ? loc : 'Khuôn viên Trường ĐH Kinh tế - Luật';
    final isAnon = !ApiSession.instance.isLoggedIn;

    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final created = await _caseService.submitReport(
        description: fullDesc,
        location: fullLoc,
        reportType: 'SOS',
        incidentType: 'bao_luc_the_chat',
        priority: 'critical',
        anonymous: isAnon,
        latitude: _lat,
        longitude: _lng,
      );
      if (!mounted) return;
      Navigator.pop(context);
      await _showAnonymousCodeSuccessDialog(
        context,
        createdCase: created,
        isSos: true,
      );
    } catch (e) {
      // Lưu vào hàng đợi offline trên trình duyệt để tự động gửi lại khi kết nối phục hồi
      OfflineSosQueueService.instance.enqueue(
        description: fullDesc,
        location: fullLoc,
        anonymous: isAnon,
        latitude: _lat,
        longitude: _lng,
      );
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error =
            'Không thể kết nối máy chủ. Tín hiệu SOS đã được lưu tạm và sẽ tự động gửi lại khi có mạng (${OfflineSosQueueService.instance.pendingCount} chờ gửi).';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVi = AppLanguage.instance.isVietnamese;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: PortalColors.sosBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.sos_rounded, color: PortalColors.sosRed, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isVi
                  ? 'Phát tín hiệu SOS khẩn cấp'
                  : 'Send Emergency SOS Beacon',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: PortalColors.sosRedDark,
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: PortalColors.sosBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: PortalColors.sosBorder),
              ),
              child: Text(
                isVi
                    ? 'Không cần đăng nhập. Hệ thống tự định vị GPS (nếu cấp quyền) và đẩy thẳng tới Tổ phản ứng nhanh (< 15 phút).'
                    : 'No login required. Captures GPS (when permitted) and routes to Rapid Response Team.',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: PortalColors.sosRedDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isVi ? 'Vị trí hiện tại của bạn' : 'Your current location',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                TextButton.icon(
                  onPressed: _locating ? null : _resolveGps,
                  icon: _locating
                      ? const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location_rounded, size: 15),
                  label: Text(
                    _lat != null
                        ? 'GPS: ${_lat!.toStringAsFixed(4)}, ${_lng!.toStringAsFixed(4)}'
                        : (isVi ? 'Lấy GPS' : 'Get GPS'),
                    style: const TextStyle(fontSize: 11.5),
                  ),
                ),
              ],
            ),
            TextField(
              controller: _locationCtrl,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.location_on_rounded, color: PortalColors.sosRed),
                hintText: isVi ? 'VD: Sân trường, Căn-tin, Phòng A.302...' : 'Building, room, or area...',
              ),
            ),
            const SizedBox(height: 12),
            Text(
              isVi ? 'Mô tả nhanh tình huống (tuỳ chọn)' : 'Quick situation note (optional)',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _noteCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: isVi
                    ? 'VD: Đang có xô xát / cần bảo vệ hỗ trợ gấp...'
                    : 'Briefly describe the emergency...',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  color: PortalColors.sosRed,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.pop(context),
          child: Text(isVi ? 'Hủy' : 'Cancel'),
        ),
        ElevatedButton.icon(
          onPressed: _sending ? null : _sendSos,
          icon: _sending
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.sos_rounded, size: 18),
          label: Text(isVi ? 'GỬI SOS NGAY' : 'SEND SOS NOW'),
          style: ElevatedButton.styleFrom(
            backgroundColor: PortalColors.sosRed,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          ),
        ),
      ],
    );
  }
}

class _QuickAnonymousReportDialog extends StatefulWidget {
  const _QuickAnonymousReportDialog();

  @override
  State<_QuickAnonymousReportDialog> createState() =>
      _QuickAnonymousReportDialogState();
}

class _QuickAnonymousReportDialogState
    extends State<_QuickAnonymousReportDialog> {
  final _descCtrl = TextEditingController();
  final _locationCtrl = TextEditingController(text: 'Khuôn viên UEL');
  final _caseService = CaseService();
  String _incidentType = ChoiceLabels.autoDetect;
  bool _isAnonymous = true;
  bool _sending = false;
  double? _lat;
  double? _lng;
  List<PlacePrediction> _predictions = const [];
  String? _error;

  @override
  void dispose() {
    _descCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  Future<void> _useGps() async {
    final coords = await getCoordinatesWeb();
    if (!mounted || coords == null) return;
    setState(() {
      _lat = coords.lat;
      _lng = coords.lng;
    });
    final addr = await _caseService.reverseGeocode(coords.lat, coords.lng);
    if (mounted && addr != null && addr.isNotEmpty) {
      setState(() => _locationCtrl.text = addr);
    }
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
    final desc = _descCtrl.text.trim();
    if (desc.isEmpty) {
      setState(() => _error = 'Vui lòng nhập nội dung phản ánh.');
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
      );
      if (!mounted) return;
      Navigator.pop(context);
      await _showAnonymousCodeSuccessDialog(
        context,
        createdCase: created,
        isSos: false,
      );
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
    final loggedIn = ApiSession.instance.isLoggedIn;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          const Icon(Icons.report_problem_rounded, color: PortalColors.navy),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isVi ? 'Tạo tin báo / Phản ánh nhanh' : 'Quick Incident Report',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: PortalColors.navy,
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: PortalColors.skyTint,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: PortalColors.skyBorder),
                ),
                child: Text(
                  loggedIn
                      ? (isVi
                          ? 'Bạn có thể bật ẩn danh để giấu hoàn toàn danh tính và nhận mã ANON.'
                          : 'You can enable anonymous mode to hide your identity and receive an ANON code.')
                      : (isVi
                          ? 'Gửi phản ánh không cần đăng nhập — hệ thống tự động bảo mật ẩn danh và cấp mã ANON để bạn theo dõi.'
                          : 'No login required — submitted anonymously with a private ANON tracking code.'),
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: PortalColors.navy,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isVi ? 'Phân loại sự cố' : 'Incident category',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: _incidentType,
                items: [
                  DropdownMenuItem(
                    value: ChoiceLabels.autoDetect,
                    child: Text(ChoiceLabels.incident(ChoiceLabels.autoDetect, isVi: isVi)),
                  ),
                  for (final code in ChoiceLabels.incidentTypes.keys)
                    DropdownMenuItem(
                      value: code,
                      child: Text(ChoiceLabels.incident(code, isVi: isVi)),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _incidentType = v);
                },
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isVi ? 'Địa điểm xảy ra' : 'Location',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  TextButton.icon(
                    onPressed: _useGps,
                    icon: const Icon(Icons.my_location_rounded, size: 15),
                    label: Text(
                      _lat != null
                          ? 'GPS: ${_lat!.toStringAsFixed(4)}, ${_lng!.toStringAsFixed(4)}'
                          : (isVi ? 'Lấy GPS hiện tại' : 'Use GPS'),
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                ],
              ),
              TextField(
                controller: _locationCtrl,
                onChanged: _onLocationChanged,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.place_outlined, color: PortalColors.navy),
                  hintText: isVi ? 'VD: Tòa B, KTX, Mạng xã hội...' : 'Location...',
                ),
              ),
              if (_predictions.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: PortalColors.border),
                  ),
                  child: Column(
                    children: _predictions
                        .map(
                          (p) => ListTile(
                            dense: true,
                            leading: const Icon(Icons.place_rounded, size: 16),
                            title: Text(
                              p.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                            onTap: () => _selectPlace(p),
                          ),
                        )
                        .toList(),
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                isVi ? 'Nội dung sự việc *' : 'Incident description *',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _descCtrl,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: isVi
                      ? 'Mô tả chi tiết thời gian, diễn biến, người liên quan...'
                      : 'Describe what happened, when, and where...',
                ),
              ),
              if (loggedIn) ...[
                const SizedBox(height: 8),
                CheckboxListTile(
                  value: _isAnonymous,
                  onChanged: (v) => setState(() => _isAnonymous = v ?? true),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    isVi ? 'Gửi dưới dạng ẩn danh' : 'Submit anonymously',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: PortalColors.sosRed,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.pop(context),
          child: Text(isVi ? 'Hủy' : 'Cancel'),
        ),
        ElevatedButton.icon(
          onPressed: _sending ? null : _submit,
          icon: _sending
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.send_rounded, size: 17),
          label: Text(isVi ? 'Gửi phản ánh' : 'Submit Report'),
        ),
      ],
    );
  }
}

class _AnonymousTrackDialog extends StatefulWidget {
  const _AnonymousTrackDialog({this.initialCode = ''});
  final String initialCode;

  @override
  State<_AnonymousTrackDialog> createState() => _AnonymousTrackDialogState();
}

class _AnonymousTrackDialogState extends State<_AnonymousTrackDialog> {
  late final TextEditingController _codeCtrl;
  final TextEditingController _supplementCtrl = TextEditingController();
  final _caseService = CaseService();
  bool _loading = false;
  bool _supplementing = false;
  CaseModel? _foundCase;
  String? _error;

  @override
  void initState() {
    super.initState();
    _codeCtrl = TextEditingController(text: widget.initialCode);
    if (widget.initialCode.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _lookup());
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
    setState(() => _supplementing = true);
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
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã bổ sung thông tin vào hồ sơ ẩn danh.')),
      );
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

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          const Icon(Icons.manage_search_rounded, color: PortalColors.navy),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isVi ? 'Tra cứu tiến độ mã ẩn danh ANON' : 'Track Anonymous Case',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: PortalColors.navy,
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _codeCtrl,
                      textCapitalization: TextCapitalization.characters,
                      onSubmitted: (_) => _lookup(),
                      decoration: InputDecoration(
                        hintText: isVi ? 'Nhập mã VD: ANON-8F2A...' : 'Enter code e.g. ANON-8F2A...',
                        prefixIcon: const Icon(Icons.vpn_key_outlined, size: 18),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _loading ? null : _lookup,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    ),
                    child: _loading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(isVi ? 'Tra cứu' : 'Track'),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: PortalColors.sosRed,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (_foundCase != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: PortalTheme.cardDecoration(
                    color: PortalColors.skyTint,
                    borderColor: PortalColors.skyBorder,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '#CASE-${_foundCase!.id.toString().padLeft(4, '0')}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: PortalColors.navy,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: PortalColors.primaryBlue,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              ChoiceLabels.status(_foundCase!.status, isVi: isVi),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _foundCase!.description,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: PortalColors.textPrimary,
                        ),
                      ),
                      if (_foundCase!.currentAssignment != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          '${isVi ? 'Bộ phận tiếp nhận' : 'Assigned'}: ${_foundCase!.currentAssignment!.assigneeRole}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: PortalColors.navy,
                          ),
                        ),
                      ],
                      if (_foundCase!.history.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        const Divider(height: 1),
                        const SizedBox(height: 8),
                        Text(
                          isVi ? 'Tiến độ xử lý gần nhất:' : 'Latest updates:',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: PortalColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        for (final h in _foundCase!.history.take(3))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '• ${h.action}: ${h.description}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: PortalColors.textSecondary,
                              ),
                            ),
                          ),
                      ],
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () {
                          final cid = _foundCase!.id;
                          final c = _codeCtrl.text.trim().toUpperCase();
                          Navigator.pop(context);
                          showCounselingHubDialog(
                            context,
                            initialCaseId: cid,
                            initialAnonCode: c,
                          );
                        },
                        icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                        label: Text(
                          isVi
                              ? 'Mở phòng chat 1-1 với Chuyên viên'
                              : 'Open 1-on-1 Counselor Chat',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  isVi ? 'Bổ sung thông tin mới cho hồ sơ:' : 'Add extra information:',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: PortalColors.navy,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _supplementCtrl,
                        decoration: InputDecoration(
                          hintText: isVi
                              ? 'Nhập tình tiết bổ sung...'
                              : 'Extra details...',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _supplementing ? null : _sendSupplement,
                      child: _supplementing
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(isVi ? 'Bổ sung' : 'Send'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(isVi ? 'Đóng' : 'Close'),
        ),
      ],
    );
  }
}
