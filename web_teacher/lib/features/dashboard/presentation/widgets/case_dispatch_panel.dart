import 'package:flutter/material.dart';

import '../../../../core/network/api_session.dart';
import '../../data/case_service.dart';

String _portalRoleDisplay(String portalRole, {String fallback = ''}) {
  return switch (portalRole) {
    'student_affairs' => 'Phòng CTSV',
    'counselor' => 'Tư vấn tâm lý',
    'admin' => 'Quản trị / BGH',
    'teacher' => 'Giảng viên',
    _ => fallback.isNotEmpty ? fallback : 'Cán bộ',
  };
}

String _assignmentTypeLabel(String type) {
  return switch (type) {
    'auto' => 'Tự động điều phối',
    'escalated' => 'Chuyển tuyến',
    _ => 'Điều phối thủ công',
  };
}

/// Thẻ hiển thị người được phân công, lý do điều phối và nút Tiếp nhận / Chuyển tuyến / Phân công lại.
class CaseDispatchCard extends StatefulWidget {
  const CaseDispatchCard({
    super.key,
    required this.c,
    required this.caseService,
    required this.canManageDispatch,
    required this.onCaseUpdated,
  });

  final CaseModel c;
  final CaseService caseService;
  final bool canManageDispatch;
  final ValueChanged<CaseModel> onCaseUpdated;

  @override
  State<CaseDispatchCard> createState() => _CaseDispatchCardState();
}

class _CaseDispatchCardState extends State<CaseDispatchCard> {
  bool _busy = false;

  Future<void> _acceptCase() async {
    setState(() => _busy = true);
    try {
      final updated = await widget.caseService.acceptCase(widget.c.id);
      if (!mounted) return;
      widget.onCaseUpdated(updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã xác nhận tiếp nhận xử lý vụ việc.'),
          backgroundColor: Color(0xFF059669),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openEscalateDialog() async {
    String targetRole = 'counselor';
    final noteCtrl = TextEditingController();
    String? errorMsg;
    bool submitting = false;

    final updated = await showDialog<CaseModel>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Row(
            children: [
              Icon(Icons.trending_up_rounded, color: Color(0xFF9333EA)),
              SizedBox(width: 8),
              Text(
                'Chuyển tuyến vụ việc',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: Color(0xFF0F172A)),
              ),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Chọn bộ phận tuyến trên tiếp nhận:',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: targetRole,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'counselor', child: Text('Tư vấn viên tâm lý (Tuyến 2)')),
                    DropdownMenuItem(value: 'student_affairs', child: Text('Phòng Công tác Sinh viên (Tuyến 2–3)')),
                    DropdownMenuItem(value: 'admin', child: Text('Ban Giám hiệu / Quản trị (Tuyến 3)')),
                  ],
                  onChanged: submitting
                      ? null
                      : (v) {
                          if (v != null) setDlgState(() => targetRole = v);
                        },
                ),
                const SizedBox(height: 14),
                const Text(
                  'Lý do chuyển tuyến (tối thiểu 5 ký tự):',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: noteCtrl,
                  maxLines: 3,
                  enabled: !submitting,
                  decoration: InputDecoration(
                    hintText: 'Ví dụ: Em có dấu hiệu sang chấn tâm lý nặng / nguy cơ xô xát...',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 8),
                  Text(errorMsg!, style: const TextStyle(color: Colors.red, fontSize: 12.5)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            ElevatedButton.icon(
              onPressed: submitting
                  ? null
                  : () async {
                      final note = noteCtrl.text.trim();
                      if (note.length < 5) {
                        setDlgState(() => errorMsg = 'Vui lòng nhập lý do tối thiểu 5 ký tự.');
                        return;
                      }
                      setDlgState(() {
                        submitting = true;
                        errorMsg = null;
                      });
                      try {
                        final res = await widget.caseService.escalateCase(
                          widget.c.id,
                          targetRole: targetRole,
                          note: note,
                        );
                        if (ctx.mounted) Navigator.pop(ctx, res);
                      } catch (e) {
                        setDlgState(() {
                          submitting = false;
                          errorMsg = e.toString().replaceFirst('Exception: ', '');
                        });
                      }
                    },
              icon: submitting
                  ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send_rounded, size: 16),
              label: Text(submitting ? 'Đang chuyển...' : 'Xác nhận chuyển tuyến'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF9333EA),
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
    noteCtrl.dispose();

    if (updated != null && mounted) {
      widget.onCaseUpdated(updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã chuyển tuyến vụ việc lên cấp chuyên môn.'),
          backgroundColor: Color(0xFF9333EA),
        ),
      );
    }
  }

  Future<void> _openReassignDialog() async {
    late DispatchCandidatesResult candidates;
    try {
      candidates = await widget.caseService.fetchDispatchCandidates(widget.c.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không tải được danh sách cán bộ: $e'), backgroundColor: Colors.red),
      );
      return;
    }
    if (!mounted) return;

    int? selectedId = widget.c.currentAssignment?.assigneeId ?? candidates.recommendedAssigneeId;
    final noteCtrl = TextEditingController();
    bool submitting = false;
    String? errorMsg;

    final updated = await showDialog<CaseModel>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) {
          Widget buildGroup(String title, List<DispatchCandidate> list) {
            if (list.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 6),
                  child: Text(
                    title,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF475569)),
                  ),
                ),
                for (final u in list)
                  InkWell(
                    onTap: submitting ? null : () => setDlgState(() => selectedId = u.id),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: selectedId == u.id
                            ? const Color(0xFFEFF6FF)
                            : (u.recommended ? const Color(0xFFF0FDF4) : Colors.white),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: selectedId == u.id
                              ? const Color(0xFF033877)
                              : (u.recommended ? const Color(0xFF86EFAC) : const Color(0xFFE2E8F0)),
                          width: selectedId == u.id ? 1.5 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            selectedId == u.id ? Icons.radio_button_checked : Icons.radio_button_off,
                            size: 18,
                            color: selectedId == u.id ? const Color(0xFF033877) : const Color(0xFF94A3B8),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      u.fullName,
                                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                    ),
                                    if (u.recommended) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF16A34A),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: const Text(
                                          'GỢI Ý',
                                          style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                                        ),
                                      ),
                                    ],
                                    if (u.sameClass || u.sameDepartment) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFDBEAFE),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          u.sameClass ? 'Cùng lớp' : 'Cùng khoa',
                                          style: const TextStyle(color: Color(0xFF1D4ED8), fontSize: 10, fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                if (u.department.isNotEmpty)
                                  Text(
                                    u.department,
                                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                                  ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${u.activeCasesCount} ca mở',
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            title: const Row(
              children: [
                Icon(Icons.hub_outlined, color: Color(0xFF033877)),
                SizedBox(width: 8),
                Text(
                  'Điều phối / Phân công người xử lý',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: Color(0xFF033877)),
                ),
              ],
            ),
            content: SizedBox(
              width: 540,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (candidates.recommendedReason.isNotEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFBBF7D0)),
                        ),
                        child: Text(
                          'Gợi ý hệ thống (Tuyến ${candidates.recommendedTier}): ${candidates.recommendedReason}',
                          style: const TextStyle(fontSize: 12.5, color: Color(0xFF166534), fontWeight: FontWeight.w600),
                        ),
                      ),
                    buildGroup('PHÒNG CÔNG TÁC SINH VIÊN (CTSV)', candidates.studentAffairs),
                    buildGroup('TƯ VẤN TÂM LÝ', candidates.counselors),
                    buildGroup('GIẢNG VIÊN / CỐ VẤN', candidates.teachers),
                    buildGroup('BAN GIÁM HIỆU / QUẢN TRỊ', candidates.admins),
                    const SizedBox(height: 10),
                    TextField(
                      controller: noteCtrl,
                      enabled: !submitting,
                      decoration: InputDecoration(
                        labelText: 'Ghi chú điều phối (tuỳ chọn)',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                    if (errorMsg != null) ...[
                      const SizedBox(height: 8),
                      Text(errorMsg!, style: const TextStyle(color: Colors.red, fontSize: 12.5)),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: submitting ? null : () => Navigator.pop(ctx),
                child: const Text('Đóng'),
              ),
              OutlinedButton.icon(
                onPressed: submitting
                    ? null
                    : () async {
                        setDlgState(() {
                          submitting = true;
                          errorMsg = null;
                        });
                        try {
                          final res = await widget.caseService.assignCase(
                            widget.c.id,
                            auto: true,
                            note: noteCtrl.text.trim(),
                          );
                          if (ctx.mounted) Navigator.pop(ctx, res);
                        } catch (e) {
                          setDlgState(() {
                            submitting = false;
                            errorMsg = e.toString().replaceFirst('Exception: ', '');
                          });
                        }
                      },
                icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                label: const Text('Tự động chọn'),
              ),
              ElevatedButton.icon(
                onPressed: (submitting || selectedId == null)
                    ? null
                    : () async {
                        setDlgState(() {
                          submitting = true;
                          errorMsg = null;
                        });
                        try {
                          final res = await widget.caseService.assignCase(
                            widget.c.id,
                            assigneeId: selectedId,
                            note: noteCtrl.text.trim(),
                          );
                          if (ctx.mounted) Navigator.pop(ctx, res);
                        } catch (e) {
                          setDlgState(() {
                            submitting = false;
                            errorMsg = e.toString().replaceFirst('Exception: ', '');
                          });
                        }
                      },
                icon: submitting
                    ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.check_rounded, size: 16),
                label: const Text('Giao xử lý'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF033877),
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          );
        },
      ),
    );
    noteCtrl.dispose();

    if (updated != null && mounted) {
      widget.onCaseUpdated(updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã phân công cho ${updated.currentAssignment?.assigneeName ?? 'cán bộ mới'}.',
          ),
          backgroundColor: const Color(0xFF033877),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final assignment = widget.c.currentAssignment;
    final currentUserId = int.tryParse(ApiSession.instance.userId ?? '');
    final isAssignedToMe = assignment != null && currentUserId != null && assignment.assigneeId == currentUserId;
    final canAccept = assignment == null || (!assignment.isAccepted && (isAssignedToMe || widget.canManageDispatch));

    return Container(
      padding: const EdgeInsets.all(20),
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
              const Icon(Icons.hub_outlined, color: Color(0xFF033877), size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ĐIỀU PHỐI & PHỤ TRÁCH HỒ SƠ',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF033877)),
                    ),
                    Text(
                      'Người phụ trách hiện tại, lý do phân tuyến và thao tác tiếp nhận / chuyển tuyến',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              if (assignment != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: assignment.isAccepted ? const Color(0xFFECFDF5) : const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    assignment.isAccepted ? 'Đã tiếp nhận' : 'Chờ tiếp nhận',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: assignment.isAccepted ? const Color(0xFF059669) : const Color(0xFFD97706),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: assignment == null
                ? const Text(
                    'Hồ sơ này chưa có người phụ trách. Nhấn "Tiếp nhận" hoặc "Điều phối" để giao xử lý.',
                    style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            assignment.assigneeName,
                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                          ),
                          if (isAssignedToMe)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF033877),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'CỦA BẠN',
                                style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800),
                              ),
                            ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDBEAFE),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _portalRoleDisplay(assignment.assigneePortalRole, fallback: assignment.assigneeRole),
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF1D4ED8)),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _assignmentTypeLabel(assignment.assignmentType),
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                            ),
                          ),
                        ],
                      ),
                      if (assignment.routingReason.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Lý do: ${assignment.routingReason}',
                          style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
                        ),
                      ],
                      if (assignment.slaDeadline.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Hạn phản hồi (SLA): ${assignment.slaDeadline}',
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                        ),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (canAccept)
                ElevatedButton.icon(
                  onPressed: _busy ? null : _acceptCase,
                  icon: const Icon(Icons.task_alt_rounded, size: 17),
                  label: const Text('Tiếp nhận xử lý'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF059669),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _openEscalateDialog,
                icon: const Icon(Icons.trending_up_rounded, size: 17),
                label: const Text('Chuyển tuyến (Escalate)'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF9333EA),
                  side: const BorderSide(color: Color(0xFFD8B4FE)),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
              if (widget.canManageDispatch)
                OutlinedButton.icon(
                  onPressed: _busy ? null : _openReassignDialog,
                  icon: const Icon(Icons.swap_horiz_rounded, size: 17),
                  label: const Text('Điều phối / Phân công lại'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF033877),
                    side: const BorderSide(color: Color(0xFFBFDBFE)),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Khung nhắn tin hai chiều giữa Giảng viên / Tư vấn viên / CTSV và Học sinh.
class CaseChatPanel extends StatefulWidget {
  const CaseChatPanel({
    super.key,
    required this.caseId,
    required this.caseService,
    required this.isAnonymous,
  });

  final int caseId;
  final CaseService caseService;
  final bool isAnonymous;

  @override
  State<CaseChatPanel> createState() => _CaseChatPanelState();
}

class _CaseChatPanelState extends State<CaseChatPanel> {
  final TextEditingController _msgController = TextEditingController();
  CaseChatThread? _thread;
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadChat();
  }

  @override
  void didUpdateWidget(covariant CaseChatPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.caseId != widget.caseId) {
      _loadChat();
    }
  }

  @override
  void dispose() {
    _msgController.dispose();
    super.dispose();
  }

  Future<void> _loadChat() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final thread = await widget.caseService.fetchCaseChat(widget.caseId);
      if (!mounted) return;
      setState(() {
        _thread = thread;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _send() async {
    final text = _msgController.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final sent = await widget.caseService.sendCaseChatMessage(widget.caseId, text);
      if (!mounted) return;
      _msgController.clear();
      setState(() {
        final existing = _thread?.messages ?? const [];
        _thread = CaseChatThread(
          roomName: _thread?.roomName ?? '',
          counselorName: _thread?.counselorName ?? '',
          isClosed: _thread?.isClosed ?? false,
          messages: [...existing, sent],
        );
        _sending = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _sending = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final messages = _thread?.messages ?? const <CaseChatMessage>[];
    final isClosed = _thread?.isClosed ?? false;

    return Container(
      padding: const EdgeInsets.all(20),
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
              const Icon(Icons.forum_outlined, color: Color(0xFF033877), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TRAO ĐỔI VỚI NGƯỜI GỬI PHẢN ÁNH',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF033877)),
                    ),
                    Text(
                      widget.isAnonymous
                          ? 'Hồ sơ ẩn danh — danh tính học sinh được bảo mật tuyệt đối'
                          : 'Nhắn tin hỗ trợ hai chiều trực tiếp với học sinh/sinh viên',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _loading ? null : _loadChat,
                icon: const Icon(Icons.refresh_rounded, color: Color(0xFF033877)),
                tooltip: 'Tải tin nhắn mới',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 240,
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : (_error != null && messages.isEmpty)
                    ? Center(
                        child: Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12.5, color: Color(0xFFEF4444)),
                        ),
                      )
                    : messages.isEmpty
                        ? const Center(
                            child: Text(
                              'Chưa có tin nhắn nào. Cán bộ có thể gửi lời nhắn hỏi thăm hoặc hướng dẫn tại đây.',
                              style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                            ),
                          )
                        : ListView.separated(
                            itemCount: messages.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (ctx, idx) {
                              final m = messages[idx];
                              final isStaff = m.isStaff;
                              return Align(
                                alignment: isStaff ? Alignment.centerRight : Alignment.centerLeft,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 520),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: isStaff ? const Color(0xFF033877) : Colors.white,
                                      borderRadius: BorderRadius.circular(10),
                                      border: isStaff ? null : Border.all(color: const Color(0xFFCBD5E1)),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${m.senderName} (${_portalRoleDisplay(m.senderRole, fallback: m.senderRole == 'student' ? 'Học sinh' : 'Cán bộ')})',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: isStaff ? const Color(0xFFBFDBFE) : const Color(0xFF475569),
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          m.content,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: isStaff ? Colors.white : const Color(0xFF0F172A),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
          ),
          if (_error != null && messages.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 12)),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _msgController,
                  enabled: !isClosed && !_sending,
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    hintText: isClosed
                        ? 'Hồ sơ đã đóng, không thể gửi thêm tin nhắn'
                        : 'Nhập tin nhắn gửi cho học sinh...',
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                onPressed: (isClosed || _sending) ? null : _send,
                icon: _sending
                    ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.send_rounded, size: 16),
                label: const Text('Gửi'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF033877),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
