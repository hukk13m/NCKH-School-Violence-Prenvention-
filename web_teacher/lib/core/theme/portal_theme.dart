import 'package:flutter/material.dart';

/// Bảng màu và quy chuẩn giao diện cho Cổng SVPS UEL theo đúng mẫu 1022 TP.HCM
/// (banner navy `#032068`, card header `#12488E`, sidebar header `#2185E5`, nút chính `#1565C0`, nền trắng `#FFFFFF`).
class PortalColors {
  PortalColors._();

  static const Color navyDark = Color(0xFF032068);
  static const Color navy = Color(0xFF0D428A);
  static const Color cardHeaderNavy = Color(0xFF12488E);
  static const Color ctaBannerBlue = Color(0xFF0B2E7A);
  static const Color royalBlue = Color(0xFF145ECC);
  static const Color primaryBlue = Color(0xFF1565C0);
  static const Color primaryBlueHover = Color(0xFF11529E);
  static const Color sidebarHeaderBlue = Color(0xFF2185E5);
  static const Color navSurface = Color(0xFFF4F7FB);
  static const Color navBorder = Color(0xFFE5EBF3);
  static const Color filterSurface = Color(0xFFF4F5F7);
  static const Color filterBorder = Color(0xFFD6DAE1);
  static const Color inversePrimary = Color(0xFFACC7FF);
  static const Color skyTint = Color(0xFFEEF5FF);
  static const Color secondaryContainer = Color(0xFFE8F2FF);
  static const Color skyBorder = Color(0xFFCFE2FF);

  static const Color canvas = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceLow = Color(0xFFF8F9FB);
  static const Color border = Color(0xFFDFE4EC);
  static const Color cardBorder = Color(0xFFE5E7EB);
  static const Color divider = Color(0xFFEDF0F5);

  static const Color textPrimary = Color(0xFF212529);
  static const Color textDark = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF4B5563);
  static const Color textMuted = Color(0xFF6B7280);

  static const Color sosRed = Color(0xFFBA1A1A);
  static const Color sosRedDark = Color(0xFF93000A);
  static const Color sosBg = Color(0xFFFFDAD6);
  static const Color sosBorder = Color(0xFFFFB4AB);

  static const Color warningAmber = Color(0xFFF59E0B);
  static const Color warningCream = Color(0xFFFDF2BE);
  static const Color warningCreamBorder = Color(0xFFF2E296);
  static const Color warningOrange = Color(0xFFE85D26);
  static const Color warningBg = Color(0xFFFEF3C7);

  static const Color successGreen = Color(0xFF22C55E);
  static const Color successBg = Color(0xFFE8F8EE);
  static const Color infoBlue = Color(0xFF2196F3);
  static const Color infoBg = Color(0xFFEAF4FF);
}

class PortalTheme {
  PortalTheme._();

  static const String fontFamily = 'OpenSans';

  static ThemeData buildThemeData() {
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      textTheme: Typography.material2021().black.apply(
            fontFamily: fontFamily,
            bodyColor: PortalColors.textPrimary,
            displayColor: PortalColors.textPrimary,
          ),
      colorScheme: ColorScheme.fromSeed(
        seedColor: PortalColors.navy,
        primary: PortalColors.navy,
        secondary: PortalColors.primaryBlue,
        error: PortalColors.sosRed,
        surface: PortalColors.surface,
      ),
      scaffoldBackgroundColor: PortalColors.canvas,
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: PortalColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: PortalColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: PortalColors.primaryBlue, width: 1.6),
        ),
      ),
      cardTheme: CardThemeData(
        color: PortalColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: PortalColors.border),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: PortalColors.navy,
          foregroundColor: Colors.white,
          elevation: 0,
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
    return base;
  }

  static BoxDecoration cardDecoration({Color? borderColor, Color? color}) {
    return BoxDecoration(
      color: color ?? PortalColors.surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: borderColor ?? PortalColors.border),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF0F172A).withValues(alpha: 0.03),
          blurRadius: 10,
          offset: const Offset(0, 3),
        ),
      ],
    );
  }
}
