import 'package:flutter/material.dart';

import '../../../../core/localization/app_language.dart';
import '../../../../core/theme/portal_theme.dart';

/// Nút SOS nổi ở góc dưới bên phải (kiểu nút gọi điện / Zalo trên các web Việt Nam),
/// có hiệu ứng vòng tỏa sóng nhẹ giúp người dùng bấm khẩn cấp từ mọi trang không cần đăng nhập.
class FloatingSosButton extends StatefulWidget {
  const FloatingSosButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<FloatingSosButton> createState() => _FloatingSosButtonState();
}

class _FloatingSosButtonState extends State<FloatingSosButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isVi = AppLanguage.instance.isVietnamese;

    return Tooltip(
      message: isVi
          ? 'Gửi tín hiệu SOS khẩn cấp ngay (không cần đăng nhập)'
          : 'Send Emergency SOS immediately (no login required)',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onPressed,
          borderRadius: BorderRadius.circular(36),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: PortalColors.sosBorder),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: PortalColors.sosRed,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isVi ? 'SOS Khẩn cấp 24/7' : '24/7 SOS',
                      style: const TextStyle(
                        color: PortalColors.sosRedDark,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 66,
                height: 66,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AnimatedBuilder(
                      animation: _controller,
                      builder: (_, _) {
                        final t = _controller.value;
                        return Container(
                          width: 52 + (14 * t),
                          height: 52 + (14 * t),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: PortalColors.sosRed
                                .withValues(alpha: (1 - t) * 0.35),
                          ),
                        );
                      },
                    ),
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xFFEF4444), PortalColors.sosRedDark],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(color: Colors.white, width: 2.5),
                        boxShadow: [
                          BoxShadow(
                            color: PortalColors.sosRed.withValues(alpha: 0.42),
                            blurRadius: 14,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.phone_in_talk_rounded,
                              color: Colors.white, size: 20),
                          Text(
                            'SOS',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
