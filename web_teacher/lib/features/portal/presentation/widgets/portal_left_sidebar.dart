import 'package:flutter/material.dart';

import '../../../../core/localization/app_language.dart';
import '../../../../core/theme/portal_theme.dart';

class PortalSidebarItem {
  const PortalSidebarItem({
    required this.id,
    required this.label,
    required this.icon,
    this.badgeCount = 0,
    this.badgeColor,
  });

  final String id;
  final String label;
  final IconData icon;
  final int badgeCount;
  final Color? badgeColor;
}

/// Thanh điều hướng bên trái (Desktop cố định 260px, Mobile mở qua Drawer).
/// Luôn hiển thị nổi bật 2 nút hành động chính: SOS Khẩn cấp + Tạo tin báo.
class PortalLeftSidebar extends StatelessWidget {
  const PortalLeftSidebar({
    super.key,
    required this.selectedId,
    required this.items,
    required this.isLoggedIn,
    required this.onSelectItem,
    required this.onTapCreateReport,
    required this.onTapSos,
    required this.onTapLogin,
    this.isDrawer = false,
  });

  final String selectedId;
  final List<PortalSidebarItem> items;
  final bool isLoggedIn;
  final ValueChanged<String> onSelectItem;
  final VoidCallback onTapCreateReport;
  final VoidCallback onTapSos;
  final VoidCallback onTapLogin;
  final bool isDrawer;

  @override
  Widget build(BuildContext context) {
    final isVi = AppLanguage.instance.isVietnamese;

    return Container(
      width: isDrawer ? null : 260,
      decoration: BoxDecoration(
        color: Colors.white,
        border: isDrawer
            ? null
            : const Border(
                right: BorderSide(color: PortalColors.border),
              ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 18, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Nút SOS khẩn cấp nổi bật
                ElevatedButton.icon(
                  onPressed: () {
                    if (isDrawer) Navigator.pop(context);
                    onTapSos();
                  },
                  icon: const Icon(Icons.sos_rounded, size: 20),
                  label: Text(
                    isVi ? 'TIN BÁO SOS KHẨN CẤP' : 'EMERGENCY SOS BEACON',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: PortalColors.sosRed,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // Nút Tạo tin báo mới
                ElevatedButton.icon(
                  onPressed: () {
                    if (isDrawer) Navigator.pop(context);
                    onTapCreateReport();
                  },
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 19),
                  label: Text(
                    isVi ? 'Tạo tin báo mới' : 'Create New Report',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: PortalColors.navy,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1, color: PortalColors.divider),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                  child: Text(
                    isVi ? 'DANH MỤC ĐIỀU HƯỚNG' : 'NAVIGATION',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: PortalColors.textMuted,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                for (final item in items)
                  _SidebarTile(
                    item: item,
                    selected: selectedId == item.id,
                    onTap: () {
                      if (isDrawer) Navigator.pop(context);
                      onSelectItem(item.id);
                    },
                  ),
              ],
            ),
          ),

          // Hộp ghi chú ẩn danh / mời đăng nhập ở chân sidebar
          Padding(
            padding: const EdgeInsets.all(14),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: PortalColors.skyTint,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: PortalColors.skyBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.verified_user_rounded,
                        size: 16,
                        color: PortalColors.navy,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          isLoggedIn
                              ? (isVi ? 'Bảo mật hồ sơ 3 tuyến' : '3-Tier Privacy Active')
                              : (isVi ? 'Hỗ trợ không cần đăng nhập' : 'No Login Required for SOS'),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: PortalColors.navy,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isLoggedIn
                        ? (isVi
                            ? 'Báo cáo ẩn danh sẽ cấp mã ANON riêng để theo dõi tiến độ bảo mật.'
                            : 'Anonymous reports receive a private ANON code for secure tracking.')
                        : (isVi
                            ? 'Bạn có thể gửi SOS hoặc phản ánh ẩn danh ngay, hoặc đăng nhập để quản lý hồ sơ.'
                            : 'Send SOS or anonymous reports right away, or sign in to manage all your cases.'),
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: PortalColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  if (!isLoggedIn) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () {
                          if (isDrawer) Navigator.pop(context);
                          onTapLogin();
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: PortalColors.navy,
                          side: const BorderSide(color: PortalColors.primaryBlue),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          isVi ? 'Đăng nhập tài khoản' : 'Sign In',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final PortalSidebarItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: selected ? PortalColors.skyTint : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? PortalColors.skyBorder : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Icon(
                item.icon,
                size: 19,
                color: selected ? PortalColors.navy : PortalColors.textMuted,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  item.label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected ? PortalColors.navy : PortalColors.textPrimary,
                  ),
                ),
              ),
              if (item.badgeCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: (item.badgeColor ?? PortalColors.primaryBlue)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${item.badgeCount}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: item.badgeColor ?? PortalColors.primaryBlue,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
