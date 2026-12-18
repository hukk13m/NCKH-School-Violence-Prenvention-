import 'package:flutter/material.dart';

import '../../../../core/localization/app_language.dart';
import '../../../../core/theme/portal_theme.dart';

/// Footer chuẩn hành chính Cổng 1022: nền xanh đậm, thông tin liên hệ, hotline, bảo mật.
class PortalFooter extends StatelessWidget {
  const PortalFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final isVi = AppLanguage.instance.isVietnamese;
    final isMobile = MediaQuery.of(context).size.width < 820;

    final width = MediaQuery.of(context).size.width;
    final horizontalPadding = width >= 1280
        ? 64.0
        : width >= 768
            ? 36.0
            : 16.0;

    return Container(
      width: double.infinity,
      color: PortalColors.navy,
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: 36,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isMobile)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _FooterBrandBlock(isVi: isVi),
                    const SizedBox(height: 20),
                    _FooterContactBlock(isVi: isVi),
                    const SizedBox(height: 20),
                    _FooterPolicyBlock(isVi: isVi),
                  ],
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _FooterBrandBlock(isVi: isVi)),
                    const SizedBox(width: 32),
                    Expanded(child: _FooterContactBlock(isVi: isVi)),
                    const SizedBox(width: 32),
                    Expanded(child: _FooterPolicyBlock(isVi: isVi)),
                  ],
                ),
              const SizedBox(height: 22),
              Divider(color: Colors.white.withValues(alpha: 0.14), height: 1),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      isVi
                          ? '© 2026 SVPS · Hệ thống Tiếp nhận Phản ánh & An toàn Học đường UEL'
                          : '© 2026 SVPS · Campus Safety & Incident Prevention Portal',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.72),
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Text(
                    isVi ? 'Phản hồi SOS < 15 phút' : 'SOS SLA < 15 mins',
                    style: const TextStyle(
                      color: Color(0xFF93C5FD),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FooterBrandBlock extends StatelessWidget {
  const _FooterBrandBlock({required this.isVi});
  final bool isVi;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.shield_rounded, color: Colors.white, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isVi
                    ? 'CỔNG AN TOÀN HỌC ĐƯỜNG SVPS'
                    : 'SVPS CAMPUS SAFETY PORTAL',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          isVi
              ? 'Đơn vị vận hành: Phòng Công tác Sinh viên & Tổ Tư vấn Tâm lý — Trường ĐH Kinh tế - Luật (ĐHQG-HCM).\nĐịa chỉ: Số 669 Quốc lộ 1, P. Linh Xuân, TP. Thủ Đức, TP.HCM.'
              : 'Operated by Student Affairs & Counseling Team — University of Economics and Law (VNU-HCM).\n669 National Highway 1, Linh Xuan, Thu Duc, HCMC.',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.78),
            fontSize: 12.5,
            height: 1.55,
          ),
        ),
      ],
    );
  }
}

class _FooterContactBlock extends StatelessWidget {
  const _FooterContactBlock({required this.isVi});
  final bool isVi;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isVi ? 'LIÊN HỆ HỖ TRỢ KHẨN CẤP' : 'EMERGENCY & SUPPORT CONTACT',
          style: const TextStyle(
            color: Color(0xFF93C5FD),
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 10),
        _FooterLine(
          icon: Icons.phone_in_talk_rounded,
          text: isVi
              ? 'Hotline An ninh & SOS 24/7: (028) 3724 4555'
              : '24/7 Security & SOS Hotline: (028) 3724 4555',
        ),
        _FooterLine(
          icon: Icons.email_outlined,
          text: 'Phòng CTSV: ctsv@uel.edu.vn',
        ),
        _FooterLine(
          icon: Icons.psychology_outlined,
          text: isVi ? 'Tổ Tư vấn Tâm lý: tamly@uel.edu.vn' : 'Counseling: tamly@uel.edu.vn',
        ),
      ],
    );
  }
}

class _FooterPolicyBlock extends StatelessWidget {
  const _FooterPolicyBlock({required this.isVi});
  final bool isVi;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isVi ? 'QUY CHẾ & BẢO MẬT' : 'PRIVACY & SLA COMMITMENT',
          style: const TextStyle(
            color: Color(0xFF93C5FD),
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 10),
        _FooterLine(
          icon: Icons.lock_outline_rounded,
          text: isVi
              ? 'Ẩn danh tuyệt đối với mã theo dõi ANON-xxxx'
              : 'Full anonymity via private ANON-xxxx tracking code',
        ),
        _FooterLine(
          icon: Icons.route_rounded,
          text: isVi
              ? 'Phân tuyến chuyên môn 3 cấp theo RiskScore'
              : '3-tier specialist dispatch via AI RiskScore',
        ),
        _FooterLine(
          icon: Icons.timer_outlined,
          text: isVi
              ? 'Cam kết phản hồi SOS khẩn cấp dưới 15 phút'
              : 'Emergency SOS acknowledged under 15 minutes',
        ),
      ],
    );
  }
}

class _FooterLine extends StatelessWidget {
  const _FooterLine({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: Colors.white70),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.82),
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
