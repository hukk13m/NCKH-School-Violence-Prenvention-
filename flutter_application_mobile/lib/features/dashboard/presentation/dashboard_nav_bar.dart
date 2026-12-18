import 'package:flutter/material.dart';

import '../../../core/i18n/app_strings.dart';
import '../../../core/i18n/language_controller.dart';

/// Thanh điều hướng 5 vị trí kiểu SOS An ninh trật tự với nút tròn SOS nổi ở
/// chính giữa, dùng chung giữa Dashboard và màn hình SOS.
///
/// Chỉ số tab:
/// - `0`: Trang chủ
/// - `1`: Tin báo (Danh sách tin báo)
/// - `2`: SOS (Nút tròn nổi ở giữa)
/// - `3`: Thông báo
/// - `4`: Tài khoản
class DashboardNavBar extends StatelessWidget {
  const DashboardNavBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.unreadNotificationCount = 0,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final int unreadNotificationCount;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LanguageController.instance,
      builder: (context, _) {
        final strings = AppDashboardStrings(LanguageController.instance.locale);
        final activeIndex = selectedIndex.clamp(0, 4);
        final bottomPadding = MediaQuery.of(context).padding.bottom;

        return SizedBox(
          height: 84 + bottomPadding,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              CustomPaint(
                size: Size(double.infinity, 84 + bottomPadding),
                painter: const _ConcaveNavBarPainter(topOffset: 20),
                child: Container(
                  height: 84 + bottomPadding,
                  padding: EdgeInsets.only(top: 20, bottom: bottomPadding),
                  child: Row(
                    children: [
                      Expanded(
                        child: _NavTabItem(
                          icon: Icons.home_outlined,
                          selectedIcon: Icons.home_rounded,
                          label: strings.homeTab,
                          selected: activeIndex == 0,
                          onTap: () => onDestinationSelected(0),
                        ),
                      ),
                      Expanded(
                        child: _NavTabItem(
                          icon: Icons.chat_bubble_outline_rounded,
                          selectedIcon: Icons.chat_bubble_rounded,
                          label: strings.reportsTab,
                          selected: activeIndex == 1,
                          onTap: () => onDestinationSelected(1),
                        ),
                      ),
                      const SizedBox(width: 78),
                      Expanded(
                        child: _NavTabItem(
                          icon: Icons.notifications_none_rounded,
                          selectedIcon: Icons.notifications_rounded,
                          label: strings.notificationsTab,
                          selected: activeIndex == 3,
                          badgeCount: unreadNotificationCount,
                          onTap: () => onDestinationSelected(3),
                        ),
                      ),
                      Expanded(
                        child: _NavTabItem(
                          icon: Icons.person_outline_rounded,
                          selectedIcon: Icons.person_rounded,
                          label: strings.accountTab,
                          selected: activeIndex == 4,
                          onTap: () => onDestinationSelected(4),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 2,
                child: Padding(
                  padding: EdgeInsets.only(bottom: bottomPadding),
                  child: _CenterSosButton(
                    selected: activeIndex == 2,
                    label: strings.sosShortLabel,
                    onTap: () => onDestinationSelected(2),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Vẽ thanh bottom bar trắng có đường võng cong xuống (concave cradle) ôm nút SOS ở giữa.
class _ConcaveNavBarPainter extends CustomPainter {
  const _ConcaveNavBarPainter({required this.topOffset});

  final double topOffset;

  Path _buildBarPath(Size size) {
    final w = size.width;
    final h = size.height;
    final centerX = w / 2;
    const cornerRadius = 18.0;
    const notchHalfWidth = 46.0;
    const notchDepth = 34.0;
    final barTop = topOffset;

    return Path()
      ..moveTo(0, barTop + cornerRadius)
      ..quadraticBezierTo(0, barTop, cornerRadius, barTop)
      ..lineTo(centerX - notchHalfWidth, barTop)
      ..cubicTo(
        centerX - notchHalfWidth * 0.56,
        barTop,
        centerX - notchHalfWidth * 0.54,
        barTop + notchDepth,
        centerX,
        barTop + notchDepth,
      )
      ..cubicTo(
        centerX + notchHalfWidth * 0.54,
        barTop + notchDepth,
        centerX + notchHalfWidth * 0.56,
        barTop,
        centerX + notchHalfWidth,
        barTop,
      )
      ..lineTo(w - cornerRadius, barTop)
      ..quadraticBezierTo(w, barTop, w, barTop + cornerRadius)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildBarPath(size);

    final shadowPaint = Paint()
      ..color = const Color(0xFF0B3B78).withValues(alpha: 0.12)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    canvas.save();
    canvas.translate(0, -2);
    canvas.drawPath(path, shadowPaint);
    canvas.restore();

    final fillPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    final borderPaint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _ConcaveNavBarPainter oldDelegate) =>
      oldDelegate.topOffset != topOffset;
}

class _NavTabItem extends StatelessWidget {
  const _NavTabItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    const activeColor = Color(0xFF0B6EDB);
    const inactiveColor = Color(0xFF8AA5C7);
    final color = selected ? activeColor : inactiveColor;

    final iconWidget = Icon(
      selected ? selectedIcon : icon,
      color: color,
      size: 23,
    );

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            badgeCount > 0
                ? Badge(
                    backgroundColor: const Color(0xFFCF3C3C),
                    label: Text(
                      badgeCount > 99 ? '99+' : '$badgeCount',
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: iconWidget,
                  )
                : iconWidget,
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CenterSosButton extends StatelessWidget {
  const _CenterSosButton({
    required this.selected,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const sosRed = Color(0xFFCF3C3C);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected ? sosRed : Colors.white,
            border: Border.all(
              color: sosRed,
              width: 2.5,
            ),
            boxShadow: [
              BoxShadow(
                color: sosRed.withValues(alpha: selected ? 0.35 : 0.20),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : sosRed,
                fontSize: 16,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
