import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reellog/core/constants/reel_emblems.dart';
import 'package:reellog/core/theme/poster_print_filter.dart';
import 'package:reellog/core/theme/reel_palette.dart';
import 'package:reellog/core/theme/reel_theme.dart';
import 'package:reellog/core/theme/reel_theme_type.dart';
import 'package:reellog/core/theme/theme_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('ReelPalette prototype.html colors', () {
    test('Rusty dark & light match final prototype.html tokens', () {
      const dark = ReelPalette.rustyDark;
      expect(dark.bg, const Color(0xFF111618));
      expect(dark.surface, const Color(0xFF182224));
      expect(dark.paper, const Color(0xFFEAE5DA));
      expect(dark.accent, const Color(0xFFA82820));
      expect(dark.secondary, const Color(0xFF2E5254));
      expect(dark.bronze, const Color(0xFFA68C63));
      expect(dark.isDark, isTrue);

      const light = ReelPalette.rustyLight;
      expect(light.bg, const Color(0xFFEAE5DA));
      expect(light.ink, const Color(0xFF13191B));
      expect(light.accent, const Color(0xFFA82820));
      expect(light.isDark, isFalse);
    });

    test('Cobalt dark & light match final prototype.html tokens', () {
      const dark = ReelPalette.cobaltDark;
      expect(dark.bg, const Color(0xFF0D111C));
      expect(dark.surface, const Color(0xFF151C2E));
      expect(dark.paper, const Color(0xFFE8EBF0));
      expect(dark.accent, const Color(0xFF1E40AF));
      expect(dark.secondary, const Color(0xFFB91C1C));

      const light = ReelPalette.cobaltLight;
      expect(light.bg, const Color(0xFFE8EBF0));
      expect(light.accent, const Color(0xFF1E40AF));
    });

    test('Silent dark & light match final prototype.html tokens', () {
      const dark = ReelPalette.silentDark;
      expect(dark.bg, const Color(0xFF121212));
      expect(dark.surface, const Color(0xFF1E1E1E));
      expect(dark.paper, const Color(0xFFE6E3DC));
      expect(dark.accent, const Color(0xFF9E2A2B));
      expect(dark.secondary, const Color(0xFF5E5B55));

      const light = ReelPalette.silentLight;
      expect(light.bg, const Color(0xFFE6E3DC));
      expect(light.accent, const Color(0xFF9E2A2B));
    });

    test('lerp and ThemeData extension attachment work for all 6 combos', () {
      for (final type in ReelThemeType.values) {
        for (final brightness in Brightness.values) {
          final theme = ReelTheme.build(
            themeType: type,
            brightness: brightness,
          );
          final ext = theme.extension<ReelPalette>();
          expect(ext, isNotNull);
          expect(ext, equals(ReelPalette.resolve(type, brightness)));
        }
      }

      final mid = ReelPalette.rustyDark.lerp(ReelPalette.cobaltLight, 0.5);
      expect(mid.themeType, ReelThemeType.cobalt);
      expect(mid.lilyStrokeWidth, closeTo(1.55, 0.001));
    });
  });

  group('PosterPrintFilter & ReelEmblems', () {
    test('5x4 color matrix has 20 finite values for every theme', () {
      for (final type in ReelThemeType.values) {
        final palette = ReelPalette.resolve(type, Brightness.dark);
        final matrix = PosterPrintFilter.matrixFor(palette);
        expect(matrix.length, 20);
        expect(matrix.every((v) => v.isFinite), isTrue);
      }
    });

    test('10 title emblems match SPEC and render valid SVG', () {
      expect(ReelEmblems.all.length, 10);
      for (final emblem in ReelEmblems.all) {
        final svg = emblem.buildSvg(ReelPalette.rustyDark.accent);
        expect(svg, contains('<svg'));
        expect(svg, contains('#a82820'));
      }
    });
  });

  group('AppearanceController', () {
    test('defaults to dark mode + rusty theme and persists changes', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
      );
      addTearDown(container.dispose);

      final initial = container.read(appearanceControllerProvider);
      expect(initial.themeType, ReelThemeType.rusty);
      expect(initial.themeMode, ThemeMode.dark);
      expect(initial.posterPrintFilter, isFalse);
      expect(initial.manualClapper, isFalse);

      final notifier = container.read(appearanceControllerProvider.notifier);
      await notifier.setThemeType(ReelThemeType.cobalt);
      await notifier.setThemeMode(ThemeMode.light);
      await notifier.setPosterPrintFilter(true);
      await notifier.setGlobalEmblem('lunar');
      await notifier.setManualClapper(true);

      final updated = container.read(appearanceControllerProvider);
      expect(updated.themeType, ReelThemeType.cobalt);
      expect(updated.themeMode, ThemeMode.light);
      expect(updated.posterPrintFilter, isTrue);
      expect(updated.globalEmblemId, 'lunar');
      expect(updated.manualClapper, isTrue);

      final reloadedContainer = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
      );
      addTearDown(reloadedContainer.dispose);
      final reloaded = reloadedContainer.read(appearanceControllerProvider);
      expect(reloaded.themeType, ReelThemeType.cobalt);
      expect(reloaded.themeMode, ThemeMode.light);
      expect(reloaded.posterPrintFilter, isTrue);
      expect(reloaded.globalEmblemId, 'lunar');
      expect(reloaded.manualClapper, isTrue);
    });
  });
}
