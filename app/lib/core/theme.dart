import 'package:material_ui/material_ui.dart';

/// Gol-Be-Gol v2 visual identity: "Premium Dark" — deep black surfaces with
/// one neon green accent, generous rounding, soft borders. The light theme
/// keeps the same identity on white. Original design, flat colors.
abstract final class GColors {
  /// Neon green accent (dark theme primary / highlights).
  static const neon = Color(0xFF00E65C);
  static const neonSoft = Color(0xFF39FF88);

  /// Deeper green for light surfaces (contrast on white).
  static const green = Color(0xFF00A651);
  static const greenDark = Color(0xFF007A3D);
  static const greenSoftDark = Color(0xFF0A2E1A);
  static const greenSoftLight = Color(0xFFDFF7E8);
  static const liveRed = Color(0xFFFF3B47);
  static const amber = Color(0xFFF5A623);
  static const gold = Color(0xFFFFC531);

  static const darkBg = Color(0xFF050807);
  static const darkSurface = Color(0xFF0D120F);
  static const darkSurface2 = Color(0xFF161D18);
  static const darkBorder = Color(0xFF223028);
  static const darkMuted = Color(0xFF93A89A);

  static const lightBg = Color(0xFFF2F7F3);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurface2 = Color(0xFFE8F1EA);
  static const lightBorder = Color(0xFFD5E3D8);
  static const lightMuted = Color(0xFF54655A);
}

ThemeData golTheme({required bool dark}) {
  final scheme = dark
      ? const ColorScheme.dark(
          primary: GColors.neon,
          onPrimary: Color(0xFF02150A),
          secondary: GColors.neon,
          onSecondary: Color(0xFF02150A),
          surface: GColors.darkSurface,
          onSurface: Colors.white,
          error: GColors.liveRed,
        )
      : const ColorScheme.light(
          primary: GColors.greenDark,
          onPrimary: Colors.white,
          secondary: GColors.green,
          surface: GColors.lightSurface,
          onSurface: Color(0xFF0B140E),
          error: GColors.liveRed,
        );
  final bg = dark ? GColors.darkBg : GColors.lightBg;
  final border = dark ? GColors.darkBorder : GColors.lightBorder;
  final muted = dark ? GColors.darkMuted : GColors.lightMuted;
  final accent = dark ? GColors.neon : GColors.greenDark;

  return ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    fontFamily: 'Vazirmatn',
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Vazirmatn',
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: border),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: dark ? GColors.darkSurface2 : GColors.lightSurface2,
      selectedColor: accent,
      labelStyle: TextStyle(fontFamily: 'Vazirmatn', color: scheme.onSurface),
      secondaryLabelStyle: TextStyle(
        fontFamily: 'Vazirmatn',
        color: dark ? const Color(0xFF02150A) : Colors.white,
        fontWeight: FontWeight.w700,
      ),
      side: BorderSide(color: border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      showCheckmark: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? const Color(0xFF090D0A) : scheme.surface,
      indicatorColor: dark ? GColors.greenSoftDark : GColors.greenSoftLight,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: 'Vazirmatn',
          fontSize: 11.5,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? accent : muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? accent : muted,
        ),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: accent,
      unselectedLabelColor: muted,
      indicatorColor: accent,
      indicatorSize: TabBarIndicatorSize.label,
      dividerColor: border,
      labelStyle: const TextStyle(
        fontFamily: 'Vazirmatn',
        fontWeight: FontWeight.w700,
        fontSize: 13.5,
      ),
      unselectedLabelStyle: const TextStyle(
        fontFamily: 'Vazirmatn',
        fontWeight: FontWeight.w500,
        fontSize: 13.5,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: dark ? const Color(0xFF02150A) : Colors.white,
        textStyle: const TextStyle(
          fontFamily: 'Vazirmatn',
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? GColors.darkSurface2 : GColors.lightSurface2,
      hintStyle: TextStyle(fontFamily: 'Vazirmatn', color: muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: accent, width: 1.6),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? accent
            : (dark ? GColors.darkSurface2 : GColors.lightBorder),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontFamily: 'Vazirmatn'),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    ),
    dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: dark ? GColors.darkSurface2 : const Color(0xFF12271A),
      contentTextStyle: const TextStyle(
        fontFamily: 'Vazirmatn',
        color: Colors.white,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      behavior: SnackBarBehavior.floating,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
    ),
    textTheme: TextTheme(
      bodyMedium: TextStyle(
        fontFamily: 'Vazirmatn',
        color: scheme.onSurface,
        height: 1.45,
      ),
      bodySmall: TextStyle(fontFamily: 'Vazirmatn', color: muted, height: 1.4),
      titleMedium: TextStyle(
        fontFamily: 'Vazirmatn',
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
        fontSize: 16,
      ),
      titleSmall: TextStyle(
        fontFamily: 'Vazirmatn',
        color: scheme.onSurface,
        fontWeight: FontWeight.w600,
        fontSize: 14,
      ),
    ),
  );
}

/// Convenience accessors used across the UI.
extension GolThemeX on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get muted => isDark ? GColors.darkMuted : GColors.lightMuted;
  Color get border => isDark ? GColors.darkBorder : GColors.lightBorder;
  Color get surface2 => isDark ? GColors.darkSurface2 : GColors.lightSurface2;
  Color get greenSoft =>
      isDark ? GColors.greenSoftDark : GColors.greenSoftLight;

  /// Accent readable as text/icon on the current background.
  Color get accentText => isDark ? GColors.neon : GColors.greenDark;

  /// Filled accent surface (buttons, selected chips).
  Color get accentFill => isDark ? GColors.neon : GColors.green;
  Color get onAccentFill => isDark ? const Color(0xFF02150A) : Colors.white;
}
