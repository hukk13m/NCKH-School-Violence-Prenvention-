import 'package:flutter/material.dart';
import '../../features/auth/domain/auth_models.dart';
import '../../features/dashboard/presentation/web_utils/web_utils.dart';
import '../constants/choice_labels.dart';

export '../../features/auth/domain/auth_models.dart' show AppLocale;

class AppLanguage {
  static final AppLanguage instance = AppLanguage._();

  AppLanguage._() {
    _initLocale();
  }

  late final ValueNotifier<AppLocale> localeNotifier;

  void _initLocale() {
    final saved = getSavedLocaleWeb();
    final initial = (saved == 'en') ? AppLocale.en : AppLocale.vi;
    localeNotifier = ValueNotifier<AppLocale>(initial);
  }

  AppLocale get currentLocale => localeNotifier.value;
  bool get isVietnamese => localeNotifier.value == AppLocale.vi;
  AppStrings get s => AppStrings(localeNotifier.value);

  void setLocale(AppLocale locale) {
    if (localeNotifier.value != locale) {
      localeNotifier.value = locale;
      saveLocaleWeb(locale == AppLocale.en ? 'en' : 'vi');
    }
  }

  void toggle() {
    setLocale(isVietnamese ? AppLocale.en : AppLocale.vi);
  }
}

class AppStrings {
  final AppLocale locale;
  const AppStrings(this.locale);

  bool get isVi => locale == AppLocale.vi;

  String get brandTitle => isVi ? 'AN TOÀN HỌC ĐƯỜNG' : 'CAMPUS SAFETY';
  String get studentPortal => isVi ? 'CỔNG SINH VIÊN' : 'STUDENT PORTAL';
  String get teacherPortal => isVi ? 'CỔNG GIẢNG VIÊN' : 'TEACHER PORTAL';
  String get adminPortal => isVi ? 'CỔNG QUẢN TRỊ' : 'ADMIN PORTAL';
  String get flag => isVi ? '🇻🇳' : '🇬🇧';
  String get notifications => isVi ? 'Thông báo' : 'Notifications';
  String get logout => isVi ? 'Đăng xuất' : 'Sign Out';
  String get refresh => isVi ? 'Làm mới' : 'Refresh';

  String get teacherTabOverview => isVi ? 'TỔNG QUAN' : 'OVERVIEW';
  String get teacherTabCreate => isVi ? 'BÁO CÁO VI PHẠM' : 'REPORT INCIDENT';
  String get teacherTabSos => isVi ? 'ĐIỀU PHỐI CỨU HỘ KHẨN CẤP' : 'EMERGENCY DISPATCH';
  String get teacherTabHandled => isVi ? 'QUẢN LÝ HỒ SƠ' : 'CASE MANAGEMENT';

  // status / priority nhận MÃ từ API (new, in_progress... / low, medium, high, critical)
  String status(String s) => ChoiceLabels.status(s.trim(), isVi: isVi);
  String priority(String p) => ChoiceLabels.level(p.trim(), isVi: isVi);
  String incident(String code) => ChoiceLabels.incident(code.trim(), isVi: isVi);
  String reportType(String code) => ChoiceLabels.reportType(code.trim(), isVi: isVi);

  String get sosDispatchTitle => isVi ? 'TRUNG TÂM ĐIỀU PHỐI CỨU HỘ KHẨN CẤP' : 'EMERGENCY RESCUE DISPATCH CENTER';
  String sosDispatchSub(int count) => isVi
      ? 'CÁC TÍN HIỆU CẦU CỨU VÀ NGUY CƠ KHẨN CẤP: $count VỤ VIỆC'
      : 'EMERGENCY BEACONS AND HIGH-RISK INCIDENTS: $count CASES';
  String get noSosTitle =>
      isVi ? 'Hiện không có tín hiệu cứu hộ hoặc nguy cơ khẩn cấp nào' : 'No emergency signals at this time';
  String get noSosDesc => isVi
      ? 'Tất cả các ca khẩn cấp và nguy cơ cao đều đã được điều phối xử lý an toàn.'
      : 'All emergency signals and high-risk cases have been safely resolved.';
}

class LanguageSwitcherButton extends StatelessWidget {
  final bool compact;
  final Color? textColor;

  const LanguageSwitcherButton({super.key, this.compact = false, this.textColor});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLocale>(
      valueListenable: AppLanguage.instance.localeNotifier,
      builder: (context, locale, _) {
        final isVi = locale == AppLocale.vi;

        return InkWell(
          onTap: () => AppLanguage.instance.toggle(),
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12, vertical: compact ? 6 : 7),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFCBD5E1), width: 1),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 4, offset: const Offset(0, 1)),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(isVi ? '🇻🇳' : '🇬🇧', style: const TextStyle(fontSize: 14)),
                const SizedBox(width: 6),
                Text(
                  isVi ? 'VI' : 'EN',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: textColor ?? const Color(0xFF033877),
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.swap_horiz_rounded, size: 14, color: textColor ?? const Color(0xFF64748B)),
              ],
            ),
          ),
        );
      },
    );
  }
}
