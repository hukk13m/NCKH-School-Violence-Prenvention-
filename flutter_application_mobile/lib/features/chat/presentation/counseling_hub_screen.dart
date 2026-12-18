import 'package:flutter/material.dart';

import '../../dashboard/data/case_service.dart';
import 'counselor_chat_screen.dart';

/// Màn hình trung tâm tư vấn:
/// 1. Mở nhanh phiên tư vấn mới (chọn chủ đề + chế độ ẩn danh/công khai).
/// 2. Tiếp tục các phòng chat đang có hoặc nhập mã ẩn danh `ANON-XXXX`.
class CounselingHubScreen extends StatefulWidget {
  const CounselingHubScreen({
    super.key,
    this.userId = '',
    this.isTeacherOrCounselor = false,
  });

  final String userId;
  final bool isTeacherOrCounselor;

  @override
  State<CounselingHubScreen> createState() => _CounselingHubScreenState();
}

class _CounselingHubScreenState extends State<CounselingHubScreen> {
  static const List<String> _topics = [
    'Tâm lý / Lo âu',
    'Bị bắt nạt / Đe dọa',
    'Bắt nạt mạng',
    'Hỏi hướng dẫn xử lý',
  ];

  final CaseService _caseService = CaseService();
  final TextEditingController _firstMsgController = TextEditingController();
  final TextEditingController _anonCodeController = TextEditingController();

  String _selectedTopic = _topics.first;
  bool _isAnonymous = true;
  bool _starting = false;
  bool _loadingRooms = true;
  List<CounselorInfo> _counselors = [];
  int? _selectedCounselorId;
  List<ChatRoomModel> _rooms = [];

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void dispose() {
    _firstMsgController.dispose();
    _anonCodeController.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    setState(() => _loadingRooms = true);
    try {
      final results = await Future.wait([
        _caseService.fetchCounselors(),
        _caseService.fetchChatRooms(userId: widget.userId),
      ]);
      if (!mounted) return;
      final counselors = results[0] as List<CounselorInfo>;
      final rooms = results[1] as List<ChatRoomModel>;
      setState(() {
        _counselors = counselors;
        _selectedCounselorId =
            counselors.isNotEmpty ? counselors.first.id : null;
        _rooms = rooms;
        _loadingRooms = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingRooms = false);
    }
  }

  Future<void> _startSession() async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final res = await _caseService.startCounselingSession(
        topic: _selectedTopic,
        initialMessage: _firstMsgController.text.trim(),
        userId: widget.userId,
        isAnonymous: _isAnonymous,
        counselorId: _selectedCounselorId,
      );
      if (!mounted) return;
      _firstMsgController.clear();
      setState(() => _starting = false);

      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CounselorChatScreen(
            caseId: res.room.caseId,
            initialRoom: res.room,
            initialMessages: res.messages,
            userId: widget.userId,
            anonymousCode: res.room.anonymousCode,
            isTeacherOrCounselor: widget.isTeacherOrCounselor,
          ),
        ),
      );
      _loadInitial();
    } catch (e) {
      if (!mounted) return;
      setState(() => _starting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$e'.replaceFirst('Exception: ', '')),
          backgroundColor: const Color(0xFFCF3C3C),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openByAnonCode() async {
    final code = _anonCodeController.text.trim().toUpperCase();
    if (code.isEmpty) return;
    try {
      final res = await _caseService.fetchChatRooms(anonymousCode: code);
      if (!mounted) return;
      if (res.isEmpty) {
        // Thử tìm case ẩn danh qua trackAnonymousCase nếu chưa từng mở ChatRoom
        final tracked = await _caseService.trackAnonymousCase(code);
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => CounselorChatScreen(
              caseId: tracked.id,
              userId: widget.userId,
              anonymousCode: code,
              isTeacherOrCounselor: widget.isTeacherOrCounselor,
            ),
          ),
        );
        return;
      }
      final room = res.first;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CounselorChatScreen(
            caseId: room.caseId,
            initialRoom: room,
            userId: widget.userId,
            anonymousCode: code,
            isTeacherOrCounselor: widget.isTeacherOrCounselor,
          ),
        ),
      );
      _loadInitial();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$e'.replaceFirst('Exception: ', '')),
          backgroundColor: const Color(0xFFCF3C3C),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEAF3FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B3B7A),
        foregroundColor: Colors.white,
        title: const Text(
          'Nhắn với Tư vấn viên',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadInitial,
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            if (!widget.isTeacherOrCounselor) ...[
              _buildNewSessionCard(),
              const SizedBox(height: 14),
            ],
            _buildResumeAnonCard(),
            const SizedBox(height: 14),
            _buildRoomsSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildNewSessionCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDBE7FF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.support_agent_rounded, color: Color(0xFF0B6EDB)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Bắt đầu phiên tư vấn mới',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0A2F5D),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Chọn nhanh chủ đề để kết nối với tư vấn viên (không bắt buộc gửi đơn tố cáo trước).',
            style: TextStyle(fontSize: 12.5, color: Color(0xFF53709F)),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _topics.map((topic) {
              final selected = topic == _selectedTopic;
              return ChoiceChip(
                label: Text(
                  topic,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? Colors.white : const Color(0xFF0A2F5D),
                  ),
                ),
                selected: selected,
                selectedColor: const Color(0xFF0B6EDB),
                backgroundColor: const Color(0xFFF4F8FF),
                onSelected: (_) => setState(() => _selectedTopic = topic),
              );
            }).toList(),
          ),
          if (_counselors.isNotEmpty) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _selectedCounselorId,
              decoration: InputDecoration(
                labelText: 'Tư vấn viên tiếp nhận',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              items: _counselors
                  .map(
                    (c) => DropdownMenuItem<int>(
                      value: c.id,
                      child: Text('${c.fullName} (${c.role})'),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _selectedCounselorId = v),
            ),
          ],
          const SizedBox(height: 10),
          Material(
            color: const Color(0xFFF7FAFF),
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
              value: _isAnonymous,
              onChanged: (v) => setState(() => _isAnonymous = v),
              secondary: Icon(
                Icons.visibility_off_rounded,
                color: _isAnonymous
                    ? const Color(0xFF0B6EDB)
                    : const Color(0xFF8AA5C7),
              ),
              title: const Text(
                'Nhắn ẩn danh',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0A2F5D),
                ),
              ),
              subtitle: const Text(
                'Ẩn tên của bạn và cấp mã ANON- để quay lại trò chuyện',
                style: TextStyle(fontSize: 11.5, color: Color(0xFF53709F)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _firstMsgController,
            maxLines: 3,
            minLines: 2,
            decoration: InputDecoration(
              hintText: 'Lời nhắn mở đầu (tuỳ chọn)...',
              hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF8AA5C7)),
              filled: true,
              fillColor: const Color(0xFFF7FAFF),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE3ECFF)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _starting ? null : _startSession,
              icon: const Icon(Icons.chat_rounded, size: 18),
              label: Text(
                _starting ? 'Đang mở phòng chat...' : 'Bắt đầu trò chuyện',
                style: const TextStyle(fontWeight: FontWeight.w700),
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
        ],
      ),
    );
  }

  Widget _buildResumeAnonCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDBE7FF)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _anonCodeController,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Quay lại phòng ẩn danh (nhập mã ANON-...)',
                hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF8AA5C7)),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: _openByAnonCode,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0B3B7A),
              foregroundColor: Colors.white,
            ),
            child: const Text('Mở chat'),
          ),
        ],
      ),
    );
  }

  Widget _buildRoomsSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDBE7FF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Các cuộc trò chuyện của bạn',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0A2F5D),
            ),
          ),
          const SizedBox(height: 10),
          if (_loadingRooms)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_rooms.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Chưa có cuộc trò chuyện nào. Hãy mở phiên tư vấn mới hoặc dùng mã ẩn danh ở trên.',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF53709F)),
              ),
            )
          else
            ..._rooms.map(
              (room) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFF0B6EDB).withValues(alpha: 0.12),
                  child: Icon(
                    room.isAnonymous
                        ? Icons.visibility_off_rounded
                        : Icons.chat_bubble_rounded,
                    color: const Color(0xFF0B6EDB),
                    size: 19,
                  ),
                ),
                title: Text(
                  room.roomName,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0A2F5D),
                  ),
                ),
                subtitle: Text(
                  room.lastMessage.isNotEmpty
                      ? room.lastMessage
                      : '${room.counselorName} · ${room.caseStatus}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Color(0xFF53709F)),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CounselorChatScreen(
                        caseId: room.caseId,
                        initialRoom: room,
                        userId: widget.userId,
                        anonymousCode: room.anonymousCode,
                        isTeacherOrCounselor: widget.isTeacherOrCounselor,
                      ),
                    ),
                  );
                  _loadInitial();
                },
              ),
            ),
        ],
      ),
    );
  }
}
