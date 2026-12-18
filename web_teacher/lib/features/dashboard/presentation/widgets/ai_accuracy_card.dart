import 'package:flutter/material.dart';

import '../../../../core/constants/choice_labels.dart';
import '../../data/case_service.dart';

/// AI đúng bao nhiêu so với cán bộ duyệt (lần xác nhận mức xử lý mới nhất của mỗi vụ).
/// Số liệu thật thay cho bộ test tự tạo; xem backend cases/review.py: accuracy.
class AiAccuracyCard extends StatefulWidget {
  final bool isVi;
  const AiAccuracyCard({super.key, this.isVi = true});

  @override
  State<AiAccuracyCard> createState() => _AiAccuracyCardState();
}

class _AiAccuracyCardState extends State<AiAccuracyCard> {
  final CaseService _service = CaseService();
  Map<String, dynamic>? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await _service.fetchAiAccuracy();
      if (mounted) setState(() => _data = d);
    } catch (_) {
      if (mounted) setState(() => _data = const {});
    }
  }

  static String _pct(dynamic rate) => rate == null ? '–' : '${((rate as num) * 100).round()}%';

  Widget _stat(String title, String value, String sub, Color color) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color),
          ),
          Text(sub, style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final reviewed = (d?['reviewed_cases'] as num?)?.toInt() ?? 0;
    Widget body;
    if (d == null) {
      body = const LinearProgressIndicator(minHeight: 2);
    } else if (reviewed == 0) {
      body = const Text(
        'Chưa có vụ nào được cán bộ xác nhận mức xử lý. Khi cán bộ xác nhận, hệ thống so với mức đã gợi ý '
        'và hiện tỉ lệ đúng ở đây.',
        style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
      );
    } else {
      final level = (d['level'] as Map<String, dynamic>?) ?? const {};
      final label = (d['label'] as Map<String, dynamic>?) ?? const {};
      final byLabel = (d['by_label'] as Map<String, dynamic>?) ?? const {};
      final lower = (d['ai_lower'] as num?)?.toInt() ?? 0;
      final higher = (d['ai_higher'] as num?)?.toInt() ?? 0;
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _stat(
                'ĐÚNG MỨC NGUY CƠ',
                _pct(level['rate']),
                '${level['agree']}/${level['total']} vụ',
                const Color(0xFF033877),
              ),
              const SizedBox(width: 10),
              _stat('HỆ THỐNG CHẤM THẤP HƠN', '$lower', 'vụ có thể bỏ sót nguy cơ', const Color(0xFFDC2626)),
              const SizedBox(width: 10),
              _stat('HỆ THỐNG CHẤM CAO HƠN', '$higher', 'vụ báo động thừa', const Color(0xFFD97706)),
              const SizedBox(width: 10),
              _stat(
                'ĐÚNG LOẠI HÀNH VI',
                _pct(label['rate']),
                '${label['agree']}/${label['total']} vụ',
                const Color(0xFF059669),
              ),
            ],
          ),
          if (byLabel.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final e in byLabel.entries)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      '${ChoiceLabels.incident(e.key, isVi: widget.isVi)}: '
                      '${(e.value as Map)['agree']}/${(e.value as Map)['total']}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
              ],
            ),
          ],
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.fact_check_outlined, color: Color(0xFF033877), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Đối chiếu đánh giá tự động với cán bộ${reviewed > 0 ? ' ($reviewed vụ đã xác nhận)' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: Color(0xFF033877)),
                ),
              ),
              IconButton(
                tooltip: 'Tải lại',
                onPressed: () {
                  setState(() => _data = null);
                  _load();
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 10),
          body,
        ],
      ),
    );
  }
}
