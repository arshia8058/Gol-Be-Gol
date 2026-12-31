import 'package:material_ui/material_ui.dart';

/// Gol-Be-Gol visual identity: near-black surfaces, one grass green, white
/// text. Flat colors, generous rounding, no gradients or glow.
abstract final class GColors {
  static const green = Color(0xFF16A34A);
  static const greenDark = Color(0xFF15803D);
  static const greenSoftDark = Color(0xFF12271A);
  static const greenSoftLight = Color(0xFFE3F2E7);
  static const liveRed = Color(0xFFDC2626);
  static const amber = Color(0xFFD97706);

  static const darkBg = Color(0xFF0B0F0C);
  static const darkSurface = Color(0xFF151A16);
  static const darkSurface2 = Color(0xFF1D241E);
  static const darkBorder = Color(0xFF283028);
  static const darkMuted = Color(0xFF9DB3A4);

  static const lightBg = Color(0xFFF4F7F4);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurface2 = Color(0xFFEDF2ED);
  static const lightBorder = Color(0xFFDCE5DC);
  static const lightMuted = Color(0xFF5B6B5E);
}

ThemeData golTheme({required bool dark}) {
  final scheme = dark
      ? const ColorScheme.dark(
          primary: GColors.green,
          onPrimary: Colors.white,
          secondary: GColors.green,
          surface: GColors.darkSurface,
          onSurface: Colors.white,
          error: GColors.liveRed,
        )
      : const ColorScheme.light(
          primary: GColors.greenDark,
          onPrimary: Colors.white,
          secondary: GColors.greenDark,
          surface: GColors.lightSurface,
          onSurface: Color(0xFF10160F),
          error: GColors.liveRed,
        );
  final bg = dark ? GColors.darkBg : GColors.lightBg;
  final border = dark ? GColors.darkBorder : GColors.lightBorder;
  final muted = dark ? GColors.darkMuted : GColors.lightMuted;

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
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: border),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: dark ? GColors.darkSurface2 : GColors.lightSurface2,
      selectedColor: GColors.green,
      labelStyle: TextStyle(fontFamily: 'Vazirmatn', color: scheme.onSurface),
      secondaryLabelStyle: const TextStyle(
        fontFamily: 'Vazirmatn',
        color: Colors.white,
      ),
      side: BorderSide(color: border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      showCheckmark: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: dark ? GColors.greenSoftDark : GColors.greenSoftLight,
      elevation: 0,
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(
          fontFamily: 'Vazirmatn',
          fontSize: 12,
          color: scheme.onSurface,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? (dark ? const Color(0xFF4ADE80) : GColors.greenDark)
              : muted,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? GColors.darkSurface2 : GColors.lightSurface2,
      hintStyle: TextStyle(fontFamily: 'Vazirmatn', color: muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: GColors.green, width: 1.6),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? GColors.green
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
  Color get accentText => isDark ? const Color(0xFF4ADE80) : GColors.greenDark;
}
