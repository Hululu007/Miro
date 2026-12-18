import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import 'reel_theme_type.dart';

/// 放映室 ReelLog 日夜双态 × 三套版画色系主题扩展
///
/// 以最终版 docs/prototype.html 的 CSS 变量为视觉权威，确保日夜双态与三套版画色系
/// 精准还原高反差平涂色块、锐利标尺线与剧场版画质感。
@immutable
class ReelPalette extends ThemeExtension<ReelPalette> {
  const ReelPalette({
    required this.themeType,
    required this.brightness,
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.homeUpper,
    required this.homeLower,
    required this.ink,
    required this.paper,
    required this.text,
    required this.textMuted,
    required this.accent,
    required this.secondary,
    required this.bronze,
    required this.line,
    required this.borderStrong,
    required this.shadowHard,
    required this.navBg,
    required this.navBorder,
    required this.navInactive,
    required this.navHover,
    required this.lilyPetalLight,
    required this.lilyPetalMid,
    required this.lilyStroke,
    required this.lilyStrokeWidth,
  });

  final ReelThemeType themeType;
  final Brightness brightness;

  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color homeUpper;
  final Color homeLower;
  final Color ink;
  final Color paper;
  final Color text;
  final Color textMuted;
  final Color accent;
  final Color secondary;
  final Color bronze;
  final Color line;
  final Color borderStrong;
  final Color shadowHard;
  final Color navBg;
  final Color navBorder;
  final Color navInactive;
  final Color navHover;
  final Color lilyPetalLight;
  final Color lilyPetalMid;
  final Color lilyStroke;
  final double lilyStrokeWidth;

  bool get isDark => brightness == Brightness.dark;

  // =========================================================================
  // 主题一：锈湖朱墨 (Rusty — 默认) — 严格对齐 docs/prototype.html
  // =========================================================================
  static const ReelPalette rustyDark = ReelPalette(
    themeType: ReelThemeType.rusty,
    brightness: Brightness.dark,
    bg: Color(0xFF111618),
    surface: Color(0xFF182224),
    surfaceAlt: Color(0xFF131B1D),
    homeUpper: Color(0xFF111618),
    homeLower: Color(0xFF111618),
    ink: Color(0xFF0E1315),
    paper: Color(0xFFEAE5DA),
    text: Color(0xFFEAE5DA),
    textMuted: Color(0xFF96A3A0),
    accent: Color(0xFFA82820),
    secondary: Color(0xFF2E5254),
    bronze: Color(0xFFA68C63),
    line: Color(0x29EAE5DA),
    borderStrong: Color(0x47EAE5DA),
    shadowHard: Color(0xA6000000),
    navBg: Color(0xFF0D1214),
    navBorder: Color(0x6BA68C63),
    navInactive: Color(0x73EAE5DA),
    navHover: Color(0xFFEAE5DA),
    lilyPetalLight: Color(0xFFEAE5DA),
    lilyPetalMid: Color(0xFFD8D2C5),
    lilyStroke: Color(0xFF0E1315),
    lilyStrokeWidth: 1.3,
  );

  static const ReelPalette rustyLight = ReelPalette(
    themeType: ReelThemeType.rusty,
    brightness: Brightness.light,
    bg: Color(0xFFEAE5DA),
    surface: Color(0xFFF2EDE2),
    surfaceAlt: Color(0xFFE2DCD0),
    homeUpper: Color(0xFFEAE5DA),
    homeLower: Color(0xFFEAE5DA),
    ink: Color(0xFF13191B),
    paper: Color(0xFFEAE5DA),
    text: Color(0xFF13191B),
    textMuted: Color(0xFF525D5E),
    accent: Color(0xFFA82820),
    secondary: Color(0xFF2E5254),
    bronze: Color(0xFF8E734B),
    line: Color(0x3813191B),
    borderStrong: Color(0xFF13191B),
    shadowHard: Color(0xFF13191B),
    navBg: Color(0xFFEAE5DA),
    navBorder: Color(0x4713191B),
    navInactive: Color(0x7513191B),
    navHover: Color(0xFF13191B),
    lilyPetalLight: Color(0xFFFFFFFF),
    lilyPetalMid: Color(0xFFF6F2E8),
    lilyStroke: Color(0xFF13191B),
    lilyStrokeWidth: 1.8,
  );

  // =========================================================================
  // 主题二：先锋钴蓝 (Cobalt) — 严格对齐 docs/prototype.html
  // =========================================================================
  static const ReelPalette cobaltDark = ReelPalette(
    themeType: ReelThemeType.cobalt,
    brightness: Brightness.dark,
    bg: Color(0xFF0D111C),
    surface: Color(0xFF151C2E),
    surfaceAlt: Color(0xFF101624),
    homeUpper: Color(0xFF0D111C),
    homeLower: Color(0xFF0D111C),
    ink: Color(0xFF090C14),
    paper: Color(0xFFE8EBF0),
    text: Color(0xFFE8EBF0),
    textMuted: Color(0xFF8E9AC2),
    accent: Color(0xFF1E40AF),
    secondary: Color(0xFFB91C1C),
    bronze: Color(0xFF7A86A8),
    line: Color(0x29E8EBF0),
    borderStrong: Color(0x47E8EBF0),
    shadowHard: Color(0xB8000000),
    navBg: Color(0xFF080B12),
    navBorder: Color(0x617A86A8),
    navInactive: Color(0x73E8EBF0),
    navHover: Color(0xFFE8EBF0),
    lilyPetalLight: Color(0xFFE8EBF0),
    lilyPetalMid: Color(0xFFCFD5E2),
    lilyStroke: Color(0xFF090C14),
    lilyStrokeWidth: 1.3,
  );

  static const ReelPalette cobaltLight = ReelPalette(
    themeType: ReelThemeType.cobalt,
    brightness: Brightness.light,
    bg: Color(0xFFE8EBF0),
    surface: Color(0xFFF2F4F8),
    surfaceAlt: Color(0xFFDDE2EA),
    homeUpper: Color(0xFFE8EBF0),
    homeLower: Color(0xFFE8EBF0),
    ink: Color(0xFF0D111C),
    paper: Color(0xFFE8EBF0),
    text: Color(0xFF0D111C),
    textMuted: Color(0xFF4B5568),
    accent: Color(0xFF1E40AF),
    secondary: Color(0xFFB91C1C),
    bronze: Color(0xFF5B6684),
    line: Color(0x330D111C),
    borderStrong: Color(0xFF0D111C),
    shadowHard: Color(0xFF0D111C),
    navBg: Color(0xFFE8EBF0),
    navBorder: Color(0x420D111C),
    navInactive: Color(0x750D111C),
    navHover: Color(0xFF0D111C),
    lilyPetalLight: Color(0xFFFFFFFF),
    lilyPetalMid: Color(0xFFF3F5FA),
    lilyStroke: Color(0xFF0D111C),
    lilyStrokeWidth: 1.8,
  );

  // =========================================================================
  // 主题三：暗房默片 (Silent) — 严格对齐 docs/prototype.html
  // =========================================================================
  static const ReelPalette silentDark = ReelPalette(
    themeType: ReelThemeType.silent,
    brightness: Brightness.dark,
    bg: Color(0xFF121212),
    surface: Color(0xFF1E1E1E),
    surfaceAlt: Color(0xFF171717),
    homeUpper: Color(0xFF121212),
    homeLower: Color(0xFF121212),
    ink: Color(0xFF0B0B0B),
    paper: Color(0xFFE6E3DC),
    text: Color(0xFFE6E3DC),
    textMuted: Color(0xFF9A9790),
    accent: Color(0xFF9E2A2B),
    secondary: Color(0xFF5E5B55),
    bronze: Color(0xFFA8A399),
    line: Color(0x29E6E3DC),
    borderStrong: Color(0x47E6E3DC),
    shadowHard: Color(0xB8000000),
    navBg: Color(0xFF0A0A0A),
    navBorder: Color(0x5CA8A399),
    navInactive: Color(0x73E6E3DC),
    navHover: Color(0xFFE6E3DC),
    lilyPetalLight: Color(0xFFE6E3DC),
    lilyPetalMid: Color(0xFFD0CCC3),
    lilyStroke: Color(0xFF0B0B0B),
    lilyStrokeWidth: 1.3,
  );

  static const ReelPalette silentLight = ReelPalette(
    themeType: ReelThemeType.silent,
    brightness: Brightness.light,
    bg: Color(0xFFE6E3DC),
    surface: Color(0xFFEFECE6),
    surfaceAlt: Color(0xFFDCD8D0),
    homeUpper: Color(0xFFE6E3DC),
    homeLower: Color(0xFFE6E3DC),
    ink: Color(0xFF121212),
    paper: Color(0xFFE6E3DC),
    text: Color(0xFF121212),
    textMuted: Color(0xFF5A5750),
    accent: Color(0xFF9E2A2B),
    secondary: Color(0xFF5E5B55),
    bronze: Color(0xFF76726A),
    line: Color(0x33121212),
    borderStrong: Color(0xFF121212),
    shadowHard: Color(0xFF121212),
    navBg: Color(0xFFE6E3DC),
    navBorder: Color(0x42121212),
    navInactive: Color(0x75121212),
    navHover: Color(0xFF121212),
    lilyPetalLight: Color(0xFFFFFFFF),
    lilyPetalMid: Color(0xFFF4F2EC),
    lilyStroke: Color(0xFF121212),
    lilyStrokeWidth: 1.8,
  );

  static ReelPalette resolve(ReelThemeType type, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return switch (type) {
      ReelThemeType.rusty => isDark ? rustyDark : rustyLight,
      ReelThemeType.cobalt => isDark ? cobaltDark : cobaltLight,
      ReelThemeType.silent => isDark ? silentDark : silentLight,
    };
  }

  @override
  ReelPalette copyWith({
    ReelThemeType? themeType,
    Brightness? brightness,
    Color? bg,
    Color? surface,
    Color? surfaceAlt,
    Color? homeUpper,
    Color? homeLower,
    Color? ink,
    Color? paper,
    Color? text,
    Color? textMuted,
    Color? accent,
    Color? secondary,
    Color? bronze,
    Color? line,
    Color? borderStrong,
    Color? shadowHard,
    Color? navBg,
    Color? navBorder,
    Color? navInactive,
    Color? navHover,
    Color? lilyPetalLight,
    Color? lilyPetalMid,
    Color? lilyStroke,
    double? lilyStrokeWidth,
  }) {
    return ReelPalette(
      themeType: themeType ?? this.themeType,
      brightness: brightness ?? this.brightness,
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      homeUpper: homeUpper ?? this.homeUpper,
      homeLower: homeLower ?? this.homeLower,
      ink: ink ?? this.ink,
      paper: paper ?? this.paper,
      text: text ?? this.text,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      secondary: secondary ?? this.secondary,
      bronze: bronze ?? this.bronze,
      line: line ?? this.line,
      borderStrong: borderStrong ?? this.borderStrong,
      shadowHard: shadowHard ?? this.shadowHard,
      navBg: navBg ?? this.navBg,
      navBorder: navBorder ?? this.navBorder,
      navInactive: navInactive ?? this.navInactive,
      navHover: navHover ?? this.navHover,
      lilyPetalLight: lilyPetalLight ?? this.lilyPetalLight,
      lilyPetalMid: lilyPetalMid ?? this.lilyPetalMid,
      lilyStroke: lilyStroke ?? this.lilyStroke,
      lilyStrokeWidth: lilyStrokeWidth ?? this.lilyStrokeWidth,
    );
  }

  @override
  ReelPalette lerp(covariant ThemeExtension<ReelPalette>? other, double t) {
    if (other is! ReelPalette) return this;
    return ReelPalette(
      themeType: t < 0.5 ? themeType : other.themeType,
      brightness: t < 0.5 ? brightness : other.brightness,
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      homeUpper: Color.lerp(homeUpper, other.homeUpper, t)!,
      homeLower: Color.lerp(homeLower, other.homeLower, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      paper: Color.lerp(paper, other.paper, t)!,
      text: Color.lerp(text, other.text, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      bronze: Color.lerp(bronze, other.bronze, t)!,
      line: Color.lerp(line, other.line, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      shadowHard: Color.lerp(shadowHard, other.shadowHard, t)!,
      navBg: Color.lerp(navBg, other.navBg, t)!,
      navBorder: Color.lerp(navBorder, other.navBorder, t)!,
      navInactive: Color.lerp(navInactive, other.navInactive, t)!,
      navHover: Color.lerp(navHover, other.navHover, t)!,
      lilyPetalLight: Color.lerp(lilyPetalLight, other.lilyPetalLight, t)!,
      lilyPetalMid: Color.lerp(lilyPetalMid, other.lilyPetalMid, t)!,
      lilyStroke: Color.lerp(lilyStroke, other.lilyStroke, t)!,
      lilyStrokeWidth: lerpDouble(lilyStrokeWidth, other.lilyStrokeWidth, t)!,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ReelPalette &&
        other.themeType == themeType &&
        other.brightness == brightness &&
        other.bg == bg &&
        other.surface == surface &&
        other.surfaceAlt == surfaceAlt &&
        other.homeUpper == homeUpper &&
        other.homeLower == homeLower &&
        other.ink == ink &&
        other.paper == paper &&
        other.text == text &&
        other.textMuted == textMuted &&
        other.accent == accent &&
        other.secondary == secondary &&
        other.bronze == bronze &&
        other.line == line &&
        other.borderStrong == borderStrong &&
        other.shadowHard == shadowHard &&
        other.navBg == navBg &&
        other.navBorder == navBorder &&
        other.navInactive == navInactive &&
        other.navHover == navHover &&
        other.lilyPetalLight == lilyPetalLight &&
        other.lilyPetalMid == lilyPetalMid &&
        other.lilyStroke == lilyStroke &&
        other.lilyStrokeWidth == lilyStrokeWidth;
  }

  @override
  int get hashCode => Object.hashAll([
    themeType,
    brightness,
    bg,
    surface,
    surfaceAlt,
    homeUpper,
    homeLower,
    ink,
    paper,
    text,
    textMuted,
    accent,
    secondary,
    bronze,
    line,
    borderStrong,
    shadowHard,
    navBg,
    navBorder,
    navInactive,
    navHover,
    lilyPetalLight,
    lilyPetalMid,
    lilyStroke,
    lilyStrokeWidth,
  ]);
}

extension ReelPaletteContextX on BuildContext {
  ReelPalette get reelPalette =>
      Theme.of(this).extension<ReelPalette>() ?? ReelPalette.rustyDark;
}
