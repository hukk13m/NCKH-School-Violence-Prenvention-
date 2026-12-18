import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/localization/app_language.dart';
import '../../../../core/theme/portal_theme.dart';

/// Header 2 tầng theo đúng chuẩn Cổng 1022 TP.HCM (cổng 3000) cho SVPS UEL:
/// - Tầng 1 (banner xanh navy #032068 + ảnh nền sóng, cao 144px desktop): Logo UEL + tiêu đề in hoa 2 dòng; nút đổi VI/EN, chuông thông báo, Đăng ký, Đăng nhập (hoặc Tài khoản).
/// - Tầng 2 (thanh điều hướng #F4F7FB, cao 49px, border #E5EBF3): Trang chủ · Giới thiệu · Gửi tin báo · Xem các báo cáo cũ.
class PortalHeader extends StatelessWidget {
  const PortalHeader({
    super.key,
    required this.isLoggedIn,
    required this.userFullName,
    required this.userRoleLabel,
    required this.unreadNotifications,
    required this.onTapHome,
    required this.onTapAbout,
    required this.onTapReport,
    required this.onTapOldReports,
    required this.onTapNotifications,
    required this.onTapLogin,
    required this.onTapRegister,
    required this.onTapAccount,
    required this.onTapLogout,
    this.onTapCounseling,
    this.onTapSafeZones,
    this.onTapHandbook,
    this.onTapSos,
    this.onTapMenuDrawer,
    this.activeNav = 'home',
  });

  final bool isLoggedIn;
  final String userFullName;
  final String userRoleLabel;
  final int unreadNotifications;
  final VoidCallback onTapHome;
  final VoidCallback onTapAbout;
  final VoidCallback onTapReport;
  final VoidCallback onTapOldReports;
  final VoidCallback onTapNotifications;
  final VoidCallback onTapLogin;
  final VoidCallback onTapRegister;
  final VoidCallback onTapAccount;
  final VoidCallback onTapLogout;
  final VoidCallback? onTapCounseling;
  final VoidCallback? onTapSafeZones;
  final VoidCallback? onTapHandbook;
  final VoidCallback? onTapSos;
  final VoidCallback? onTapMenuDrawer;
  final String activeNav;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isCompact = width < 1024;
    final isMobile = width < 720;
    final isVi = AppLanguage.instance.isVietnamese;

    final horizontalPadding = width >= 1280
        ? 64.0
        : width >= 768
            ? 36.0
            : 16.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Tầng 1: Top Banner (#032068 + header-banner-bg.png, cao 144px desktop)
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            color: PortalColors.navyDark,
            image: DecorationImage(
              image: AssetImage('assets/images/portal/header-banner-bg.png'),
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
            ),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: isMobile ? 14 : 0,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 1400,
                minHeight: isMobile ? 0 : 144,
              ),
              child: isMobile
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (isCompact && onTapMenuDrawer != null) ...[
                              IconButton(
                                tooltip: isVi ? 'Mở menu' : 'Open menu',
                                onPressed: onTapMenuDrawer,
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: const Color(0xFF374151),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                                icon: const Icon(Icons.menu_rounded, size: 22),
                              ),
                              const SizedBox(width: 10),
                            ],
                            Expanded(
                              child: _BrandTitleBlock(
                                isVi: isVi,
                                isMobile: true,
                                onTap: onTapHome,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _RightActionBar(
                          isVi: isVi,
                          isMobile: true,
                          isLoggedIn: isLoggedIn,
                          userFullName: userFullName,
                          userRoleLabel: userRoleLabel,
                          unreadNotifications: unreadNotifications,
                          onTapNotifications: onTapNotifications,
                          onTapLogin: onTapLogin,
                          onTapRegister: onTapRegister,
                          onTapAccount: onTapAccount,
                          onTapLogout: onTapLogout,
                        ),
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (isCompact && onTapMenuDrawer != null) ...[
                          IconButton(
                            tooltip: isVi ? 'Mở menu' : 'Open menu',
                            onPressed: onTapMenuDrawer,
                            icon: const Icon(
                              Icons.menu_rounded,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: _BrandTitleBlock(
                            isVi: isVi,
                            isMobile: false,
                            onTap: onTapHome,
                          ),
                        ),
                        const SizedBox(width: 16),
                        _RightActionBar(
                          isVi: isVi,
                          isMobile: false,
                          isLoggedIn: isLoggedIn,
                          userFullName: userFullName,
                          userRoleLabel: userRoleLabel,
                          unreadNotifications: unreadNotifications,
                          onTapNotifications: onTapNotifications,
                          onTapLogin: onTapLogin,
                          onTapRegister: onTapRegister,
                          onTapAccount: onTapAccount,
                          onTapLogout: onTapLogout,
                        ),
                      ],
                    ),
            ),
          ),
        ),

        // Tầng 2: Secondary Navigation Bar (#F4F7FB, border bottom #E5EBF3, cao 49px)
        Container(
          width: double.infinity,
          height: 49,
          decoration: const BoxDecoration(
            color: PortalColors.navSurface,
            border: Border(
              bottom: BorderSide(color: PortalColors.navBorder),
            ),
          ),
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1400),
              child: Align(
                alignment: Alignment.centerLeft,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _SecondaryNavTab(
                        label: isVi ? 'Trang chủ' : 'Home',
                        active: activeNav == 'home',
                        onTap: onTapHome,
                      ),
                      SizedBox(width: isMobile ? 16 : 28),
                      _SecondaryNavTab(
                        label: isVi ? 'Giới thiệu' : 'About',
                        active: activeNav == 'about',
                        onTap: onTapAbout,
                      ),
                      SizedBox(width: isMobile ? 16 : 28),
                      _SecondaryNavTab(
                        label: isVi ? 'Gửi tin báo' : 'Submit Report',
                        active: activeNav == 'report',
                        onTap: onTapReport,
                      ),
                      SizedBox(width: isMobile ? 16 : 28),
                      _SecondaryNavTab(
                        label: isVi ? 'Theo dõi báo cáo' : 'Track Reports',
                        active: activeNav == 'old_reports',
                        onTap: onTapOldReports,
                      ),
                      if (onTapCounseling != null ||
                          onTapSafeZones != null ||
                          onTapHandbook != null ||
                          onTapSos != null) ...[
                        SizedBox(width: isMobile ? 16 : 28),
                        _SupportHoverNavTab(
                          isVi: isVi,
                          active: activeNav == 'support',
                          onTapCounseling: onTapCounseling,
                          onTapSafeZones: onTapSafeZones,
                          onTapHandbook: onTapHandbook,
                          onTapSos: onTapSos,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BrandTitleBlock extends StatelessWidget {
  const _BrandTitleBlock({
    required this.isVi,
    required this.isMobile,
    required this.onTap,
  });

  final bool isVi;
  final bool isMobile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // UEL Logo Image (logo.png trong D:\flutterprojects\web\assets)
          Container(
            width: isMobile ? 54 : 74,
            height: isMobile ? 54 : 74,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipOval(
              child: Image.asset(
                'assets/images/portal/uel_logo.png',
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Center(
                  child: Text(
                    'UEL',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: PortalColors.navy,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isVi
                      ? 'CỔNG THÔNG TIN TIẾP NHẬN VÀ PHÒNG CHỐNG BẠO LỰC HỌC ĐƯỜNG'
                      : 'CAMPUS SAFETY & VIOLENCE PREVENTION PORTAL',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isMobile ? 13.5 : 18,
                    fontWeight: FontWeight.w700,
                    height: 1.45,
                    letterSpacing: 0.15,
                  ),
                ),
                Text(
                  isVi
                      ? 'TRƯỜNG ĐẠI HỌC KINH TẾ - LUẬT · ĐHQG-HCM (SVPS)'
                      : 'UNIVERSITY OF ECONOMICS AND LAW · VNU-HCM (SVPS)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.94),
                    fontSize: isMobile ? 12.5 : 17,
                    fontWeight: FontWeight.w700,
                    height: 1.45,
                    letterSpacing: 0.15,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RightActionBar extends StatelessWidget {
  const _RightActionBar({
    required this.isVi,
    required this.isMobile,
    required this.isLoggedIn,
    required this.userFullName,
    required this.userRoleLabel,
    required this.unreadNotifications,
    required this.onTapNotifications,
    required this.onTapLogin,
    required this.onTapRegister,
    required this.onTapAccount,
    required this.onTapLogout,
  });

  final bool isVi;
  final bool isMobile;
  final bool isLoggedIn;
  final String userFullName;
  final String userRoleLabel;
  final int unreadNotifications;
  final VoidCallback onTapNotifications;
  final VoidCallback onTapLogin;
  final VoidCallback onTapRegister;
  final VoidCallback onTapAccount;
  final VoidCallback onTapLogout;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const LanguageSwitcherButton(compact: true),

        // Nút Chuông Thông báo (#0B4EA2 + chấm đỏ bên trái Đăng ký)
        Tooltip(
          message: isVi ? 'Xem thông báo' : 'View notifications',
          child: Material(
            color: PortalColors.royalBlue,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              onTap: onTapNotifications,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: PortalColors.border),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(
                      Icons.notifications_none_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    if (!isLoggedIn || unreadNotifications > 0)
                      Positioned(
                        top: 8,
                        right: 9,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: PortalColors.sosRed,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),

        if (!isLoggedIn) ...[
          TextButton(
            onPressed: onTapRegister,
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 38),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            child: Text(
              isVi ? 'Đăng ký' : 'Register',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: onTapLogin,
            style: ElevatedButton.styleFrom(
              backgroundColor: PortalColors.primaryBlue,
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size(0, 38),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            child: Text(
              isVi ? 'Đăng nhập' : 'Sign In',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ] else
          PopupMenuButton<String>(
            tooltip: userFullName.trim().isNotEmpty
                ? '$userFullName${userRoleLabel.isNotEmpty ? ' ($userRoleLabel)' : ''}'
                : (isVi ? 'Tài khoản' : 'Account'),
            offset: const Offset(0, 44),
            onSelected: (val) {
              if (val == 'profile') onTapAccount();
              if (val == 'logout') onTapLogout();
            },
            itemBuilder: (_) => [
              if (userFullName.trim().isNotEmpty)
                PopupMenuItem<String>(
                  enabled: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        userFullName,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: PortalColors.navy,
                        ),
                      ),
                      if (userRoleLabel.isNotEmpty)
                        Text(
                          userRoleLabel,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: PortalColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
              if (userFullName.trim().isNotEmpty) const PopupMenuDivider(),
              PopupMenuItem(
                value: 'profile',
                child: Row(
                  children: [
                    const Icon(
                      Icons.person_outline_rounded,
                      size: 18,
                      color: PortalColors.navy,
                    ),
                    const SizedBox(width: 8),
                    Text(isVi ? 'Thông tin tài khoản' : 'Account Profile'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    const Icon(
                      Icons.logout_rounded,
                      size: 18,
                      color: PortalColors.sosRed,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isVi ? 'Đăng xuất' : 'Sign Out',
                      style: const TextStyle(color: PortalColors.sosRed),
                    ),
                  ],
                ),
              ),
            ],
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: PortalColors.royalBlue,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: PortalColors.border),
              ),
              child: const Icon(
                Icons.person_outline_rounded,
                color: Colors.white,
                size: 21,
              ),
            ),
          ),
      ],
    );
  }
}

class _SecondaryNavTab extends StatelessWidget {
  const _SecondaryNavTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? PortalColors.navy : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: active ? PortalColors.navy : PortalColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

/// Tab "Hỗ trợ" trên thanh điều hướng: trỏ chuột (hover) hoặc bấm sẽ xổ xuống
/// 4 mục thuộc Tiện ích an toàn học đường để điều hướng nhanh.
class _SupportHoverNavTab extends StatefulWidget {
  const _SupportHoverNavTab({
    required this.isVi,
    required this.active,
    this.onTapCounseling,
    this.onTapSafeZones,
    this.onTapHandbook,
    this.onTapSos,
  });

  final bool isVi;
  final bool active;
  final VoidCallback? onTapCounseling;
  final VoidCallback? onTapSafeZones;
  final VoidCallback? onTapHandbook;
  final VoidCallback? onTapSos;

  @override
  State<_SupportHoverNavTab> createState() => _SupportHoverNavTabState();
}

class _SupportHoverNavTabState extends State<_SupportHoverNavTab> {
  final OverlayPortalController _overlayCtrl = OverlayPortalController();
  final LayerLink _layerLink = LayerLink();
  Timer? _hideTimer;
  bool _hoveredTab = false;
  bool _hoveredMenu = false;

  void _openMenu() {
    _hideTimer?.cancel();
    if (!_overlayCtrl.isShowing) {
      _overlayCtrl.show();
      if (mounted) setState(() {});
    }
  }

  void _scheduleClose() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(milliseconds: 140), () {
      if (!_hoveredTab && !_hoveredMenu && _overlayCtrl.isShowing) {
        _overlayCtrl.hide();
        if (mounted) setState(() {});
      }
    });
  }

  void _closeImmediately() {
    _hideTimer?.cancel();
    _hoveredTab = false;
    _hoveredMenu = false;
    if (_overlayCtrl.isShowing) {
      _overlayCtrl.hide();
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isVi = widget.isVi;
    final isOpen = _overlayCtrl.isShowing;
    final isHighlighted = widget.active || isOpen || _hoveredTab;

    final items = <(IconData, Color, String, String, VoidCallback?)>[
      (
        Icons.support_agent_rounded,
        const Color(0xFF0B6EDB),
        isVi ? 'Tư vấn tâm lý 1-1' : '1-on-1 Counseling',
        isVi
            ? 'Trò chuyện bảo mật với chuyên viên UEL'
            : 'Confidential chat with UEL counselors',
        widget.onTapCounseling,
      ),
      (
        Icons.location_on_rounded,
        const Color(0xFF1AA06A),
        isVi ? 'Điểm an toàn (Safe Zones)' : 'Campus Safe Zones',
        isVi
            ? 'Phòng CTSV, Trạm Y tế, Chốt an ninh 24/7'
            : 'Student Affairs, Medical & 24/7 Security',
        widget.onTapSafeZones,
      ),
      (
        Icons.menu_book_rounded,
        const Color(0xFFD97706),
        isVi ? 'Cẩm nang an toàn học đường' : 'Safety Handbook',
        isVi
            ? 'Hướng dẫn lưu chứng cứ & ứng phó BLHĐ'
            : 'Evidence preservation & response guide',
        widget.onTapHandbook,
      ),
      (
        Icons.sos_rounded,
        PortalColors.sosRed,
        isVi ? 'Tín hiệu SOS khẩn cấp 24/7' : '24/7 Emergency SOS',
        isVi
            ? 'Gửi vị trí GPS — phản hồi dưới 15 phút'
            : 'Send GPS alert — <15 min SLA',
        widget.onTapSos,
      ),
    ];

    return CompositedTransformTarget(
      link: _layerLink,
      child: OverlayPortal(
        controller: _overlayCtrl,
        overlayChildBuilder: (ctx) => Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeImmediately,
              ),
            ),
            CompositedTransformFollower(
              link: _layerLink,
              showWhenUnlinked: false,
              offset: const Offset(0, 48),
              child: MouseRegion(
                onEnter: (_) {
                  _hoveredMenu = true;
                  _hideTimer?.cancel();
                },
                onExit: (_) {
                  _hoveredMenu = false;
                  _scheduleClose();
                },
                child: Material(
                  color: Colors.white,
                  elevation: 10,
                  shadowColor: Colors.black.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  clipBehavior: Clip.antiAlias,
                  child: Container(
                    width: 330,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: PortalColors.border),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          color: PortalColors.primaryBlue,
                          child: Text(
                            isVi
                                ? 'TIỆN ÍCH AN TOÀN HỌC ĐƯỜNG'
                                : 'CAMPUS SAFETY UTILITIES',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                        for (int i = 0; i < items.length; i++) ...[
                          if (i > 0)
                            const Divider(
                              height: 1,
                              color: PortalColors.navBorder,
                            ),
                          InkWell(
                            onTap: items[i].$5 == null
                                ? null
                                : () {
                                    _closeImmediately();
                                    items[i].$5!();
                                  },
                            hoverColor: const Color(0xFFF1F5F9),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: items[i].$2.withValues(alpha: 0.12),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      items[i].$1,
                                      size: 18,
                                      color: items[i].$2,
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          items[i].$3,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: PortalColors.textDark,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          items[i].$4,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: PortalColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                    color: PortalColors.textMuted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) {
            _hoveredTab = true;
            _openMenu();
          },
          onExit: (_) {
            _hoveredTab = false;
            _scheduleClose();
          },
          child: InkWell(
            onTap: () {
              if (_overlayCtrl.isShowing) {
                _closeImmediately();
              } else {
                _openMenu();
              }
            },
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: widget.active
                        ? PortalColors.navy
                        : Colors.transparent,
                    width: 2,
                  ),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isVi ? 'Hỗ trợ' : 'Support',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isHighlighted
                          ? PortalColors.navy
                          : PortalColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Icon(
                    isOpen
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: isHighlighted
                        ? PortalColors.navy
                        : PortalColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Hộp thoại Giới thiệu Hệ thống SVPS UEL (mở khi bấm tab "Giới thiệu").
void showPortalAboutDialog(
  BuildContext context, {
  required VoidCallback onTapReport,
}) {
  final isVi = AppLanguage.instance.isVietnamese;
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: PortalColors.skyTint,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.shield_rounded,
              color: PortalColors.navy,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isVi
                  ? 'Giới thiệu Hệ thống SVPS UEL'
                  : 'About UEL SVPS Portal',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: PortalColors.navy,
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isVi
                  ? 'Cổng Tiếp nhận Phản ánh & Bảo vệ An toàn Học đường (SVPS) trực thuộc Trường Đại học Kinh tế - Luật (ĐHQG-HCM), vận hành theo mô hình liên thông 24/7:'
                  : 'The Campus Violence Prevention System (SVPS) at UEL connects students 24/7 with trained responders:',
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.5,
                color: PortalColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            _AboutBulletRow(
              icon: Icons.route_rounded,
              title: isVi
                  ? 'Phân tuyến xử lý thông minh 3 cấp (RiskScore AI)'
                  : '3-Tier AI RiskScore Routing',
              desc: isVi
                  ? 'Tuyến 1 (Giảng viên/Cố vấn) · Tuyến 2 (Chuyên viên Tâm lý/CTSV & ca ẩn danh) · Tuyến 3 (Phản ứng nhanh SOS).'
                  : 'Tier 1 Faculty · Tier 2 Counselors/CTSV & anonymous cases · Tier 3 Rapid SOS Response.',
            ),
            const SizedBox(height: 8),
            _AboutBulletRow(
              icon: Icons.lock_outline_rounded,
              title: isVi
                  ? 'Phản ánh ẩn danh với mã ANON-xxxx'
                  : 'Anonymous ANON-xxxx Tracking',
              desc: isVi
                  ? 'Không cần đăng nhập vẫn gửi tin báo và theo dõi tiến độ xử lý bảo mật.'
                  : 'Submit reports and track progress securely without an account.',
            ),
            const SizedBox(height: 8),
            _AboutBulletRow(
              icon: Icons.timer_outlined,
              title: isVi
                  ? 'Cam kết phản hồi SOS dưới 15 phút'
                  : 'Under 15-minute SOS SLA',
              desc: isVi
                  ? 'Tín hiệu SOS tự động kèm tọa độ GPS và cảnh báo lên Ban Giám hiệu nếu quá hạn.'
                  : 'Emergency beacons attach GPS coordinates and escalate automatically if unacknowledged.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(isVi ? 'Đóng' : 'Close'),
        ),
        ElevatedButton.icon(
          onPressed: () {
            Navigator.pop(ctx);
            onTapReport();
          },
          icon: const Icon(Icons.campaign_outlined, size: 17),
          label: Text(isVi ? 'Gửi tin báo ngay' : 'Submit Report'),
        ),
      ],
    ),
  );
}

class _AboutBulletRow extends StatelessWidget {
  const _AboutBulletRow({
    required this.icon,
    required this.title,
    required this.desc,
  });

  final IconData icon;
  final String title;
  final String desc;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: PortalColors.royalBlue),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: PortalColors.textPrimary,
                ),
              ),
              Text(
                desc,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: PortalColors.textSecondary,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
