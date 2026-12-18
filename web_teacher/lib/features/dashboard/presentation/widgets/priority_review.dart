import 'package:flutter/material.dart';

import '../../../../core/constants/choice_labels.dart';
import '../../data/case_service.dart';

/// Mức xử lý (phương án A): AI chỉ gợi ý, cán bộ xác nhận hoặc đổi mức. Xem backend cases/review.py.

Color levelColor(String code) => switch (code) {
  'critical' => const Color(0xFFDC2626),
  'high' => const Color(0xFFEA580C),
  'medium' => const Color(0xFFD97706),
  'low' => const Color(0xFF059669),
  _ => const Color(0xFF64748B),
};

/// Nhãn nhỏ trong danh sách vụ việc: mức xử lý + đã / chưa xác nhận.
class PriorityBadge extends StatelessWidget {
  final CaseModel c;
  final bool isVi;
  const PriorityBadge(this.c, {super.key, this.isVi = true});

  @override
  Widget build(BuildContext context) {
    final color = levelColor(c.priority);
    final confirmed = c.priorityConfirmed;
    return Tooltip(
      message: confirmed
          ? 'Mức xử lý đã được ${c.priorityConfirmedBy} xác nhận'
          : 'Mức tạm, chưa có cán bộ xác nhận'
                '${c.aiPending ? '' : ' (hệ thống gợi ý: ${ChoiceLabels.level(c.riskLevel, isVi: isVi)})'}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: confirmed ? color.withValues(alpha: 0.12) : Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: confirmed ? Colors.transparent : color, width: 1.2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(confirmed ? Icons.verified_rounded : Icons.help_outline_rounded, size: 13, color: color),
            const SizedBox(width: 4),
            Text(
              confirmed
                  ? ChoiceLabels.level(c.priority, isVi: isVi)
                  : '${ChoiceLabels.level(c.priority, isVi: isVi)} (tạm)',
              style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// Thẻ trong trang chi tiết: AI gợi ý vs mức xử lý, nút xác nhận / đổi mức.
class PriorityReviewCard extends StatelessWidget {
  final CaseModel c;
  final bool isVi;
  final VoidCallback onReview;
  const PriorityReviewCard({super.key, required this.c, required this.onReview, this.isVi = true});

  Widget _cell(String title, String value, Color color, String sub) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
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
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color),
          ),
          const SizedBox(height: 2),
          Text(sub, style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final ai = c.aiSuggestedLevel;
    final aiSub = c.aiPending
        ? 'Đang đánh giá'
        : c.aiNeedsReview
            ? 'Hệ thống chưa chắc chắn, nên xem kỹ'
            : 'Dựa trên nội dung, từ khóa và vụ liên quan';
    final mineSub = c.priorityConfirmed
        ? 'Đã xác nhận: ${c.priorityConfirmedBy}, ${c.priorityConfirmedAt}'
        : 'Mức tạm, chưa có cán bộ xác nhận.';
    final differs = !c.aiPending && ai != c.priority;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.needsConfirmation ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0), width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.fact_check_outlined, size: 18, color: Color(0xFF033877)),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'MỨC XỬ LÝ',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: Color(0xFF033877)),
                ),
              ),
              FilledButton.icon(
                onPressed: onReview,
                icon: Icon(c.priorityConfirmed ? Icons.edit_outlined : Icons.check_rounded, size: 16),
                label: Text(c.priorityConfirmed ? 'Đổi mức' : 'Xác nhận mức'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF033877),
                  textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _cell('HỆ THỐNG GỢI Ý', c.aiPending ? '…' : ChoiceLabels.level(ai, isVi: isVi), levelColor(ai), aiSub),
              const SizedBox(width: 10),
              _cell(
                c.priorityConfirmed ? 'MỨC XỬ LÝ (ĐÃ XÁC NHẬN)' : 'MỨC XỬ LÝ (TẠM)',
                ChoiceLabels.level(c.priority, isVi: isVi),
                levelColor(c.priority),
                mineSub,
              ),
            ],
          ),
          if (differs) ...[
            const SizedBox(height: 8),
            Text(
              CaseModel.levelRank(ai) > CaseModel.levelRank(c.priority)
                  ? 'Hệ thống đánh giá cao hơn mức xử lý hiện tại.'
                  : 'Mức xử lý cao hơn mức hệ thống gợi ý.',
              style: const TextStyle(fontSize: 12, color: Color(0xFF92400E), fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }
}

/// Hộp thoại xác nhận / đổi mức xử lý. Trả về vụ đã cập nhật, hoặc null nếu hủy.
Future<CaseModel?> showPriorityReviewDialog(
  BuildContext context,
  CaseModel c,
  CaseService service, {
  bool isVi = true,
}) {
  return showDialog<CaseModel>(
    context: context,
    builder: (_) => _PriorityReviewDialog(c: c, service: service, isVi: isVi),
  );
}

class _PriorityReviewDialog extends StatefulWidget {
  final CaseModel c;
  final CaseService service;
  final bool isVi;
  const _PriorityReviewDialog({required this.c, required this.service, required this.isVi});

  @override
  State<_PriorityReviewDialog> createState() => _PriorityReviewDialogState();
}

class _PriorityReviewDialogState extends State<_PriorityReviewDialog> {
  late String _level = widget.c.priority;
  late String _incident = widget.c.incidentType.isNotEmpty
      ? widget.c.incidentType
      : (widget.c.aiCategory.isNotEmpty ? widget.c.aiCategory : '');
  final _note = TextEditingController();
  bool _saving = false;
  String? _error;

  /// Mức để so khi hạ: AI gợi ý, hoặc mức tạm hiện tại nếu AI chưa có kết quả (giống server).
  String get _reference => widget.c.aiPending ? widget.c.priority : widget.c.riskLevel;
  bool get _lowering => CaseModel.levelRank(_level) < CaseModel.levelRank(_reference);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_lowering && _note.text.trim().length < 5) {
      setState(() => _error = 'Mức chọn thấp hơn mức gợi ý: vui lòng ghi lý do.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final updated = await widget.service.reviewCase(
        widget.c.id,
        level: _level,
        incidentType: _incident,
        note: _note.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(updated);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVi = widget.isVi;
    final c = widget.c;
    return AlertDialog(
      title: Text(
        'Mức xử lý vụ #CASE-${c.id.toString().padLeft(4, '0')}',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF033877)),
      ),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              c.aiPending
                  ? 'Hệ thống chưa đánh giá xong vụ này.'
                  : 'Hệ thống gợi ý: ${ChoiceLabels.level(c.riskLevel, isVi: isVi)}'
                        '${c.aiCategory.isNotEmpty ? ' – ${ChoiceLabels.incident(c.aiCategory, isVi: isVi)}' : ''}',
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _level,
              decoration: const InputDecoration(labelText: 'Mức xử lý', border: OutlineInputBorder(), isDense: true),
              items: [
                for (final code in ChoiceLabels.levels.keys)
                  DropdownMenuItem(
                    value: code,
                    child: Text(
                      ChoiceLabels.level(code, isVi: isVi),
                      style: TextStyle(color: levelColor(code), fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
              onChanged: _saving ? null : (v) => setState(() => _level = v ?? _level),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _incident,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Loại hành vi', border: OutlineInputBorder(), isDense: true),
              items: [
                const DropdownMenuItem(value: '', child: Text('Chưa phân loại')),
                for (final code in ChoiceLabels.incidentTypes.keys)
                  DropdownMenuItem(
                    value: code,
                    child: Text(ChoiceLabels.incident(code, isVi: isVi)),
                  ),
              ],
              onChanged: _saving ? null : (v) => setState(() => _incident = v ?? ''),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              enabled: !_saving,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: _lowering ? 'Lý do hạ mức (bắt buộc)' : 'Ghi chú (không bắt buộc)',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(), child: const Text('Hủy')),
        FilledButton(
          onPressed: _saving ? null : _save,
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF033877)),
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Text('Xác nhận'),
        ),
      ],
    );
  }
}
