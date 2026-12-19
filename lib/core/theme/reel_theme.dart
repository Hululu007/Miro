import 'package:material_ui/material_ui.dart';

import 'reel_palette.dart';
import 'reel_theme_type.dart';

/// 构造放映室 ReelLog 专属 ThemeData（零廉价光晕、锐利版画边界、平涂高反差）
class ReelTheme {
  const ReelTheme._();

  static ThemeData build({
    required ReelThemeType themeType,
    required Brightness brightness,
  }) {
    final palette = ReelPalette.resolve(themeType, brightness);
    final isDark = brightness == Brightness.dark;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: palette.accent,
      onPrimary: palette.paper,
      secondary: palette.secondary,
      onSecondary: palette.paper,
      error: palette.accent,
      onError: palette.paper,
      surface: palette.surface,
      onSurface: palette.text,
      surfaceContainerLowest: palette.ink,
      surfaceContainerLow: palette.bg,
      surfaceContainer: palette.surfaceAlt,
      surfaceContainerHigh: palette.surface,
      surfaceContainerHighest: palette.surface,
      outline: palette.borderStrong,
      outlineVariant: palette.line,
      shadow: palette.shadowHard,
      inverseSurface: palette.paper,
      onInverseSurface: palette.ink,
      inversePrimary: palette.bronze,
    );

    final baseText = isDark
        ? Typography.whiteMountainView
        : Typography.blackMountainView;

    final textTheme = baseText
        .apply(bodyColor: palette.text, displayColor: palette.text)
        .copyWith(
          headlineLarge: TextStyle(
            color: palette.text,
            fontSize: 28,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            height: 1.2,
          ),
          headlineMedium: TextStyle(
            color: palette.text,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            height: 1.25,
          ),
          titleLarge: TextStyle(
            color: palette.text,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
          titleMedium: TextStyle(
            color: palette.text,
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
          ),
          bodyLarge: TextStyle(color: palette.text, fontSize: 15, height: 1.5),
          bodyMedium: TextStyle(
            color: palette.text,
            fontSize: 13,
            height: 1.45,
          ),
          bodySmall: TextStyle(
            color: palette.textMuted,
            fontSize: 12,
            height: 1.4,
          ),
          labelLarge: TextStyle(
            color: palette.text,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
          ),
          labelSmall: TextStyle(
            color: palette.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
          ),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.bg,
      canvasColor: palette.bg,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: palette.line,
      dividerColor: palette.line,
      dividerTheme: DividerThemeData(
        color: palette.line,
        thickness: 1,
        space: 1,
      ),
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: palette.bg,
        foregroundColor: palette.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
          side: BorderSide(color: palette.borderStrong, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.accent,
          foregroundColor: palette.paper,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.text,
          side: BorderSide(color: palette.borderStrong, width: 1.2),
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceAlt,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: palette.borderStrong),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: palette.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: palette.accent, width: 1.5),
        ),
        hintStyle: TextStyle(color: palette.textMuted, fontSize: 13),
      ),
      extensions: <ThemeExtension<dynamic>>[palette],
    );
  }
}
