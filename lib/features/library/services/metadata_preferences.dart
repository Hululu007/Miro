import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/theme_controller.dart';

/// 影视详情 / 元数据检索的站点优先级（前面的先搜，没结果依次递补）
enum MetadataSourceSite {
  douban('豆瓣'),
  bilibili('B站'),
  bangumi('Bangumi'),
  tmdb('TMDB');

  const MetadataSourceSite(this.label);

  final String label;

  static MetadataSourceSite fromKey(String key) {
    return MetadataSourceSite.values.firstWhere(
      (e) => e.name == key,
      orElse: () => MetadataSourceSite.douban,
    );
  }
}

const List<MetadataSourceSite> kDefaultMetadataOrder = <MetadataSourceSite>[
  MetadataSourceSite.douban,
  MetadataSourceSite.bilibili,
  MetadataSourceSite.bangumi,
  MetadataSourceSite.tmdb,
];

const String _kOrderPrefsKey = 'metadata_source_order_v1';

final metadataSourceOrderProvider =
    NotifierProvider<MetadataSourceOrderController, List<MetadataSourceSite>>(
      MetadataSourceOrderController.new,
    );

class MetadataSourceOrderController extends Notifier<List<MetadataSourceSite>> {
  @override
  List<MetadataSourceSite> build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = prefs.getStringList(_kOrderPrefsKey);
    if (raw == null || raw.isEmpty) return kDefaultMetadataOrder;
    final parsed = raw.map(MetadataSourceSite.fromKey).toList();
    // 补齐新增站点，避免旧配置缺项
    for (final site in MetadataSourceSite.values) {
      if (!parsed.contains(site)) parsed.add(site);
    }
    return parsed;
  }

  Future<void> moveUp(int index) async {
    if (index <= 0) return;
    final next = List<MetadataSourceSite>.from(state);
    final item = next.removeAt(index);
    next.insert(index - 1, item);
    state = next;
    await _persist(next);
  }

  Future<void> moveDown(int index) async {
    if (index >= state.length - 1) return;
    final next = List<MetadataSourceSite>.from(state);
    final item = next.removeAt(index);
    next.insert(index + 1, item);
    state = next;
    await _persist(next);
  }

  Future<void> reset() async {
    state = kDefaultMetadataOrder;
    await _persist(state);
  }

  Future<void> _persist(List<MetadataSourceSite> order) async {
    await ref
        .read(sharedPreferencesProvider)
        .setStringList(_kOrderPrefsKey, order.map((e) => e.name).toList());
  }
}
