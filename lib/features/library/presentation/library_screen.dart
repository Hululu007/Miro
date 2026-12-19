import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/reel_palette.dart';
import 'discover_catalog_panel.dart';
import '../providers/library_providers.dart';
import 'bilibili_shell_screen.dart';

/// 片库页：首页直接展示发现片库，可切到内置 B 站。
class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.reelPalette;
    final mode = ref.watch(libraryModeProvider);
    // 首次进入 / 每次打开自动更新片库目录（6 小时内不重复拉取）
    ref.watch(libraryCatalogRefreshProvider);

    if (mode != 'bilibili') {
      return SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '片库 · 12 万+ 部',
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                  ),
                  GestureDetector(
                    key: const Key('discover-mode-bilibili'),
                    onTap: () => ref
                        .read(libraryModeProvider.notifier)
                        .select('bilibili'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: palette.borderStrong),
                      ),
                      child: Text(
                        'B站',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10.5,
                          color: palette.text,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Expanded(child: DiscoverCatalogPanel()),
          ],
        ),
      );
    }

    return SafeArea(
      bottom: false,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '片库 · 内置 B 站',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: palette.text,
                    ),
                  ),
                ),
                GestureDetector(
                  key: const Key('library-mode-discover'),
                  onTap: () =>
                      ref.read(libraryModeProvider.notifier).select('discover'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: palette.borderStrong),
                    ),
                    child: Text(
                      '片库',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10.5,
                        color: palette.text,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Expanded(child: BilibiliShellScreen(embedded: true)),
        ],
      ),
    );
  }
}
