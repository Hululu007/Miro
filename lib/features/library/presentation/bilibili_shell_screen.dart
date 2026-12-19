import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/theme/reel_palette.dart';
import '../../../data/db/models/db_enums.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/db_provider.dart';
import '../../../data/db/models/media_meta.dart';
import '../../library/presentation/media_detail_screen.dart';
import '../../library/services/metadata_models.dart';
import '../../sync/providers/sync_providers.dart';

/// 内置 B 站网页壳：可直接登录自己的账号看片 / 弹幕，并把当前视频收进影库
class BilibiliShellScreen extends ConsumerStatefulWidget {
  const BilibiliShellScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const BilibiliShellScreen()),
    );
  }

  @override
  ConsumerState<BilibiliShellScreen> createState() => _BilibiliShellScreenState();
}

class _BilibiliShellScreenState extends ConsumerState<BilibiliShellScreen> {
  WebViewController? _controller;
  bool _loading = true;
  bool _saving = false;

  bool get _supportsNativeWebView {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  @override
  void initState() {
    super.initState();
    if (!_supportsNativeWebView) return;
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _loading = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
        ),
      )
      ..loadRequest(Uri.parse('https://www.bilibili.com/'));
  }

  Future<String?> _jsString(String script) async {
    try {
      final raw = await _controller?.runJavaScriptReturningResult(script);
      if (raw == null) return null;
      var text = raw.toString();
      if (text == 'null') return null;
      if (text.startsWith('"') && text.endsWith('"') && text.length >= 2) {
        text = text.substring(1, text.length - 1);
      }
      return text.replaceAll(r'\n', ' ').trim();
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCurrentPage() async {
    if (_saving || _controller == null) return;
    setState(() => _saving = true);
    try {
      final rawTitle = await _jsString('document.title') ?? '';
      final url = await _jsString('location.href') ?? '';
      var title = rawTitle
          .replaceAll(RegExp(r'[_\-]\s*哔哩哔哩.*$'), '')
          .replaceAll(RegExp(r'哔哩哔哩.*$'), '')
          .trim();
      if (title.isEmpty) title = 'B站视频';
      if (url.isEmpty) {
        _toast('没拿到当前页面地址，先等页面加载完再试');
        return;
      }
      final bvMatch = RegExp(r'(BV[0-9A-Za-z]{10})').firstMatch(url) ??
          RegExp(r'(BV[0-9A-Za-z]{10})').firstMatch(title);
      final bvid = bvMatch?.group(1);
      final service = ref.read(metadataServiceProvider);
      final dao = ref.read(mediaDaoProvider);
      String mediaId;
      if (bvid != null) {
        final base = MetadataCandidate(
          externalId: 'bili_$bvid',
          provider: MetadataProviderType.bilibili,
          title: title,
          category: MediaCategories.movie,
          totalEpisodes: 1,
          emblemId: 'star',
          externalUrl: 'https://www.bilibili.com/video/$bvid',
        );
        var resolved = base;
        try {
          resolved = await service.fetchBilibiliDetail(base);
        } catch (_) {}
        mediaId = resolved.externalId;
        final meta = MediaMeta(
          year: DateTime.now().year.toString(),
          overview: resolved.overview,
          externalUrl: resolved.externalUrl,
          emblemId: 'star',
          epLabel: '正片',
          playbillTag: '${MediaCategories.movie} · 正片',
        );
        await dao.upsertMedia(
          MediaItemsCompanion.insert(
            id: mediaId,
            title: resolved.title,
            category: MediaCategories.movie,
            posterUrl: Value(resolved.posterUrl),
            status: Value(MediaStatus.wishlist.dbValue),
            totalEpisodes: const Value(1),
            currentEpisode: const Value(1),
            metaJson: Value(meta.toJsonString()),
            updatedAt: DateTime.now().toUtc(),
          ),
        );
      } else {
        mediaId = 'bili_page_${const Uuid().v4()}';
        await dao.upsertMedia(
          MediaItemsCompanion.insert(
            id: mediaId,
            title: title,
            category: MediaCategories.movie,
            status: Value(MediaStatus.wishlist.dbValue),
            totalEpisodes: const Value(1),
            currentEpisode: const Value(1),
            metaJson: Value(
              MediaMeta(
                overview: '',
                externalUrl: url,
                epLabel: '正片',
              ).toJsonString(),
            ),
            updatedAt: DateTime.now().toUtc(),
          ),
        );
      }
      if (!mounted) return;
      _toast('已收进影库：$title');
      await MediaDetailScreen.open(context, mediaId);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _toast(String msg) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null || !messenger.mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: context.reelPalette.ink,
          duration: const Duration(seconds: 2),
          content: Text(
            msg,
            style: const TextStyle(color: Color(0xFFEAE5DA), fontSize: 12),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    return Scaffold(
      backgroundColor: palette.bg,
      appBar: AppBar(
        backgroundColor: palette.bg,
        foregroundColor: palette.text,
        elevation: 0,
        title: const Text('B站'),
        actions: <Widget>[
          IconButton(
            tooltip: '后退',
            icon: const Icon(Icons.arrow_back),
            onPressed: () => _controller?.goBack(),
          ),
          IconButton(
            tooltip: '前进',
            icon: const Icon(Icons.arrow_forward),
            onPressed: () => _controller?.goForward(),
          ),
          IconButton(
            tooltip: '回到首页',
            icon: const Icon(Icons.home_outlined),
            onPressed: () => _controller?.loadRequest(
              Uri.parse('https://www.bilibili.com/'),
            ),
          ),
          IconButton(
            key: const Key('bilibili-save-page'),
            tooltip: '把当前视频收进影库',
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.bookmark_add_outlined),
            onPressed: _saving ? null : _saveCurrentPage,
          ),
        ],
      ),
      body: _controller == null
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                '当前设备不支持内置网页壳，请用手机 / iPad 打开 B 站；在支持 WebView 的设备上可直接登录账号并保存视频到影库。',
                style: TextStyle(color: palette.textMuted, height: 1.6),
              ),
            )
          : Stack(
              children: <Widget>[
                WebViewWidget(controller: _controller!),
                if (_loading)
                  const LinearProgressIndicator(minHeight: 2),
              ],
            ),
    );
  }
}
