import 'package:flutter/material.dart';

import '../../../core/i18n/app_strings.dart';
import '../../../core/i18n/language_controller.dart';
import '../../auth/domain/auth_models.dart';
import '../../sos/presentation/sos_auto_settings_screen.dart';
import '../../sos/presentation/sos_offline_screen.dart';
import '../../sos/presentation/sos_permission_sheet.dart';

/// Màn hình Cài đặt chung mở từ nút bánh răng ở góc phải Header Trang chủ.
class GeneralSettingsScreen extends StatelessWidget {
  const GeneralSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LanguageController.instance,
      builder: (context, _) {
        final strings = AppDashboardStrings(LanguageController.instance.locale);
        final isEn = LanguageController.instance.isEnglish;

        return Scaffold(
          backgroundColor: const Color(0xFFF5F9FF),
          appBar: AppBar(
            backgroundColor: const Color(0xFF0D4D8A),
            foregroundColor: Colors.white,
            elevation: 0,
            title: Text(
              strings.settingsTitle,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _SectionTitle(isEn ? 'Interface & Language' : 'Giao diện & Ngôn ngữ'),
              const SizedBox(height: 8),
              _SettingsCard(
                children: [
                  ListTile(
                    leading: const _IconBox(
                      icon: Icons.language_rounded,
                      color: Color(0xFF0B6EDB),
                    ),
                    title: Text(
                      isEn ? 'Display Language' : 'Ngôn ngữ hiển thị',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0A2F5D),
                      ),
                    ),
                    subtitle: Text(isEn ? 'English' : 'Tiếng Việt'),
                    trailing: SegmentedButton<AppLocale>(
                      segments: const [
                        ButtonSegment(value: AppLocale.vi, label: Text('VI')),
                        ButtonSegment(value: AppLocale.en, label: Text('EN')),
                      ],
                      selected: {LanguageController.instance.locale},
                      onSelectionChanged: (sel) {
                        LanguageController.instance.setLocale(sel.first);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _SectionTitle(isEn ? 'Safety & SOS Protection' : 'Bảo vệ & SOS tự động'),
              const SizedBox(height: 8),
              _SettingsCard(
                children: [
                  ListTile(
                    leading: const _IconBox(
                      icon: Icons.auto_mode_rounded,
                      color: Color(0xFFCF3C3C),
                    ),
                    title: Text(
                      isEn ? 'Auto SOS (Shake & CadeBot)' : 'SOS tự động (Lắc máy & Giọng nói)',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0A2F5D),
                      ),
                    ),
                    subtitle: Text(
                      isEn
                          ? 'Configure shake trigger and background voice detection'
                          : 'Bật/tắt cảm biến lắc 6 lần và nhận diện giọng nói nền',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SosAutoSettingsScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1, indent: 68),
                  ListTile(
                    leading: const _IconBox(
                      icon: Icons.wifi_off_rounded,
                      color: Color(0xFFD97706),
                    ),
                    title: Text(
                      isEn ? 'Offline SOS Sharing' : 'Chia sẻ SOS ngoại tuyến',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0A2F5D),
                      ),
                    ),
                    subtitle: Text(
                      isEn
                          ? 'Emergency call/SMS when no internet is available'
                          : 'Gọi/nhắn tin khẩn cấp khi mất kết nối mạng',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SosOfflineScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1, indent: 68),
                  ListTile(
                    leading: const _IconBox(
                      icon: Icons.verified_user_outlined,
                      color: Color(0xFF1AA06A),
                    ),
                    title: Text(
                      isEn ? 'Device Permissions' : 'Quyền truy cập thiết bị',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0A2F5D),
                      ),
                    ),
                    subtitle: Text(
                      isEn
                          ? 'Microphone, GPS location, notifications'
                          : 'Micro, định vị GPS, thông báo khẩn cấp',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => showSosPermissionSheet(context),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _SectionTitle(isEn ? 'Application Info' : 'Thông tin ứng dụng'),
              const SizedBox(height: 8),
              _SettingsCard(
                children: [
                  ListTile(
                    leading: const _IconBox(
                      icon: Icons.school_rounded,
                      color: Color(0xFF0D4D8A),
                    ),
                    title: const Text(
                      'SOS Học đường - SVPS Mobile',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0A2F5D),
                      ),
                    ),
                    subtitle: Text(
                      isEn ? 'Version 1.0.0' : 'Phiên bản 1.0.0',
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: Color(0xFF53709F),
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFE3ECFF)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _IconBox extends StatelessWidget {
  const _IconBox({required this.icon, required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: color, size: 21),
    );
  }
}
