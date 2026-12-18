import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'reel_theme_type.dart';

/// SharedPreferences Provider（应用启动时在 ProviderScope 中覆写）
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider must be overridden at app startup.',
  );
});

/// 放映室全局外观与交互偏好状态（默认：夜间模式 + 锈湖朱墨）
@immutable
class ReelAppearanceState {
  const ReelAppearanceState({
    this.themeType = ReelThemeType.rusty,
    this.themeMode = ThemeMode.dark,
    this.posterPrintFilter = false,
    this.globalEmblemId,
    this.manualClapper = false,
  });

  final ReelThemeType themeType;
  final ThemeMode themeMode;
  final bool posterPrintFilter;

  /// null 表示按作品自动分配；非空则全局统一使用该徽标 ID
  final String? globalEmblemId;

  /// 手动打板模式：开启后需用户点击/下滑场记板打板条才正式开播
  final bool manualClapper;

  bool get isDarkMode => themeMode != ThemeMode.light;

  ReelAppearanceState copyWith({
    ReelThemeType? themeType,
    ThemeMode? themeMode,
    bool? posterPrintFilter,
    String? globalEmblemId,
    bool clearGlobalEmblem = false,
    bool? manualClapper,
  }) {
    return ReelAppearanceState(
      themeType: themeType ?? this.themeType,
      themeMode: themeMode ?? this.themeMode,
      posterPrintFilter: posterPrintFilter ?? this.posterPrintFilter,
      globalEmblemId: clearGlobalEmblem
          ? null
          : (globalEmblemId ?? this.globalEmblemId),
      manualClapper: manualClapper ?? this.manualClapper,
    );
  }
}

class AppearanceController extends Notifier<ReelAppearanceState> {
  static const _kThemeKey = 'reellog.appearance.theme_type';
  static const _kModeKey = 'reellog.appearance.theme_mode';
  static const _kPrintFilterKey = 'reellog.appearance.poster_print_filter';
  static const _kGlobalEmblemKey = 'reellog.appearance.global_emblem';
  static const _kManualClapperKey = 'reellog.appearance.manual_clapper';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  ReelAppearanceState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final themeType = ReelThemeType.fromStorageKey(prefs.getString(_kThemeKey));
    final modeStr = prefs.getString(_kModeKey);
    final themeMode = switch (modeStr) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark, // 默认夜间模式
    };
    final printFilter = prefs.getBool(_kPrintFilterKey) ?? false;
    final globalEmblem = prefs.getString(_kGlobalEmblemKey);
    final manualClapper = prefs.getBool(_kManualClapperKey) ?? false;

    return ReelAppearanceState(
      themeType: themeType,
      themeMode: themeMode,
      posterPrintFilter: printFilter,
      globalEmblemId: (globalEmblem == null || globalEmblem.isEmpty)
          ? null
          : globalEmblem,
      manualClapper: manualClapper,
    );
  }

  Future<void> setThemeType(ReelThemeType type) async {
    state = state.copyWith(themeType: type);
    await _prefs.setString(_kThemeKey, type.storageKey);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    final raw = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
      ThemeMode.dark => 'dark',
    };
    await _prefs.setString(_kModeKey, raw);
  }

  Future<void> toggleDarkLight() async {
    final next = state.themeMode == ThemeMode.light
        ? ThemeMode.dark
        : ThemeMode.light;
    await setThemeMode(next);
  }

  Future<void> setPosterPrintFilter(bool enabled) async {
    state = state.copyWith(posterPrintFilter: enabled);
    await _prefs.setBool(_kPrintFilterKey, enabled);
  }

  Future<void> setGlobalEmblem(String? emblemId) async {
    if (emblemId == null || emblemId.isEmpty) {
      state = state.copyWith(clearGlobalEmblem: true);
      await _prefs.remove(_kGlobalEmblemKey);
    } else {
      state = state.copyWith(globalEmblemId: emblemId);
      await _prefs.setString(_kGlobalEmblemKey, emblemId);
    }
  }

  Future<void> setManualClapper(bool enabled) async {
    state = state.copyWith(manualClapper: enabled);
    await _prefs.setBool(_kManualClapperKey, enabled);
  }
}

final appearanceControllerProvider =
    NotifierProvider<AppearanceController, ReelAppearanceState>(
      AppearanceController.new,
    );
