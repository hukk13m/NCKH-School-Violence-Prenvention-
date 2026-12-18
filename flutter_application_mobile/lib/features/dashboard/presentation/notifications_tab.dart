import 'package:flutter/material.dart';

import '../../../core/i18n/app_strings.dart';
import '../../../core/i18n/language_controller.dart';
import '../data/case_service.dart';

/// Màn hình Thông báo toàn màn hình cho tab Footer "Thông báo", giữ nguyên
/// nguồn dữ liệu API hiện tại (`/api/communications/notifications/`) và
/// bổ sung phân nhóm theo mẫu SOS An ninh trật tự.
class NotificationsTab extends StatefulWidget {
  const NotificationsTab({
    super.key,
    required this.notifications,
    required this.unreadCount,
    required this.onRefresh,
    required this.onTapNotification,
    required this.onMarkAllRead,
  });

  final List<NotificationModel> notifications;
  final int unreadCount;
  final Future<void> Function() onRefresh;
  final Future<void> Function(NotificationModel notification) onTapNotification;
  final Future<void> Function() onMarkAllRead;

  @override
  State<NotificationsTab> createState() => _NotificationsTabState();
}

enum _NotifFilter { all, alert, report, system }

class _NotificationsTabState extends State<NotificationsTab> {
  _NotifFilter _filter = _NotifFilter.all;

  List<NotificationModel> get _filtered {
    switch (_filter) {
      case _NotifFilter.all:
        return widget.notifications;
      case _NotifFilter.alert:
        return widget.notifications
            .where(
              (n) =>
                  n.type.contains('urgent') ||
                  n.type.contains('sos') ||
                  n.type.contains('high'),
            )
            .toList();
      case _NotifFilter.report:
        return widget.notifications
            .where(
              (n) =>
                  n.type.contains('status') ||
                  n.type.contains('case') ||
                  n.type.contains('chat') ||
                  n.caseId != null,
            )
            .toList();
      case _NotifFilter.system:
        return widget.notifications
            .where(
              (n) =>
                  !n.type.contains('urgent') &&
                  !n.type.contains('sos') &&
                  !n.type.contains('high') &&
                  !n.type.contains('status') &&
                  !n.type.contains('case') &&
                  n.caseId == null,
            )
            .toList();
    }
  }

  IconData _iconFor(String type) {
    if (type.contains('urgent') || type.contains('sos')) {
      return Icons.warning_amber_rounded;
    }
    if (type.contains('high')) return Icons.priority_high_rounded;
    if (type.contains('status')) return Icons.check_circle_rounded;
    return Icons.notifications_rounded;
  }

  Color _colorFor(String type) {
    if (type.contains('urgent') || type.contains('sos')) {
      return const Color(0xFFCF3C3C);
    }
    if (type.contains('high')) return const Color(0xFFD97706);
    if (type.contains('status')) return const Color(0xFF1AA06A);
    return const Color(0xFF0B6EDB);
  }

  String _titleFor(String type, bool isEn) {
    if (type.contains('urgent') || type.contains('sos')) {
      return isEn ? 'Emergency Alert' : 'Cảnh báo khẩn cấp';
    }
    if (type.contains('status') || type.contains('case')) {
      return isEn ? 'Report Progress' : 'Xử lý tin báo';
    }
    if (type.contains('chat')) {
      return isEn ? 'Counselor Message' : 'Tin nhắn tư vấn';
    }
    return isEn ? 'System Notice' : 'Thông báo hệ thống';
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppDashboardStrings(LanguageController.instance.locale);
    final isEn = strings.isEn;
    final items = _filtered;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        surfaceTintColor: Colors.white,
        centerTitle: true,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          strings.notificationsTooltip,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 17,
            color: Color(0xFF0F172A),
          ),
        ),
        actions: [
          if (widget.unreadCount > 0)
            TextButton.icon(
              onPressed: widget.onMarkAllRead,
              icon: const Icon(
                Icons.done_all_rounded,
                color: Color(0xFF1565C0),
                size: 18,
              ),
              label: Text(
                isEn ? 'Read all' : 'Đọc tất cả',
                style: const TextStyle(
                  color: Color(0xFF1565C0),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          IconButton(
            tooltip: strings.refreshTooltip,
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFF0B3B78)),
            onPressed: widget.onRefresh,
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: Color(0xFFE2E8F0)),
        ),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                _FilterTabChip(
                  label: isEn ? 'All' : 'Tất cả',
                  selected: _filter == _NotifFilter.all,
                  onTap: () => setState(() => _filter = _NotifFilter.all),
                ),
                _FilterTabChip(
                  label: isEn ? 'Alerts' : 'Cảnh báo',
                  selected: _filter == _NotifFilter.alert,
                  onTap: () => setState(() => _filter = _NotifFilter.alert),
                ),
                _FilterTabChip(
                  label: isEn ? 'Reports' : 'Tin báo',
                  selected: _filter == _NotifFilter.report,
                  onTap: () => setState(() => _filter = _NotifFilter.report),
                ),
                _FilterTabChip(
                  label: isEn ? 'System' : 'Hệ thống',
                  selected: _filter == _NotifFilter.system,
                  onTap: () => setState(() => _filter = _NotifFilter.system),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE3ECFF)),
          Expanded(
            child: RefreshIndicator(
              onRefresh: widget.onRefresh,
              child: items.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 90),
                        Icon(
                          Icons.notifications_none_rounded,
                          size: 56,
                          color: const Color(0xFF0B6EDB).withValues(alpha: 0.35),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          strings.notificationsEmpty,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFF53709F),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.only(bottom: 24),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const Divider(
                        height: 1,
                        color: Color(0xFFE6EEFA),
                      ),
                      itemBuilder: (ctx, idx) {
                        final n = items[idx];
                        final color = _colorFor(n.type);
                        final dateStr = n.createdAt.split('T').first;
                        return InkWell(
                          onTap: () => widget.onTapNotification(n),
                          child: Container(
                            color: n.isRead
                                ? Colors.white
                                : const Color(0xFFEAF3FF),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    _iconFor(n.type),
                                    color: color,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              _titleFor(n.type, isEn),
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: n.isRead
                                                    ? FontWeight.w600
                                                    : FontWeight.w800,
                                                color: const Color(0xFF0A2F5D),
                                              ),
                                            ),
                                          ),
                                          if (!n.isRead)
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: const BoxDecoration(
                                                color: Color(0xFF0B6EDB),
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        n.content,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: const Color(0xFF334E7B),
                                          fontWeight: n.isRead
                                              ? FontWeight.w400
                                              : FontWeight.w500,
                                          height: 1.4,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        dateStr,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: Color(0xFF8AA5C7),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterTabChip extends StatelessWidget {
  const _FilterTabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected
                    ? const Color(0xFF0B6EDB)
                    : Colors.transparent,
                width: 2.5,
              ),
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected
                  ? const Color(0xFF0B6EDB)
                  : const Color(0xFF718CB0),
            ),
          ),
        ),
      ),
    );
  }
}
