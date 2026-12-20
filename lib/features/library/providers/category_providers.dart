import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/theme_controller.dart';
import '../../../data/db/models/db_enums.dart';

/// 用户自定义分区（与内置四类合并），持久化在本地偏好
class MediaCategoryController extends Notifier<List<String>> {
  static const String _key = 'reel_custom_categories';

  @override
  List<String> build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return prefs.getStringList(_key) ?? const <String>[];
  }

  Future<void> add(String raw) async {
    final name = raw.trim();
    if (name.isEmpty || name == '全部') return;
    if (state.contains(name) || _defaults.contains(name)) return;
    final next = <String>[...state, name];
    await ref.read(sharedPreferencesProvider).setStringList(_key, next);
    state = next;
  }

  Future<void> remove(String name) async {
    if (!state.contains(name)) return;
    final next = state.where((c) => c != name).toList(growable: false);
    await ref.read(sharedPreferencesProvider).setStringList(_key, next);
    state = next;
  }

  static const List<String> _defaults = <String>[
    MediaCategories.animeJp,
    MediaCategories.animeUs,
    MediaCategories.dramaCn,
    MediaCategories.movie,
  ];
}

final customCategoriesProvider =
    NotifierProvider<MediaCategoryController, List<String>>(
      MediaCategoryController.new,
    );

/// 全部分区：内置四类 + 自定义
final mediaCategoriesProvider = Provider<List<String>>((ref) {
  final custom = ref.watch(customCategoriesProvider);
  const defaults = <String>[
    MediaCategories.animeJp,
    MediaCategories.animeUs,
    MediaCategories.dramaCn,
    MediaCategories.movie,
  ];
  return <String>[...defaults, ...custom.where((c) => !defaults.contains(c))];
});
