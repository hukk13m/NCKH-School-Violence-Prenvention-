// lib/features/report/presentation/report_panel.dart
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../dashboard/presentation/location_picker_dialog.dart';
import '../../dashboard/presentation/web_utils.dart';
import '../data/case_service.dart';

class ReportPanel extends StatefulWidget {
  final String userId;
  final VoidCallback onReportSuccess;

  const ReportPanel({
    super.key,
    required this.userId,
    required this.onReportSuccess,
  });

  @override
  State<ReportPanel> createState() => _ReportPanelState();
}

class _ReportPanelState extends State<ReportPanel>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final CaseService _caseService = CaseService();

  final List<UploadedFile> _uploadedFiles = [];
  bool _isSubmitting = false;
  bool _isRecordingAudio = false;

  String _incidentType = "Physical Violence";
  bool _anonymous = false;

  final TextEditingController _reportController = TextEditingController();
  final TextEditingController _locationController =
  TextEditingController(text: 'Phòng 302, Tòa A');

  // ✅ Toạ độ GPS khi user chọn bản đồ
  double? _pickedLat;
  double? _pickedLng;

  // ─── Speech-to-Text ─────────────────────────────────────────
  late stt.SpeechToText _speechToText;
  bool _speechEnabled = false;
  bool _isListening = false;
  String _sttBaseText = '';

  // Đếm số lần tự restart STT trong một phiên ghi âm
  // (Web Speech API tự stop sau silence, cần restart để continue)
  int _sttRestartCount = 0;
  static const int _maxSttRestarts = 100;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _speechToText = stt.SpeechToText();
    _initSpeech();
    _pulseController =
        AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.14).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _reportController.dispose();
    _locationController.dispose();
    _pulseController.dispose();
    if (_isListening) _speechToText.stop();
    if (_isRecordingAudio) stopAudioRecordingWeb();
    super.dispose();
  }

  // ─── KHỞI TẠO SPEECH-TO-TEXT ────────────────────────────────
  Future<void> _initSpeech() async {
    try {
      _speechEnabled = await _speechToText.initialize(
        onError: (_) {
          if (mounted) {
            setState(() => _isListening = false);
            _pulseController.stop();
          }
          // Không auto-restart khi có error thật để tránh loop vô hạn
        },
        onStatus: (status) {
          if (!mounted) return;
          if (status == 'done' || status == 'notListening') {
            if (_isListening) {
              setState(() => _isListening = false);
              _pulseController.stop();
            }
            // Nếu user vẫn đang ghi âm → tự restart STT để tiếp tục transcribe
            _tryRestartSTTIfRecording();
          }
        },
      );
      setState(() {});
    } catch (_) {
      _speechEnabled = false;
    }
  }

  /// Tự khởi động lại STT nếu user vẫn đang trong phiên ghi âm.
  /// Web Speech API tự stop sau một khoảng silence (pauseFor),
  /// nên cần restart để không làm gián đoạn việc transcribe.
  void _tryRestartSTTIfRecording() {
    if (!_isRecordingAudio || !_speechEnabled) return;
    if (_sttRestartCount >= _maxSttRestarts) return;

    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted && _isRecordingAudio && _speechEnabled && !_isListening) {
        _sttRestartCount++;
        _startSTT();
      }
    });
  }

  /// Bắt đầu phiên STT. Append kết quả vào text đang có sẵn trong ô mô tả.
  Future<void> _startSTT() async {
    if (!_speechEnabled || _isListening) return;

    final currentText = _reportController.text.trimRight();
    _sttBaseText = currentText.isEmpty ? '' : '$currentText ';

    setState(() => _isListening = true);
    _pulseController.repeat(reverse: true);

    try {
      await _speechToText.listen(
        listenFor: const Duration(minutes: 5),
        pauseFor: const Duration(seconds: 30),
        listenOptions: stt.SpeechListenOptions(
          localeId: 'vi-VN',
          partialResults: true,
        ),
        onResult: (result) {
          if (!mounted) return;
          final recognized = result.recognizedWords.trim();
          if (recognized.isEmpty) return;
          final fullText = '$_sttBaseText$recognized';
          _reportController.text = fullText;
          _reportController.selection = TextSelection.fromPosition(
            TextPosition(offset: fullText.length),
          );
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() => _isListening = false);
        _pulseController.stop();
      }
    }
  }

  // ─── GHI ÂM + STT ĐỒNG THỜI ─────────────────────────────────
  Future<void> _toggleAudioRecording() async {
    if (_isRecordingAudio) {
      // ─── DỪNG: tắt ghi âm + tắt STT ───
      setState(() => _isRecordingAudio = false);
      stopAudioRecordingWeb();
      if (_isListening) {
        await _speechToText.stop();
        _pulseController.stop();
        if (mounted) setState(() => _isListening = false);
      }
      _sttRestartCount = 0;
      _showSnack('Đã dừng ghi âm và nhận dạng giọng nói.', Colors.blue);
      return;
    }

    // ─── BẮT ĐẦU: ghi âm + STT song song ───
    final success = await startAudioRecordingWeb((name, blobUrl, bytes) {
      if (!mounted) return;
      setState(() {
        _isRecordingAudio = false;
        _uploadedFiles.add(UploadedFile(
          name: name,
          size: 'Audio webm',
          isAudio: true,
          blobUrl: blobUrl,
          bytes: bytes,
        ));
      });
      _showSnack('Đã lưu file ghi âm: $name', const Color(0xFF1AA06A));
    });

    if (!success) {
      _showSnack('Không thể truy cập Microphone.', const Color(0xFFCF3C3C));
      return;
    }

    setState(() => _isRecordingAudio = true);
    _sttRestartCount = 0;

    if (_speechEnabled) {
      _showSnack('Đang ghi âm và nhận dạng giọng nói...', Colors.blue);
      if (!_isListening) {
        await _startSTT();
      }
    } else {
      _showSnack(
        'Đang ghi âm (Trình duyệt không hỗ trợ nhận dạng giọng nói).',
        Colors.orange,
      );
    }
  }

  // ─── MIC TRONG Ô MÔ TẢ ──────────────────────────────────────
  Future<void> _toggleSTT() async {
    if (!_speechEnabled) {
      return _showSnack(
          'Trình duyệt không hỗ trợ STT.', const Color(0xFFCF3C3C));
    }
    if (_isListening) {
      // Nếu đang ghi âm, tắt luôn cả ghi âm để đồng bộ trạng thái
      if (_isRecordingAudio) {
        await _toggleAudioRecording();
        return;
      }
      await _speechToText.stop();
      setState(() => _isListening = false);
      _pulseController.stop();
    } else {
      await _startSTT();
    }
  }

  // ─── BẢN ĐỒ ─────────────────────────────────────────────────
  Future<void> _openMapPicker() async {
    final result = await showDialog<PickedLocation>(
      context: context,
      builder: (ctx) => const LocationPickerDialog(),
    );
    if (result != null) {
      setState(() {
        _locationController.text = result.display;
        _pickedLat = result.latitude;
        _pickedLng = result.longitude;
      });
    }
  }

  // ─── ẢNH / FILE ─────────────────────────────────────────────
  void _captureImage() {
    captureImageWeb((name, size, bytes) {
      if (mounted) {
        setState(() => _uploadedFiles.add(UploadedFile(
          name: name,
          size: _formatBytes(size),
          bytes: bytes,
        )));
        _showSnack('Đã thêm ảnh: $name', const Color(0xFF1AA06A));
      }
    });
  }

  Future<void> _pickFiles() async {
    final result =
    await FilePicker.platform.pickFiles(allowMultiple: true, withData: true);
    if (result == null) return;
    setState(() {
      _uploadedFiles.addAll(result.files.map((f) => UploadedFile(
        name: f.name,
        size: _formatBytes(f.size),
        bytes: f.bytes,
        path: f.path,
      )));
    });
  }

  // ─── SUBMIT ─────────────────────────────────────────────────
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_locationController.text.trim().isEmpty) {
      return _showSnack('Vui lòng nhập vị trí.', const Color(0xFFCF3C3C));
    }

    setState(() => _isSubmitting = true);

    try {
      final processedFiles = <UploadedFile>[];
      for (final f in _uploadedFiles) {
        Uint8List? bytes = f.bytes;
        if (bytes == null && f.blobUrl != null) {
          final res = await http.get(Uri.parse(f.blobUrl!));
          if (res.statusCode == 200) bytes = res.bodyBytes;
        }
        processedFiles.add(UploadedFile(
          name: f.name,
          size: f.size,
          bytes: bytes,
          isAudio: f.isAudio,
        ));
      }

      await _caseService.submitReport(
        description: _reportController.text.trim(),
        location: _locationController.text.trim(),
        reportType: 'Report',
        priority: 'Normal',
        incidentType: _incidentType,
        anonymous: _anonymous,
        userId: widget.userId,
        latitude: _pickedLat,
        longitude: _pickedLng,
        files: processedFiles,
      );

      setState(() {
        _reportController.clear();
        _uploadedFiles.clear();
        _anonymous = false;
        _pickedLat = null;
        _pickedLng = null;
        _isSubmitting = false;
      });

      widget.onReportSuccess();
      _showSnack('Gửi báo cáo thành công!', const Color(0xFF1AA06A));
    } catch (e) {
      setState(() => _isSubmitting = false);
      _showSnack('Lỗi gửi báo cáo: $e', const Color(0xFFCF3C3C));
    }
  }

  void _showSnack(String msg, Color color) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ));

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

  // ─── BUILD ──────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _incidentType,
              decoration: const InputDecoration(
                labelText: "Loại sự việc",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.category_outlined),
              ),
              items: const [
                DropdownMenuItem(
                    value: "Physical Violence", child: Text("Bạo lực thể chất")),
                DropdownMenuItem(
                    value: "Verbal Abuse", child: Text("Xúc phạm bằng lời")),
                DropdownMenuItem(
                    value: "Cyberbullying", child: Text("Bắt nạt qua mạng")),
                DropdownMenuItem(value: "Threat", child: Text("Đe dọa")),
              ],
              onChanged: (v) => setState(() => _incidentType = v!),
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _locationController,
              decoration: InputDecoration(
                labelText: 'Vị trí / Địa điểm',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.location_on_outlined),
                suffixIcon: IconButton(
                  tooltip: 'Chọn trên bản đồ',
                  icon: const Icon(Icons.map),
                  onPressed: _openMapPicker,
                ),
              ),
              validator: (v) =>
              v == null || v.trim().isEmpty ? 'Vui lòng nhập vị trí' : null,
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _reportController,
              maxLines: 5,
              decoration: InputDecoration(
                labelText: 'Mô tả chi tiết sự việc',
                alignLabelWithHint: true,
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(
                    _isListening ? Icons.mic : Icons.mic_none,
                    color: _isListening ? Colors.red : null,
                  ),
                  onPressed: _toggleSTT,
                  tooltip: _isRecordingAudio
                      ? 'Đang ghi âm & nhận dạng – bấm để dừng'
                      : _isListening
                      ? 'Dừng nhập bằng giọng nói'
                      : 'Nhập bằng giọng nói',
                ),
              ),
              validator: (v) =>
              v == null || v.trim().isEmpty ? 'Vui lòng nhập mô tả' : null,
            ),
            const SizedBox(height: 10),

            CheckboxListTile(
              title: const Text("Gửi ẩn danh"),
              value: _anonymous,
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              onChanged: (v) => setState(() => _anonymous = v ?? false),
            ),
            const SizedBox(height: 10),

            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  const Text("Bằng chứng đính kèm",
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildActionIcon(
                          Icons.upload_file, 'Tải file', _pickFiles, Colors.blue),
                      _buildActionIcon(Icons.camera_alt, 'Chụp ảnh',
                          _captureImage, Colors.green),
                      _buildActionIcon(
                        _isRecordingAudio ? Icons.stop : Icons.mic,
                        _isRecordingAudio ? 'Dừng' : 'Ghi âm',
                        _toggleAudioRecording,
                        Colors.red,
                      ),
                    ],
                  ),
                  if (_uploadedFiles.isNotEmpty) ...[
                    const Divider(),
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _uploadedFiles.length,
                      itemBuilder: (context, i) {
                        final f = _uploadedFiles[i];
                        return ListTile(
                          dense: true,
                          leading: Icon(
                              f.isAudio
                                  ? Icons.audio_file
                                  : Icons.insert_drive_file,
                              color: Colors.blue),
                          title: Text(f.name,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(f.size),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () =>
                                setState(() => _uploadedFiles.removeAt(i)),
                          ),
                        );
                      },
                    )
                  ]
                ],
              ),
            ),
            const SizedBox(height: 20),

            ElevatedButton(
              onPressed: _isSubmitting ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0B6EDB),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: _isSubmitting
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('GỬI BÁO CÁO',
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionIcon(
      IconData icon, String label, VoidCallback onTap, Color color) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(fontSize: 12, color: color)),
          ],
        ),
      ),
    );
  }
}