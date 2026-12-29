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

/// Adaptive semantic colors for light and dark themes.
class StridePalette extends ThemeExtension<StridePalette> {
  const StridePalette({
    required this.isDark,
    required this.canvas,
    required this.surface,
    required this.surfaceMuted,
    required this.segmentedBg,
    required this.mapBg,
    required this.ink,
    required this.inkMuted,
    required this.inkSubtle,
    required this.border,
    required this.borderSoft,
    required this.softPrimary,
    required this.softBlue,
    required this.softOrange,
    required this.softDanger,
    required this.softDangerBorder,
    required this.primaryBorder,
    required this.heroStart,
    required this.heroEnd,
  });

  final bool isDark;
  final Color canvas;
  final Color surface;
  final Color surfaceMuted;
  final Color segmentedBg;
  final Color mapBg;
  final Color ink;
  final Color inkMuted;
  final Color inkSubtle;
  final Color border;
  final Color borderSoft;
  final Color softPrimary;
  final Color softBlue;
  final Color softOrange;
  final Color softDanger;
  final Color softDangerBorder;
  final Color primaryBorder;
  final Color heroStart;
  final Color heroEnd;

  static const light = StridePalette(
    isDark: false,
    canvas: AppColors.canvas,
    surface: Colors.white,
    surfaceMuted: AppColors.surfaceMuted,
    segmentedBg: AppColors.segmentedBg,
    mapBg: AppColors.mapBg,
    ink: AppColors.navy,
    inkMuted: AppColors.slate500,
    inkSubtle: AppColors.slate400,
    border: AppColors.border,
    borderSoft: AppColors.borderSoft,
    softPrimary: AppColors.primarySoft,
    softBlue: AppColors.blueSoft,
    softOrange: AppColors.orangeSoft,
    softDanger: Color(0xFFFEF2F2),
    softDangerBorder: AppColors.dangerBorder,
    primaryBorder: AppColors.primaryBorder,
    heroStart: AppColors.navy,
    heroEnd: AppColors.navyHeroEnd,
  );

  static const dark = StridePalette(
    isDark: true,
    canvas: Color(0xFF0B1120),
    surface: Color(0xFF131C2E),
    surfaceMuted: Color(0xFF1E293B),
    segmentedBg: Color(0xFF172033),
    mapBg: Color(0xFF162032),
    ink: Color(0xFFF8FAFC),
    inkMuted: Color(0xFF94A3B8),
    inkSubtle: Color(0xFF64748B),
    border: Color(0xFF243247),
    borderSoft: Color(0xFF1D293B),
    softPrimary: Color(0xFF0B2E26),
    softBlue: Color(0xFF13233F),
    softOrange: Color(0xFF2D1B10),
    softDanger: Color(0xFF2D1318),
    softDangerBorder: Color(0xFF7F1D1D),
    primaryBorder: Color(0xFF065F46),
    heroStart: Color(0xFF131E33),
    heroEnd: Color(0xFF1A2942),
  );

  static StridePalette of(BuildContext context) {
    return Theme.of(context).extension<StridePalette>() ?? light;
  }

  @override
  StridePalette copyWith({
    bool? isDark,
    Color? canvas,
    Color? surface,
    Color? surfaceMuted,
    Color? segmentedBg,
    Color? mapBg,
    Color? ink,
    Color? inkMuted,
    Color? inkSubtle,
    Color? border,
    Color? borderSoft,
    Color? softPrimary,
    Color? softBlue,
    Color? softOrange,
    Color? softDanger,
    Color? softDangerBorder,
    Color? primaryBorder,
    Color? heroStart,
    Color? heroEnd,
  }) {
    return StridePalette(
      isDark: isDark ?? this.isDark,
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      segmentedBg: segmentedBg ?? this.segmentedBg,
      mapBg: mapBg ?? this.mapBg,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      inkSubtle: inkSubtle ?? this.inkSubtle,
      border: border ?? this.border,
      borderSoft: borderSoft ?? this.borderSoft,
      softPrimary: softPrimary ?? this.softPrimary,
      softBlue: softBlue ?? this.softBlue,
      softOrange: softOrange ?? this.softOrange,
      softDanger: softDanger ?? this.softDanger,
      softDangerBorder: softDangerBorder ?? this.softDangerBorder,
      primaryBorder: primaryBorder ?? this.primaryBorder,
      heroStart: heroStart ?? this.heroStart,
      heroEnd: heroEnd ?? this.heroEnd,
    );
  }

  @override
  StridePalette lerp(covariant ThemeExtension<StridePalette>? other, double t) {
    if (other is! StridePalette) return this;
    return StridePalette(
      isDark: t < 0.5 ? isDark : other.isDark,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      segmentedBg: Color.lerp(segmentedBg, other.segmentedBg, t)!,
      mapBg: Color.lerp(mapBg, other.mapBg, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      inkSubtle: Color.lerp(inkSubtle, other.inkSubtle, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderSoft: Color.lerp(borderSoft, other.borderSoft, t)!,
      softPrimary: Color.lerp(softPrimary, other.softPrimary, t)!,
      softBlue: Color.lerp(softBlue, other.softBlue, t)!,
      softOrange: Color.lerp(softOrange, other.softOrange, t)!,
      softDanger: Color.lerp(softDanger, other.softDanger, t)!,
      softDangerBorder:
          Color.lerp(softDangerBorder, other.softDangerBorder, t)!,
      primaryBorder: Color.lerp(primaryBorder, other.primaryBorder, t)!,
      heroStart: Color.lerp(heroStart, other.heroStart, t)!,
      heroEnd: Color.lerp(heroEnd, other.heroEnd, t)!,
    );
  }
}

extension StrideThemeContext on BuildContext {
  StridePalette get colors => StridePalette.of(this);
}

/// Disables Material 3 overscroll stretch/glow animations across scrollables.
class NoStretchScrollBehavior extends MaterialScrollBehavior {
  const NoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}

/// Application ThemeData for StrideWise.
abstract final class AppTheme {
  static ThemeData get light {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: StridePalette.light.canvas,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        primary: AppColors.primary,
        secondary: AppColors.orange,
        surface: StridePalette.light.surface,
        error: AppColors.danger,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: StridePalette.light.ink,
        displayColor: StridePalette.light.ink,
      ),
      dividerColor: StridePalette.light.border,
      splashFactory: InkRipple.splashFactory,
      extensions: const [StridePalette.light],
    );
  }

  static ThemeData get dark {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: StridePalette.dark.canvas,
      colorScheme: ColorScheme.fromSeed(
        brightness: Brightness.dark,
        seedColor: AppColors.primary,
        primary: AppColors.primary,
        secondary: AppColors.orange,
        surface: StridePalette.dark.surface,
        error: AppColors.danger,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: StridePalette.dark.ink,
        displayColor: StridePalette.dark.ink,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: StridePalette.dark.surface,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: StridePalette.dark.surface,
      ),
      dividerColor: StridePalette.dark.border,
      splashFactory: InkRipple.splashFactory,
      extensions: const [StridePalette.dark],
    );
  }
}
