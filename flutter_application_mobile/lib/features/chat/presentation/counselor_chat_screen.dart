import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../dashboard/data/case_service.dart';

/// Màn hình nhắn tin 1-1 với Tư vấn viên / Cán bộ phụ trách theo từng hồ sơ hoặc
/// phiên tư vấn trực tiếp.
class CounselorChatScreen extends StatefulWidget {
  const CounselorChatScreen({
    super.key,
    required this.caseId,
    this.initialRoom,
    this.initialMessages = const [],
    this.userId = '',
    this.anonymousCode,
    this.isTeacherOrCounselor = false,
  });

  final int caseId;
  final ChatRoomModel? initialRoom;
  final List<ChatMessageModel> initialMessages;
  final String userId;
  final String? anonymousCode;
  final bool isTeacherOrCounselor;

  @override
  State<CounselorChatScreen> createState() => _CounselorChatScreenState();
}

class _CounselorChatScreenState extends State<CounselorChatScreen> {
  final CaseService _caseService = CaseService();
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  ChatRoomModel? _room;
  List<ChatMessageModel> _messages = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _room = widget.initialRoom;
    _messages = List<ChatMessageModel>.from(widget.initialMessages);
    _loading = widget.initialRoom == null;
    _loadMessages(scrollToBottom: true);
    _pollTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _loadMessages(silent: true),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadMessages({
    bool silent = false,
    bool scrollToBottom = false,
  }) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await _caseService.fetchChatMessages(
        caseId: widget.caseId,
        userId: widget.userId,
        anonymousCode: widget.anonymousCode,
      );
      if (!mounted) return;
      final hadMore = res.messages.length > _messages.length;
      setState(() {
        _room = res.room;
        _messages = res.messages;
        _loading = false;
        _error = null;
      });
      if (scrollToBottom || hadMore) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollDown());
      }
    } catch (e) {
      if (!mounted || silent) return;
      setState(() {
        _loading = false;
        _error = '$e'.replaceFirst('Exception: ', '');
      });
    }
  }

  void _scrollDown() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  Future<void> _send() async {
    final text = _msgController.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final res = await _caseService.sendChatMessage(
        caseId: widget.caseId,
        content: text,
        senderId: widget.userId,
        anonymousCode: widget.anonymousCode,
      );
      if (!mounted) return;
      _msgController.clear();
      setState(() {
        _room = res.room;
        _messages = [..._messages, res.message];
        _sending = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollDown());
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$e'.replaceFirst('Exception: ', '')),
          backgroundColor: const Color(0xFFCF3C3C),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  bool _isMine(ChatMessageModel msg) {
    if (widget.isTeacherOrCounselor) {
      return msg.isStaff;
    }
    return !msg.isStaff;
  }

  String _formatTime(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final room = _room;
    final anonCode = widget.anonymousCode ?? room?.anonymousCode;
    final isClosed = room?.isClosed ?? false;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F7FE),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B3B7A),
        foregroundColor: Colors.white,
        elevation: 1,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              room?.counselorName ?? 'Tổ Tư vấn Tâm lý UEL',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              'Phiên #${widget.caseId} · ${room?.topic ?? 'Hỗ trợ'}',
              style: const TextStyle(fontSize: 11.5, color: Color(0xFFD5E6FF)),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          if (anonCode != null && anonCode.isNotEmpty)
            IconButton(
              tooltip: 'Sao chép mã $anonCode',
              icon: const Icon(Icons.copy_rounded, size: 19),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: anonCode));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Đã sao chép mã ẩn danh $anonCode'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
            ),
          IconButton(
            tooltip: 'Làm mới',
            icon: const Icon(Icons.refresh_rounded, size: 20),
            onPressed: () => _loadMessages(),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            color: const Color(0xFFE5F0FF),
            child: Row(
              children: [
                Icon(
                  (room?.isAnonymous ?? false) || (anonCode != null)
                      ? Icons.visibility_off_rounded
                      : Icons.verified_user_rounded,
                  size: 16,
                  color: const Color(0xFF0B6EDB),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    (anonCode != null && anonCode.isNotEmpty)
                        ? 'Đang trò chuyện ẩn danh (Mã: $anonCode). Nội dung được bảo mật.'
                        : 'Cuộc trò chuyện trực tiếp với tư vấn viên nhà trường.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF0A2F5D),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.lock_outline_rounded,
                            size: 40,
                            color: Color(0xFFCF3C3C),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFF0A2F5D),
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: () => _loadMessages(),
                            child: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    ),
                  )
                : _messages.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Hãy chia sẻ điều bạn đang gặp phải. Tư vấn viên sẽ lắng nghe và phản hồi sớm nhất.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF53709F), fontSize: 13.5),
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                    itemCount: _messages.length,
                    itemBuilder: (ctx, index) {
                      final msg = _messages[index];
                      final mine = _isMine(msg);
                      return Align(
                        alignment:
                            mine ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width * 0.78,
                          ),
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: mine ? const Color(0xFF0B6EDB) : Colors.white,
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(16),
                              topRight: const Radius.circular(16),
                              bottomLeft: Radius.circular(mine ? 16 : 4),
                              bottomRight: Radius.circular(mine ? 4 : 16),
                            ),
                            border: mine
                                ? null
                                : Border.all(color: const Color(0xFFDCE7FB)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!mine)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 3),
                                  child: Text(
                                    msg.senderName,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0B6EDB),
                                    ),
                                  ),
                                ),
                              Text(
                                msg.content,
                                style: TextStyle(
                                  fontSize: 14,
                                  height: 1.4,
                                  color: mine
                                      ? Colors.white
                                      : const Color(0xFF0A2F5D),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _formatTime(msg.createdAt),
                                style: TextStyle(
                                  fontSize: 10,
                                  color: mine
                                      ? Colors.white70
                                      : const Color(0xFF8AA5C7),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: isClosed
                ? Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    color: const Color(0xFFFFF4E5),
                    child: const Text(
                      'Phiên tư vấn đã kết thúc. Vui lòng mở phiên mới nếu bạn cần hỗ trợ thêm.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFF9A3412),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                : Container(
                    padding: const EdgeInsets.fromLTRB(12, 8, 10, 10),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(
                        top: BorderSide(color: Color(0xFFE3ECFF)),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _msgController,
                            minLines: 1,
                            maxLines: 4,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            decoration: InputDecoration(
                              hintText: 'Nhập tin nhắn cho tư vấn viên...',
                              hintStyle: const TextStyle(
                                fontSize: 13.5,
                                color: Color(0xFF8AA5C7),
                              ),
                              filled: true,
                              fillColor: const Color(0xFFF5F9FF),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(22),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        CircleAvatar(
                          backgroundColor: const Color(0xFF0B6EDB),
                          child: IconButton(
                            onPressed: _sending ? null : _send,
                            icon: _sending
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.send_rounded,
                                    color: Colors.white,
                                    size: 19,
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
