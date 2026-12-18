import 'package:flutter/material.dart';

import '../../../core/i18n/app_strings.dart';
import '../../../core/i18n/language_controller.dart';
import '../../sos/presentation/sos_auto_settings_screen.dart';
import '../../sos/presentation/sos_permission_sheet.dart';
import 'general_settings_screen.dart';

/// Màn hình Tài khoản riêng cho tab Footer "Tài khoản", chuyển từ hộp thoại
/// `_showAccountProfileDialog` thành trang hoàn chỉnh theo bố cục mới.
class AccountTab extends StatelessWidget {
  const AccountTab({
    super.key,
    required this.userFullName,
    required this.userEmail,
    required this.userIdCode,
    required this.userDepartment,
    required this.userRole,
    required this.onEditProfile,
    required this.onOpenCounseling,
    required this.onLogout,
  });

  final String userFullName;
  final String userEmail;
  final String userIdCode;
  final String userDepartment;
  final String userRole;
  final VoidCallback onEditProfile;
  final VoidCallback onOpenCounseling;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final strings = AppDashboardStrings(LanguageController.instance.locale);
    final isEn = strings.isEn;
    final initial = userFullName.trim().isNotEmpty
        ? userFullName.trim()[0].toUpperCase()
        : 'U';

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B3B78),
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          strings.accountTitle,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: strings.settingsTitle,
            icon: const Icon(Icons.settings_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const GeneralSettingsScreen(),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          _buildProfileHeaderCard(context, initial, isEn),
          const SizedBox(height: 16),
          _buildProfileDetailsCard(isEn),
          const SizedBox(height: 16),
          _buildActionsCard(context, isEn),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: onLogout,
            icon: const Icon(Icons.logout_rounded, size: 19),
            label: Text(
              isEn ? 'Log out' : 'Đăng xuất',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFC62828),
              side: const BorderSide(color: Color(0xFFC62828), width: 1.4),
              backgroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileHeaderCard(
    BuildContext context,
    String initial,
    bool isEn,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0D4D8A), Color(0xFF0B6EDB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B3B7A).withValues(alpha: 0.18),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: Colors.white,
            child: Text(
              initial,
              style: const TextStyle(
                color: Color(0xFF0B3B7A),
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  userFullName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  userEmail,
                  style: const TextStyle(
                    color: Color(0xFFDCEBFF),
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    userRole,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: isEn ? 'Edit profile' : 'Chỉnh sửa hồ sơ',
            onPressed: onEditProfile,
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.edit_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileDetailsCard(bool isEn) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE3ECFF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isEn ? 'Personal Information' : 'Thông tin cá nhân',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0A2F5D),
                  ),
                ),
              ),
              TextButton(
                onPressed: onEditProfile,
                child: Text(isEn ? 'Edit' : 'Chỉnh sửa'),
              ),
            ],
          ),
          const Divider(height: 12),
          _InfoRow(
            icon: Icons.badge_outlined,
            label: isEn ? 'Student / Staff ID' : 'MSSV / Mã cán bộ',
            value: userIdCode.isEmpty ? 'Chưa cập nhật' : userIdCode,
          ),
          const SizedBox(height: 10),
          _InfoRow(
            icon: Icons.school_outlined,
            label: isEn ? 'Faculty / Unit' : 'Khoa / Đơn vị',
            value: userDepartment.isEmpty ? 'Chưa cập nhật' : userDepartment,
          ),
        ],
      ),
    );
  }

  Widget _buildActionsCard(BuildContext context, bool isEn) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFE3ECFF)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            leading: const Icon(
              Icons.support_agent_rounded,
              color: Color(0xFF0B6EDB),
            ),
            title: Text(
              isEn ? 'My Counseling Sessions' : 'Phòng chat Tư vấn tâm lý',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Color(0xFF0A2F5D),
              ),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onOpenCounseling,
          ),
          const Divider(height: 1, indent: 56),
          ListTile(
            leading: const Icon(
              Icons.auto_mode_rounded,
              color: Color(0xFFCF3C3C),
            ),
            title: Text(
              isEn ? 'Auto SOS Settings' : 'Cài đặt SOS tự động (CadeBot)',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Color(0xFF0A2F5D),
              ),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const SosAutoSettingsScreen(),
              ),
            ),
          ),
          const Divider(height: 1, indent: 56),
          ListTile(
            leading: const Icon(
              Icons.verified_user_outlined,
              color: Color(0xFF1AA06A),
            ),
            title: Text(
              isEn ? 'App Permissions' : 'Kiểm tra quyền ứng dụng',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Color(0xFF0A2F5D),
              ),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => showSosPermissionSheet(context),
          ),
          const Divider(height: 1, indent: 56),
          ListTile(
            leading: const Icon(
              Icons.settings_outlined,
              color: Color(0xFF53709F),
            ),
            title: Text(
              isEn ? 'General Settings' : 'Cài đặt chung & Ngôn ngữ',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Color(0xFF0A2F5D),
              ),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const GeneralSettingsScreen(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF53709F)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF718CB0),
            ),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0A2F5D),
            ),
          ),
        ),
      ],
    );
  }
}
