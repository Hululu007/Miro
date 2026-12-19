import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/db/app_database.dart';
import '../../../data/db/db_provider.dart';
import '../../../data/db/models/db_enums.dart';

/// 首页胶卷轮播列表（来自 Drift 本地 SQLite：在看 + 想看，按最近更新倒序）
final homeCarouselItemsProvider = StreamProvider<List<MediaItem>>((ref) {
  return ref.watch(mediaDaoProvider).watchActiveCarousel();
});

/// 首页「剧院待看剧目」列表（优先展示想看与非首焦点的待看剧目，最多 3 条）
final homePlaybillItemsProvider = Provider<AsyncValue<List<MediaItem>>>((ref) {
  final allAsync = ref.watch(homeCarouselItemsProvider);
  return allAsync.whenData((items) {
    final wishlist = items
        .where((m) => MediaStatus.fromDb(m.status) == MediaStatus.wishlist)
        .toList();
    final watchingTail = items
        .where((m) => MediaStatus.fromDb(m.status) == MediaStatus.watching)
        .skip(1)
        .toList();
    final combined = <MediaItem>[
      if (watchingTail.isNotEmpty) watchingTail.first,
      ...wishlist,
      ...watchingTail.skip(1),
    ];
    return combined.take(3).toList(growable: false);
  });
});

/// 全局当前激活 Tab 状态控制器
enum ReelTab {
  home('首页'),
  library('馆藏'),
  stats('统计'),
  reviews('看过'),
  settings('设置');

  const ReelTab(this.tooltip);
  final String tooltip;
}

class ActiveTabController extends Notifier<ReelTab> {
  @override
  ReelTab build() => ReelTab.home;

  void select(ReelTab tab) {
    state = tab;
  }
}

final activeTabProvider = NotifierProvider<ActiveTabController, ReelTab>(
  ActiveTabController.new,
);
