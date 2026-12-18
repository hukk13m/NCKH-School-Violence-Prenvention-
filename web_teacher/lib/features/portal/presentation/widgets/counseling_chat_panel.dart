import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/localization/app_language.dart';
import '../../../../core/network/api_session.dart';
import '../../../../core/theme/portal_theme.dart';
import '../../../dashboard/data/case_service.dart';

/// Mở hộp thoại Trung tâm Tư vấn & Chat 1-1 (dùng được cả khi chưa đăng nhập với chế độ ẩn danh / mã ANON).
Future<void> showCounselingHubDialog(
  BuildContext context, {
  int? initialCaseId,
  String? initialAnonCode,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960, maxHeight: 700),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Column(
            children: [
              Container(
                color: PortalColors.navy,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: Row(
                  children: [
                    const Icon(Icons.support_agent_rounded, color: Colors.white),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        AppLanguage.instance.isVietnamese
                            ? 'TRUNG TÂM TƯ VẤN TÂM LÝ & HỖ TRỢ 1-1'
                            : '1-ON-1 COUNSELING & SUPPORT HUB',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: CounselingChatPanel(
                  initialCaseId: initialCaseId,
                  initialAnonCode: initialAnonCode,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Bảng Trung tâm Tư vấn Tâm lý & Chat 1-1 thật với API `/api/communications/...`
/// (hỗ trợ chọn Chuyên viên, mở phiên mới ẩn danh/công khai, khôi phục phòng bằng mã ANON, và nhắn tin 2 chiều).
class CounselingChatPanel extends StatefulWidget {
  const CounselingChatPanel({
    super.key,
    this.initialCaseId,
    this.initialAnonCode,
  });

  final int? initialCaseId;
  final String? initialAnonCode;

  @override
  State<CounselingChatPanel> createState() => _CounselingChatPanelState();
}

class _CounselingChatPanelState extends State<CounselingChatPanel> {
  static const List<String> _topics = [
    'Tâm lý / Lo âu',
    'Bị bắt nạt / Đe dọa',
    'Bắt nạt mạng',
    'Hỏi hướng dẫn xử lý',
  ];

  final CaseService _caseService = CaseService();
  final TextEditingController _firstMsgCtrl = TextEditingController();
  final TextEditingController _anonCodeCtrl = TextEditingController();
  final TextEditingController _chatInputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  List<CounselorInfo> _counselors = [];
  int? _selectedCounselorId;
  String _selectedTopic = _topics.first;
  bool _isAnonymous = true;

  List<ChatRoomModel> _rooms = [];
  bool _loadingRooms = true;
  bool _starting = false;

  int? _activeCaseId;
  String _activeAnonCode = '';
  CaseChatThread? _thread;
  bool _loadingMessages = false;
  bool _sending = false;
  String? _chatError;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _isAnonymous = !ApiSession.instance.isLoggedIn;
    if ((widget.initialAnonCode ?? '').trim().isNotEmpty) {
      _anonCodeCtrl.text = widget.initialAnonCode!.trim().toUpperCase();
      _activeAnonCode = _anonCodeCtrl.text;
    }
    if (widget.initialCaseId != null) {
      _activeCaseId = widget.initialCaseId;
    }
    _loadInitial();
    _pollTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (_activeCaseId != null && mounted) {
        _loadThread(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _firstMsgCtrl.dispose();
    _anonCodeCtrl.dispose();
    _chatInputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    setState(() => _loadingRooms = true);
    try {
      final results = await Future.wait([
        _caseService.fetchCounselors(),
        _caseService.fetchChatRooms(
          anonymousCode: _activeAnonCode.isNotEmpty ? _activeAnonCode : null,
        ),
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
        if (_activeCaseId == null && rooms.isNotEmpty) {
          _activeCaseId = rooms.first.caseId;
          if (rooms.first.anonymousCode.isNotEmpty) {
            _activeAnonCode = rooms.first.anonymousCode;
          }
        }
      });
      if (_activeCaseId != null) {
        await _loadThread();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingRooms = false);
    }
  }

  Future<void> _loadThread({bool silent = false}) async {
    final caseId = _activeCaseId;
    if (caseId == null) return;
    if (!silent) {
      setState(() {
        _loadingMessages = true;
        _chatError = null;
      });
    }
    try {
      final thread = await _caseService.fetchCaseChat(
        caseId,
        anonymousCode: _activeAnonCode.isNotEmpty ? _activeAnonCode : null,
      );
      if (!mounted) return;
      setState(() {
        _thread = thread;
        _loadingMessages = false;
        _chatError = null;
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted || silent) return;
      setState(() {
        _loadingMessages = false;
        _chatError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _startSession() async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final res = await _caseService.startCounselingSession(
        topic: _selectedTopic,
        initialMessage: _firstMsgCtrl.text.trim(),
        isAnonymous: !ApiSession.instance.isLoggedIn ? true : _isAnonymous,
        counselorId: _selectedCounselorId,
      );
      if (!mounted) return;
      _firstMsgCtrl.clear();
      setState(() {
        _starting = false;
        _activeCaseId = res.room.caseId;
        _activeAnonCode = res.room.anonymousCode;
        _thread = CaseChatThread(
          roomName: res.room.roomName,
          counselorName: res.room.counselorName,
          isClosed: res.room.isClosed,
          messages: res.messages,
        );
        _rooms = [res.room, ..._rooms.where((r) => r.caseId != res.room.caseId)];
      });
      if (res.room.anonymousCode.isNotEmpty) {
        _anonCodeCtrl.text = res.room.anonymousCode;
      }
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() => _starting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: PortalColors.sosRed,
        ),
      );
    }
  }

  Future<void> _openByAnonCode() async {
    final code = _anonCodeCtrl.text.trim().toUpperCase();
    if (code.isEmpty) return;
    setState(() {
      _activeAnonCode = code;
      _loadingRooms = true;
    });
    final rooms = await _caseService.fetchChatRooms(anonymousCode: code);
    if (!mounted) return;
    if (rooms.isEmpty) {
      try {
        final tracked = await _caseService.trackAnonymousCase(code);
        if (!mounted) return;
        setState(() {
          _loadingRooms = false;
          _activeCaseId = tracked.id;
        });
        await _loadThread();
      } catch (e) {
        if (!mounted) return;
        setState(() => _loadingRooms = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: PortalColors.sosRed,
          ),
        );
      }
      return;
    }
    setState(() {
      _loadingRooms = false;
      _rooms = rooms;
      _activeCaseId = rooms.first.caseId;
    });
    await _loadThread();
  }

  Future<void> _sendMessage() async {
    final caseId = _activeCaseId;
    final text = _chatInputCtrl.text.trim();
    if (caseId == null || text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final msg = await _caseService.sendCaseChatMessage(
        caseId,
        text,
        anonymousCode: _activeAnonCode.isNotEmpty ? _activeAnonCode : null,
      );
      if (!mounted) return;
      _chatInputCtrl.clear();
      setState(() {
        _sending = false;
        final currentMsgs = _thread?.messages ?? const <CaseChatMessage>[];
        _thread = CaseChatThread(
          roomName: _thread?.roomName ?? 'Hỗ trợ #$caseId',
          counselorName: _thread?.counselorName ?? '',
          isClosed: _thread?.isClosed ?? false,
          messages: [...currentMsgs, msg],
        );
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: PortalColors.sosRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVi = AppLanguage.instance.isVietnamese;
    final isNarrow = MediaQuery.of(context).size.width < 820;

    final leftColumn = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: PortalColors.canvas,
        border: isNarrow
            ? const Border(bottom: BorderSide(color: PortalColors.border))
            : const Border(right: BorderSide(color: PortalColors.border)),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isVi ? 'MỞ PHIÊN TƯ VẤN MỚI' : 'START NEW COUNSELING',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: PortalColors.navy,
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _selectedTopic,
              isExpanded: true,
              items: _topics
                  .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedTopic = v);
              },
              decoration: InputDecoration(
                labelText: isVi ? 'Chủ đề cần hỗ trợ' : 'Topic',
              ),
            ),
            if (_counselors.isNotEmpty) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                initialValue: _selectedCounselorId,
                isExpanded: true,
                items: _counselors
                    .map(
                      (c) => DropdownMenuItem(
                        value: c.id,
                        child: Text(
                          '${c.fullName} (${c.role})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _selectedCounselorId = v),
                decoration: InputDecoration(
                  labelText: isVi ? 'Chuyên viên phụ trách' : 'Counselor',
                ),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _firstMsgCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: isVi
                    ? 'Lời nhắn đầu tiên cho Chuyên viên...'
                    : 'Opening message...',
              ),
            ),
            if (ApiSession.instance.isLoggedIn)
              CheckboxListTile(
                value: _isAnonymous,
                onChanged: (v) => setState(() => _isAnonymous = v ?? true),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  isVi ? 'Ẩn danh (cấp mã ANON)' : 'Anonymous (ANON code)',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  isVi
                      ? 'Đang ở chế độ khách: phiên sẽ mở ẩn danh và cấp mã ANON riêng.'
                      : 'Guest mode: opens anonymously with a private ANON code.',
                  style: const TextStyle(fontSize: 11.5, color: PortalColors.textMuted),
                ),
              ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: _starting ? null : _startSession,
              icon: _starting
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.add_comment_rounded, size: 17),
              label: Text(isVi ? 'Bắt đầu tư vấn' : 'Start Session'),
            ),

            const Divider(height: 24, color: PortalColors.border),
            Text(
              isVi ? 'MỞ BẰNG MÃ ẨN DANH ANON' : 'OPEN BY ANON CODE',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: PortalColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _anonCodeCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(hintText: 'ANON-XXXX'),
                  ),
                ),
                const SizedBox(width: 6),
                ElevatedButton(
                  onPressed: _openByAnonCode,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                  ),
                  child: Text(isVi ? 'Mở' : 'Open'),
                ),
              ],
            ),

            const Divider(height: 24, color: PortalColors.border),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isVi ? 'PHÒNG TRAO ĐỔI (${_rooms.length})' : 'ROOMS (${_rooms.length})',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: PortalColors.textSecondary,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  onPressed: _loadInitial,
                ),
              ],
            ),
            if (_loadingRooms)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else if (_rooms.isEmpty)
              Text(
                isVi ? 'Chưa có phòng chat nào.' : 'No chat rooms yet.',
                style: const TextStyle(fontSize: 12.5, color: PortalColors.textMuted),
              )
            else
              for (final r in _rooms)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        _activeCaseId = r.caseId;
                        if (r.anonymousCode.isNotEmpty) {
                          _activeAnonCode = r.anonymousCode;
                        }
                      });
                      _loadThread();
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _activeCaseId == r.caseId
                            ? PortalColors.skyTint
                            : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _activeCaseId == r.caseId
                              ? PortalColors.primaryBlue
                              : PortalColors.border,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.roomName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: PortalColors.navy,
                            ),
                          ),
                          if (r.counselorName.isNotEmpty)
                            Text(
                              r.counselorName,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: PortalColors.textMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );

    final rightChat = Container(
      color: Colors.white,
      child: _activeCaseId == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  isVi
                      ? 'Chọn một phòng trao đổi hoặc bấm "Bắt đầu tư vấn" ở cột bên trái để nhắn tin 1-1 với Chuyên viên.'
                      : 'Select a room or start a new counseling session on the left.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: PortalColors.textMuted, fontSize: 13.5),
                ),
              ),
            )
          : Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: const BoxDecoration(
                    color: PortalColors.skyTint,
                    border: Border(bottom: BorderSide(color: PortalColors.skyBorder)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.lock_outline_rounded, size: 18, color: PortalColors.navy),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _thread?.roomName.isNotEmpty == true
                                  ? _thread!.roomName
                                  : 'Phòng hỗ trợ #$_activeCaseId',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: PortalColors.navy,
                              ),
                            ),
                            if ((_thread?.counselorName ?? '').isNotEmpty)
                              Text(
                                '${isVi ? 'Phụ trách' : 'Counselor'}: ${_thread!.counselorName}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: PortalColors.textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (_activeAnonCode.isNotEmpty)
                        InkWell(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: _activeAnonCode));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Đã sao chép $_activeAnonCode')),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: PortalColors.primaryBlue),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _activeAnonCode,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: PortalColors.navy,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(Icons.copy_rounded, size: 13, color: PortalColors.navy),
                              ],
                            ),
                          ),
                        ),
                      IconButton(
                        tooltip: isVi ? 'Tải lại tin nhắn' : 'Reload messages',
                        onPressed: _loadThread,
                        icon: const Icon(Icons.refresh_rounded, color: PortalColors.navy),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _loadingMessages
                      ? const Center(child: CircularProgressIndicator())
                      : _chatError != null
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Text(
                                  _chatError!,
                                  style: const TextStyle(color: PortalColors.sosRed),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            )
                          : (_thread?.messages.isEmpty ?? true)
                              ? Center(
                                  child: Text(
                                    isVi
                                        ? 'Chưa có tin nhắn. Hãy gửi lời nhắn đầu tiên!'
                                        : 'No messages yet. Say hello!',
                                    style: const TextStyle(color: PortalColors.textMuted),
                                  ),
                                )
                              : ListView.builder(
                                  controller: _scrollCtrl,
                                  padding: const EdgeInsets.all(16),
                                  itemCount: _thread!.messages.length,
                                  itemBuilder: (_, idx) {
                                    final m = _thread!.messages[idx];
                                    final isStudent = m.senderRole == 'student';
                                    return Align(
                                      alignment: isStudent
                                          ? Alignment.centerRight
                                          : Alignment.centerLeft,
                                      child: Container(
                                        margin: const EdgeInsets.only(bottom: 10),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 10,
                                        ),
                                        constraints: const BoxConstraints(maxWidth: 440),
                                        decoration: BoxDecoration(
                                          color: isStudent
                                              ? PortalColors.navy
                                              : PortalColors.canvas,
                                          borderRadius: BorderRadius.circular(12),
                                          border: isStudent
                                              ? null
                                              : Border.all(color: PortalColors.border),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              m.senderName,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: isStudent
                                                    ? Colors.white70
                                                    : PortalColors.navy,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              m.content,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                color: isStudent
                                                    ? Colors.white
                                                    : PortalColors.textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: PortalColors.border)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _chatInputCtrl,
                          enabled: !(_thread?.isClosed ?? false),
                          onSubmitted: (_) => _sendMessage(),
                          decoration: InputDecoration(
                            hintText: (_thread?.isClosed ?? false)
                                ? (isVi ? 'Phòng chat đã đóng' : 'Room closed')
                                : (isVi ? 'Nhập tin nhắn tư vấn...' : 'Type a message...'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed:
                            (_sending || (_thread?.isClosed ?? false)) ? null : _sendMessage,
                        icon: _sending
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded, size: 17),
                        label: Text(isVi ? 'Gửi' : 'Send'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );

    if (isNarrow) {
      return SizedBox(
        height: 760,
        child: Column(
          children: [
            SizedBox(height: 310, child: leftColumn),
            Expanded(child: rightChat),
          ],
        ),
      );
    }

    return SizedBox(
      height: 580,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: 310, child: leftColumn),
          Expanded(child: rightChat),
        ],
      ),
    );
  }
}
