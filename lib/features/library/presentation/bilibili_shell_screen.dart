import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/theme/reel_palette.dart';
import '../../../data/db/models/db_enums.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/daos/media_dao.dart';
import '../../../data/db/daos/session_dao.dart';
import '../../../data/db/db_provider.dart';
import '../../../data/db/models/media_meta.dart';
import '../../player/engine/watch_timer_engine.dart';
import '../../library/presentation/media_detail_screen.dart';
import '../../library/services/metadata_models.dart';
import '../../sync/providers/sync_providers.dart';

/// 内置 B 站网页壳：可直接登录自己的账号看片 / 弹幕，并把当前视频收进影库
class BilibiliShellScreen extends ConsumerStatefulWidget {
  const BilibiliShellScreen({super.key, this.embedded = false});

  /// true 时嵌进影库页签（保留我们自己的界面壳），false 时独立整页
  final bool embedded;

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const BilibiliShellScreen()),
    );
  }

  @override
  ConsumerState<BilibiliShellScreen> createState() =>
      _BilibiliShellScreenState();
}

class _BilibiliShellScreenState extends ConsumerState<BilibiliShellScreen>
    with WidgetsBindingObserver {
  WebViewController? _controller;
  bool _loading = true;
  bool _saving = false;
  String? _loadError;

  WatchTimerEngine? _timer;
  Timer? _pollTimer;
  String? _trackedBvid;
  bool _pollBusy = false;
  late final MediaDao _mediaDao;
  late final SessionDao _sessionDao;

  bool get _supportsNativeWebView {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _mediaDao = ref.read(mediaDaoProvider);
    _sessionDao = ref.read(sessionDaoProvider);
    if (!_supportsNativeWebView) return;
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      // ponytail: WebView 默认 UA 带 "; wv" 会被 B 站拦成「网页无法打开」，伪装成正常 Chrome
      ..setUserAgent(
        'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36',
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final url = request.url;
            if (url.startsWith('http://') || url.startsWith('https://')) {
              return NavigationDecision.navigate;
            }
            // bilibili://video/BVxxxx 之类的唤起链接改写回网页
            final bv = RegExp(r'(BV[0-9A-Za-z]{10})').firstMatch(url)?.group(1);
            if (bv != null) {
              unawaited(
                _controller?.loadRequest(
                  Uri.parse('https://www.bilibili.com/video/$bv'),
                ),
              );
            }
            return NavigationDecision.prevent;
          },
          onPageStarted: (_) {
            if (mounted) {
              setState(() {
                _loading = true;
                _loadError = null;
              });
            }
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
          onWebResourceError: (error) {
            if (!mounted || !error.isForMainFrame!) return;
            setState(() {
              _loading = false;
              _loadError = '网页打不开：${error.description}';
            });
          },
        ),
      )
      ..loadRequest(
        Uri.parse(
          widget.embedded
              ? 'https://m.bilibili.com/'
              : 'https://www.bilibili.com/',
        ),
      );
    // ponytail: 1s 轮询页面里的 video 标签，复用主播放器的计时引擎（不足 10s 自动丢弃）
    _pollTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      unawaited(_pollPlayback());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _timer?.updatePlaybackState(playing: false, buffering: false);
    }
  }

  Future<void> _pollPlayback() async {
    if (_pollBusy || _timer == null && _controller == null) return;
    _pollBusy = true;
    try {
      const script =
          "(() => { const v = document.querySelector('video'); "
          "return (v && !v.paused && !v.ended && v.readyState > 2) ? 'playing' : 'paused'; })()";
      final state = await _jsString(script);
      final playing = state == 'playing';
      if (!playing) {
        _timer?.updatePlaybackState(playing: false, buffering: false);
        _timer?.onTick();
        return;
      }
      final href = await _jsString('location.href') ?? '';
      final bvid = RegExp(r'(BV[0-9A-Za-z]{10})').firstMatch(href)?.group(1);
      if (bvid == null) {
        _timer?.updatePlaybackState(playing: false, buffering: false);
        _timer?.onTick();
        return;
      }
      if (bvid != _trackedBvid || _timer == null) {
        await _settleTracking();
        final rawTitle = await _jsString('document.title') ?? '';
        final title = _cleanTitle(rawTitle, fallback: 'B站视频');
        final mediaId = 'bili_$bvid';
        if (await _mediaDao.getById(mediaId) == null) {
          final now = DateTime.now().toUtc();
          await _mediaDao.upsertMedia(
            MediaItemsCompanion.insert(
              id: mediaId,
              title: title,
              category: MediaCategories.movie,
              status: Value(MediaStatus.watching.dbValue),
              totalEpisodes: const Value(1),
              currentEpisode: const Value(1),
              metaJson: Value(
                MediaMeta(
                  year: now.year.toString(),
                  externalUrl: 'https://www.bilibili.com/video/$bvid',
                  emblemId: 'star',
                  epLabel: '正片',
                ).toJsonString(),
              ),
              updatedAt: now,
            ),
          );
        }
        final view =
            WidgetsBinding.instance.platformDispatcher.views.firstOrNull;
        final width = view != null
            ? view.physicalSize.width / view.devicePixelRatio
            : 390.0;
        _trackedBvid = bvid;
        _timer = WatchTimerEngine(
          mediaId: mediaId,
          mediaTitle: title,
          episodeNum: 1,
          episodeLabel: '正片',
          rewatchCount: 1,
          deviceType: width >= 720
              ? ReelDeviceType.ipad
              : ReelDeviceType.androidPhone,
          onSliceSettled: _persistSlice,
        );
      }
      _timer!.updatePlaybackState(playing: true, buffering: false);
      _timer!.onTick();
    } catch (_) {
      // WebView 正跳转或页面尚未就绪，下一秒再试
    } finally {
      _pollBusy = false;
    }
  }

  String _cleanTitle(String rawTitle, {required String fallback}) {
    final title = rawTitle
        .replaceAll(RegExp(r'[_\-]\s*哔哩哔哩.*$'), '')
        .replaceAll(RegExp(r'哔哩哔哩.*$'), '')
        .trim();
    return title.isEmpty ? fallback : title;
  }

  Future<void> _persistSlice(WatchSessionSlice slice) async {
    try {
      await _sessionDao.appendSession(slice.toCompanion());
    } catch (_) {}
  }

  Future<void> _settleTracking() async {
    final timer = _timer;
    _timer = null;
    _trackedBvid = null;
    if (timer == null) return;
    final slice = timer.finishAndSettle();
    if (slice != null) await _persistSlice(slice);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    unawaited(_settleTracking());
    super.dispose();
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
      final title = _cleanTitle(rawTitle, fallback: 'B站视频');
      if (url.isEmpty) {
        _toast('没拿到当前页面地址，先等页面加载完再试');
        return;
      }
      final bvMatch =
          RegExp(r'(BV[0-9A-Za-z]{10})').firstMatch(url) ??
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

  Widget _buildWebBody(ReelPalette palette) {
    if (_controller == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          '当前设备不支持内置网页壳，请用手机 / iPad 打开 B 站；在支持 WebView 的设备上可直接登录账号并保存视频到影库。',
          style: TextStyle(color: palette.textMuted, height: 1.6),
        ),
      );
    }
    return Stack(
      children: <Widget>[
        WebViewWidget(controller: _controller!),
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        if (_loadError != null)
          ColoredBox(
            color: palette.surface,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      _loadError!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: palette.text, fontSize: 12.5),
                    ),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () {
                        setState(() => _loadError = null);
                        _controller?.reload();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: palette.accent),
                        ),
                        child: Text(
                          '重新加载',
                          style: TextStyle(
                            color: palette.accent,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  List<Widget> _toolbarActions() => <Widget>[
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
  ];

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    if (widget.embedded) {
      return Column(
        children: <Widget>[
          Container(
            height: 44,
            padding: const EdgeInsets.only(left: 14),
            decoration: BoxDecoration(
              color: palette.bg,
              border: Border(bottom: BorderSide(color: palette.line)),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'BILIBILI · 登录后看片 / 弹幕',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      color: palette.bronze,
                    ),
                  ),
                ),
                ..._toolbarActions(),
              ],
            ),
          ),
          Expanded(child: _buildWebBody(palette)),
        ],
      );
    }
    return Scaffold(
      backgroundColor: palette.bg,
      appBar: AppBar(
        backgroundColor: palette.bg,
        foregroundColor: palette.text,
        elevation: 0,
        title: const Text('B站'),
        actions: _toolbarActions(),
      ),
      body: _buildWebBody(palette),
    );
  }
}
