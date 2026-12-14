// lib/features/report/presentation/sos_panel.dart
import 'package:flutter/material.dart';
import '../data/case_service.dart';

class SosPanel extends StatefulWidget {
  final String userId;
  final VoidCallback onSosSuccess;

  const SosPanel({super.key, required this.userId, required this.onSosSuccess});

  @override
  State<SosPanel> createState() => _SosPanelState();
}

class _SosPanelState extends State<SosPanel> {
  final CaseService _caseService = CaseService();
  bool _isSubmitting = false;

  Future<void> _submitSos() async {
    // Hiển thị hộp thoại xác nhận trước khi gửi
    final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Xác nhận gửi SOS', style: TextStyle(color: Colors.red)),
          content: const Text('Bạn có chắc chắn muốn gửi yêu cầu khẩn cấp? Lực lượng chức năng sẽ lập tức nhận được thông báo.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Gửi Ngay', style: TextStyle(color: Colors.white))
            ),
          ],
        )
    );

    if (confirm != true) return;

    setState(() => _isSubmitting = true);
    try {
      await _caseService.submitReport(
        description: 'Yêu cầu cấp cứu / KHẨN CẤP (SOS) từ ứng dụng.',
        location: 'Không xác định (Từ SOS Button)',
        reportType: 'SOS',
        priority: 'High',
        incidentType: 'Emergency',
        anonymous: false,
        userId: widget.userId,
      );
      setState(() => _isSubmitting = false);
      widget.onSosSuccess();
      _showSnack('Đã gửi SOS thành công! Vui lòng giữ liên lạc.', const Color(0xFF1AA06A));
    } catch (e) {
      setState(() => _isSubmitting = false);
      _showSnack('Lỗi gửi SOS: $e', const Color(0xFFCF3C3C));
    }
  }

  void _showSnack(String msg, Color color) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: color, behavior: SnackBarBehavior.floating)
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 100),
          const SizedBox(height: 20),
          const Text('YÊU CẦU TRỢ GIÚP KHẨN CẤP', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.red)),
          const SizedBox(height: 10),
          const Text('Chỉ sử dụng khi thực sự gặp nguy hiểm!', style: TextStyle(color: Colors.grey)),
          const SizedBox(height: 40),
          SizedBox(
            width: double.infinity,
            height: 70,
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _submitSos,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFCF3C3C),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 8,
              ),
              child: _isSubmitting
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('GỬI SOS NGAY', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
            ),
          ),
          const SizedBox(height: 20),
          const Text('Hệ thống sẽ tự động lấy vị trí và gửi cảnh báo đến Ban giám hiệu.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.grey)),
        ],
      ),
    );
  }
}