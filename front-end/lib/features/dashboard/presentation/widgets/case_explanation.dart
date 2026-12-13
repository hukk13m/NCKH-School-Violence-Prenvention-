import 'package:flutter/material.dart';

import '../../../../core/constants/choice_labels.dart';
import '../../data/case_service.dart';

/// Thẻ "Vì sao có mức này": lý do viết bằng câu thường cho cán bộ;
/// điểm thành phần, công thức và xác suất để trong mục "Chi tiết kỹ thuật" (mặc định thu gọn).
class CaseExplanationCard extends StatelessWidget {
  final CaseModel c;
  final bool isVi;
  const CaseExplanationCard({super.key, required this.c, this.isVi = true});

  static const _step = 0.2; // F = số vụ × 0.2, H = số vụ × 0.2 (backend ai_engine/explain.py)
  static const _components = {
    'T': 'Mức gây hại',
    'S': 'Mức nghiêm trọng của loại hành vi',
    'K': 'Từ khóa',
    'F': 'Vụ liên quan trong 7 ngày',
    'H': 'Vụ liên quan trước đó',
  };
  static const _weights = {'T': 0.35, 'S': 0.20, 'K': 0.15, 'F': 0.15, 'H': 0.15};

  double _value(String key) => switch (key) {
    'T' => c.toxicityScore,
    'S' => c.sentimentScore,
    'K' => c.keywordScore,
    'F' => c.frequencyScore,
    _ => c.historyScore,
  };

  /// Bỏ phần "[NGUY CƠ CAO - Điểm: 0.66]" ở đầu khuyến nghị.
  String get _recommendation => c.aiRecommendation.replaceFirst(RegExp(r'^\[[^\]]*\]\s*'), '').trim();

  Widget _line(IconData icon, Color color, Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 17, color: color),
        ),
        const SizedBox(width: 8),
        Expanded(child: child),
      ],
    ),
  );

  static const _text = TextStyle(fontSize: 13.5, height: 1.45, color: Color(0xFF1E293B));

  List<Widget> _reasons() {
    if (c.aiPending) {
      return [
        _line(
          Icons.hourglass_top_rounded,
          const Color(0xFF64748B),
          const Text('Hệ thống đang đánh giá báo cáo này, kết quả sẽ có sau ít phút.', style: _text),
        ),
      ];
    }
    final out = <Widget>[];
    if (c.aiStatus == 'fallback') {
      out.add(
        _line(
          Icons.info_outline,
          const Color(0xFF64748B),
          const Text(
            'Chưa đánh giá được nội dung (máy chủ đánh giá không phản hồi). Mức hiện tại dựa trên từ khóa và '
            'thông tin người báo, cần cán bộ đọc kỹ.',
            style: _text,
          ),
        ),
      );
    }
    if (c.aiEscalatedBy.isNotEmpty) {
      out.add(
        _line(
          Icons.priority_high_rounded,
          const Color(0xFFDC2626),
          Text(
            'Mức được nâng vì: ${c.aiEscalatedBy.map((k) => ChoiceLabels.flag(k, isVi: isVi)).join('; ')}.',
            style: _text.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      );
    }
    final phrases = c.keywords
        .where((k) => k['category'] != 'time_place')
        .map((k) => '"${k['phrase']}"')
        .toSet()
        .take(6)
        .toList();
    if (phrases.isNotEmpty) {
      out.add(
        _line(
          Icons.format_quote_rounded,
          const Color(0xFFEA580C),
          Text('Từ ngữ đáng chú ý: ${phrases.join(', ')}.', style: _text),
        ),
      );
    }
    if (c.aiCategory.isNotEmpty && c.aiCategory != 'khong_vi_pham') {
      out.add(
        _line(
          Icons.category_outlined,
          const Color(0xFF033877),
          Text('Hệ thống nhận ra hành vi: ${ChoiceLabels.incident(c.aiCategory, isVi: isVi)}.', style: _text),
        ),
      );
    } else if (c.aiCategory == 'khong_vi_pham') {
      out.add(
        _line(
          Icons.category_outlined,
          const Color(0xFF033877),
          const Text('Hệ thống không nhận ra hành vi vi phạm rõ ràng trong nội dung.', style: _text),
        ),
      );
    }
    final related = _relatedText();
    if (related != null) {
      out.add(_line(Icons.history_rounded, const Color(0xFF7C3AED), Text(related, style: _text)));
    }
    if (c.aiNeedsReview) {
      out.add(
        _line(
          Icons.visibility_outlined,
          const Color(0xFFD97706),
          const Text('Hệ thống chưa chắc chắn với vụ này, nên đọc kỹ nội dung trước khi xác nhận mức.', style: _text),
        ),
      );
    }
    if (out.isEmpty) {
      out.add(
        _line(
          Icons.check_circle_outline,
          const Color(0xFF059669),
          const Text('Không thấy dấu hiệu nguy hiểm đặc biệt trong nội dung.', style: _text),
        ),
      );
    }
    return out;
  }

  /// Câu về các vụ liên quan (F, H), theo cách hệ thống đã dùng để tìm vụ liên quan.
  String? _relatedText() {
    final recent = (c.frequencyScore / _step).round() - 1; // F tính cả vụ này
    final before = (c.historyScore / _step).round();
    if (c.aiContextBasis.isEmpty) {
      // Cách tính cũ: F = vụ cùng địa điểm trong 30 ngày, H = báo cáo trước đó của chính người báo
      final parts = [
        if (recent > 0) '$recent vụ khác cùng địa điểm trong 30 ngày',
        if (before > 0) 'người báo đã gửi $before báo cáo trước đó',
      ];
      if (parts.isEmpty) return null;
      final text = parts.join('; ');
      return '${text[0].toUpperCase()}${text.substring(1)}.';
    }
    if (c.aiContextBasis == 'none' || (recent <= 0 && before <= 0)) return null;
    final how = switch (c.aiContextBasis) {
      'subject' => 'cùng nạn nhân hoặc người bị phản ánh',
      'class' => 'cùng lớp người báo',
      _ => 'cùng địa điểm',
    };
    final parts = [if (recent > 0) '$recent vụ khác trong 7 ngày gần đây', if (before > 0) '$before vụ trước đó'];
    return 'Vụ liên quan ($how): ${parts.join(', ')}.';
  }

  Widget _technical() {
    const small = TextStyle(fontSize: 12.5, color: Color(0xFF334155), height: 1.4);
    final levels = c.aiLevelProbabilities.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final cats = c.aiProbabilities.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Điểm = 0.35×T + 0.20×S + 0.15×K + 0.15×F + 0.15×H = ${c.riskScore.toStringAsFixed(2)} '
          '(mức theo điểm: ≥0.80 Khẩn cấp, ≥0.65 Cao, ≥0.35 Trung bình)',
          style: small.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        for (final key in _components.keys)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text.rich(
              TextSpan(
                style: small,
                children: [
                  TextSpan(
                    text:
                        '$key – ${_components[key]}: ${_value(key).toStringAsFixed(2)} '
                        '(×${_weights[key]}). ',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: c.explain(key)),
                ],
              ),
            ),
          ),
        if (levels.isNotEmpty)
          Text(
            'Xác suất từng mức: ${levels.map((e) => '${ChoiceLabels.level(e.key, isVi: isVi)} ${(e.value * 100).round()}%').join(', ')}',
            style: small,
          ),
        if (cats.isNotEmpty)
          Text(
            'Xác suất loại hành vi: ${cats.take(3).map((e) => '${ChoiceLabels.incident(e.key, isVi: isVi)} ${(e.value * 100).round()}%').join(', ')}',
            style: small,
          ),
        if (c.modelVersion.isNotEmpty)
          Text('Phiên bản: ${c.modelVersion}', style: small.copyWith(color: const Color(0xFF64748B))),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.lightbulb_outline_rounded, size: 18, color: Color(0xFF033877)),
              SizedBox(width: 6),
              Text(
                'Vì sao có mức này',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: Color(0xFF033877)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ..._reasons(),
          if (!c.aiPending && _recommendation.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 2, bottom: 6),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(8)),
              child: Text('Gợi ý xử lý: $_recommendation', style: _text),
            ),
          if (!c.aiPending)
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 10),
                title: const Text(
                  'Chi tiết kỹ thuật',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)),
                ),
                children: [_technical()],
              ),
            ),
        ],
      ),
    );
  }
}
