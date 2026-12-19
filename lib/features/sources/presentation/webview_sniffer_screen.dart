import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/theme/reel_palette.dart';
import '../../../core/widgets/reel_star.dart';
import '../services/stream_url_sniffer.dart';

/// 网页直连与视频流嗅探兜底页（基于官方 `webview_flutter`，原生兼容 Android AGP 9 与 iOS/iPadOS SPM）
///
/// - 在 Android / iOS / macOS 上内置 `WebViewWidget`，拦截跳转并注入 `ReelSniffer` 前端嗅探脚本，
///   实时捕获 `.m3u8` / `.mp4` / `.flv` / `.mpd` 播放流；
/// - 捕获到直链后一键「交由 MPV 播放」返回流地址并接入原生 `media_kit` 播放器与精确计时；
/// - 在不支持原生 WebView 的测试/Linux 环境下提供地址粘贴与流嗅探兜底，保障零崩溃。
class WebViewSnifferScreen extends StatefulWidget {
  const WebViewSnifferScreen({
    super.key,
    required this.initialUrl,
    this.title = '网页视频流嗅探',
    this.headers = const <String, String>{},
  });

  final String initialUrl;
  final String title;
  final Map<String, String> headers;

  static Future<String?> open({
    required BuildContext context,
    required String initialUrl,
    String title = '网页视频流嗅探',
    Map<String, String> headers = const <String, String>{},
  }) {
    return Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => WebViewSnifferScreen(
          initialUrl: initialUrl,
          title: title,
          headers: headers,
        ),
      ),
    );
  }

  @override
  State<WebViewSnifferScreen> createState() => _WebViewSnifferScreenState();
}

class _WebViewSnifferScreenState extends State<WebViewSnifferScreen> {
  late final TextEditingController _addressController;
  final List<String> _sniffedUrls = <String>[];
  WebViewController? _webViewController;
  bool _loading = false;

  bool get _supportsNativeWebView {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  @override
  void initState() {
    super.initState();
    _addressController = TextEditingController(text: widget.initialUrl);
    if (StreamUrlSniffer.isMediaStreamUrl(widget.initialUrl)) {
      _sniffedUrls.add(widget.initialUrl);
    }
    if (_supportsNativeWebView) {
      _initWebViewController();
    }
  }

  void _initWebViewController() {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'ReelSniffer',
        onMessageReceived: (JavaScriptMessage msg) {
          _recordCandidateUrl(msg.message);
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            _recordCandidateUrl(url);
            if (mounted) {
              setState(() {
                _loading = true;
                _addressController.text = url;
              });
            }
          },
          onPageFinished: (String url) async {
            if (mounted) setState(() => _loading = false);
            try {
              await _webViewController?.runJavaScript(
                StreamUrlSniffer.webViewHookScript,
              );
            } catch (_) {}
          },
          onNavigationRequest: (NavigationRequest req) {
            _recordCandidateUrl(req.url);
            return NavigationDecision.navigate;
          },
        ),
      );

    final ua = widget.headers['User-Agent'];
    if (ua != null && ua.trim().isNotEmpty) {
      controller.setUserAgent(ua.trim());
    }

    final startUrl = widget.initialUrl.startsWith('http')
        ? widget.initialUrl
        : 'about:blank';
    controller.loadRequest(Uri.parse(startUrl), headers: widget.headers);
    _webViewController = controller;
  }

  @override
  void dispose() {
    _addressController.dispose();
    super.dispose();
  }

  void _recordCandidateUrl(String url) {
    final trimmed = url.trim();
    if (!StreamUrlSniffer.isMediaStreamUrl(trimmed)) return;
    if (_sniffedUrls.contains(trimmed)) return;
    if (!mounted) return;
    setState(() {
      _sniffedUrls.insert(0, trimmed);
    });
  }

  void _navigateToAddress() {
    final raw = _addressController.text.trim();
    if (raw.isEmpty) return;
    final normalized = raw.startsWith('http://') || raw.startsWith('https://')
        ? raw
        : 'https://$raw';
    _recordCandidateUrl(normalized);
    final uri = Uri.tryParse(normalized);
    if (uri != null) {
      _webViewController?.loadRequest(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;

    return Scaffold(
      backgroundColor: palette.bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            // 顶部剧场版画嗅探控制栏
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: palette.surface,
                border: Border(
                  bottom: BorderSide(color: palette.borderStrong, width: 1.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(color: palette.borderStrong),
                          ),
                          child: Text(
                            '← 返回',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10,
                              color: palette.text,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ReelStar(size: 11, color: palette.accent),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'STREAM SNIFFER · ${widget.title}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: palette.text,
                          ),
                        ),
                      ),
                      ReelIndexBox(
                        text: '捕获 ${_sniffedUrls.length}',
                        accent: _sniffedUrls.isNotEmpty,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          key: const Key('sniffer-url-input'),
                          controller: _addressController,
                          onSubmitted: (_) => _navigateToAddress(),
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            color: palette.text,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: '输入影视网页地址或粘贴 m3u8/mp4 直链...',
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 8,
                            ),
                            filled: true,
                            fillColor: palette.surfaceAlt,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.zero,
                              borderSide: BorderSide(
                                color: palette.borderStrong,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: _navigateToAddress,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          color: palette.accent,
                          child: const Text(
                            '载入',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFEAE5DA),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // 已捕获流媒体直链条
            if (_sniffedUrls.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: palette.surfaceAlt,
                  border: Border(
                    bottom: BorderSide(color: palette.accent, width: 1.2),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _sniffedUrls
                      .take(3)
                      .map((streamUrl) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  streamUrl,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 10,
                                    color: palette.text,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              GestureDetector(
                                key: const Key('sniffer-play-captured'),
                                onTap: () =>
                                    Navigator.of(context).pop(streamUrl),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  color: palette.accent,
                                  child: const Text(
                                    '交由 MPV 播放 ▶',
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFFEAE5DA),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      })
                      .toList(growable: false),
                ),
              ),

            // WebView 主视图（移动端真实内核 + 桌面/测试回退视图）
            Expanded(
              child: _webViewController != null
                  ? Stack(
                      children: <Widget>[
                        WebViewWidget(controller: _webViewController!),
                        if (_loading)
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: LinearProgressIndicator(
                              minHeight: 2,
                              color: palette.accent,
                              backgroundColor: Colors.transparent,
                            ),
                          ),
                      ],
                    )
                  : Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            ReelStar(size: 16, color: palette.accent),
                            const SizedBox(height: 10),
                            Text(
                              'WEBVIEW SNIFFER · 移动端就绪',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: palette.bronze,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '当前运行环境无原生 WebView 内核；可在上方直接输入 .m3u8 / .mp4 直链并一键交由原生播放器播放。',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: palette.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
