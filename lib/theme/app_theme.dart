import 'package:material_ui/material_ui.dart';

/// Color tokens matching the StrideWise prototype palette.
abstract final class AppColors {
  static const primary = Color(0xFF10B981);
  static const primaryDark = Color(0xFF059669);
  static const primaryDeep = Color(0xFF047857);
  static const primaryLight = Color(0xFF34D399);
  static const primarySoft = Color(0xFFECFDF5);
  static const primaryMint = Color(0xFFDFF9EF);
  static const primaryBorder = Color(0xFFA7F3D0);
  static const primaryBorderLight = Color(0xFFD1FAE5);
  static const primaryGlow = Color(0xFF6EE7B7);

  static const navy = Color(0xFF0F172A);
  static const navyMid = Color(0xFF1E293B);
  static const navyHeroEnd = Color(0xFF162A43);
  static const navyDarkest = Color(0xFF020617);

  static const canvas = Color(0xFFF8FAFC);
  static const surfaceMuted = Color(0xFFF1F5F9);
  static const segmentedBg = Color(0xFFE9EEF3);
  static const mapBg = Color(0xFFE8EDF1);
  static const border = Color(0xFFE2E8F0);
  static const borderSoft = Color(0xFFEDF2F7);
  static const slate300 = Color(0xFFCBD5E1);
  static const slate400 = Color(0xFF94A3B8);
  static const slate500 = Color(0xFF64748B);
  static const slate600 = Color(0xFF475569);
  static const slate700 = Color(0xFF334155);

  static const blue = Color(0xFF3B82F6);
  static const blueSoft = Color(0xFFEFF6FF);
  static const blueLight = Color(0xFF93C5FD);
  static const blueDeep = Color(0xFF1E3A8A);

  static const orange = Color(0xFFF97316);
  static const orangeLight = Color(0xFFFB923C);
  static const orangeDark = Color(0xFFEA580C);
  static const orangeSoft = Color(0xFFFFF7ED);

  static const danger = Color(0xFFEF4444);
  static const dangerBorder = Color(0xFFFECACA);
}

/// Application ThemeData for StrideWise.
abstract final class AppTheme {
  static ThemeData get light {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.canvas,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        primary: AppColors.primary,
        secondary: AppColors.orange,
        surface: Colors.white,
        error: AppColors.danger,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.navy,
        displayColor: AppColors.navy,
      ),
      dividerColor: AppColors.border,
      splashFactory: InkRipple.splashFactory,
    );
  }
}
