/// 纯 Dart 媒体流 URL 嗅探与文本提取工具
///
/// 用于：
/// 1. `WebViewSnifferScreen` 拦截页面网络请求与 DOM/Script 资源时识别 `.m3u8`/`.mp4` 等播放流；
/// 2. 规则解析源从网页 HTML/内联脚本中提取直链。
class StreamUrlSniffer {
  const StreamUrlSniffer._();

  static final RegExp _mediaExtRegex = RegExp(
    r'\.(m3u8|mp4|flv|mpd|mkv|webm|mov|ts)(\?[^"\s<>]*)?$',
    caseSensitive: false,
  );

  static final RegExp _urlInTextRegex = RegExp(
    r'''https?://[^\s"'<>\\]+?\.(?:m3u8|mp4|flv|mpd|mkv|webm)(?:\?[^\s"'<>\\]*)?''',
    caseSensitive: false,
  );

  static final RegExp _ignoredPattern = RegExp(
    r'(ad_|ads/|doubleclick|googlesyndication|preview_thumb|\.png|\.jpg|\.jpeg|\.webp|\.gif|\.css|\.js(\?|$))',
    caseSensitive: false,
  );

  /// 判断给定 URL 是否为可交由 media_kit 播放的流媒体直链
  static bool isMediaStreamUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return false;
    final lower = trimmed.toLowerCase();
    if (!(lower.startsWith('http://') || lower.startsWith('https://'))) {
      return false;
    }
    if (_ignoredPattern.hasMatch(trimmed)) return false;
    if (_mediaExtRegex.hasMatch(trimmed)) return true;
    if (lower.contains('m3u8') || lower.contains('application/vnd.apple.mpegurl')) {
      return true;
    }
    return false;
  }

  /// 从 HTML / JS 脚本文本中提取去重后的流媒体直链
  static List<String> extractStreamUrlsFromText(String rawText) {
    if (rawText.isEmpty) return const <String>[];
    final cleaned = rawText.replaceAll(r'\/', '/');
    final matches = _urlInTextRegex.allMatches(cleaned);
    final seen = <String>{};
    final urls = <String>[];
    for (final m in matches) {
      final candidate = m.group(0)?.trim();
      if (candidate != null &&
          isMediaStreamUrl(candidate) &&
          seen.add(candidate)) {
        urls.add(candidate);
      }
    }
    return urls;
  }

  /// 注入到 `InAppWebView` 中的前端流嗅探脚本（钩住 video.src / fetch / XHR）
  static const String webViewHookScript = r'''
(function() {
  if (window.__reelLogSnifferInstalled) return;
  window.__reelLogSnifferInstalled = true;
  function report(url) {
    if (!url || typeof url !== 'string') return;
    if (/\.(m3u8|mp4|flv|mpd|webm)(\?|$)/i.test(url)) {
      if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
        window.flutter_inappwebview.callHandler('onSniffedStream', url);
      }
    }
  }
  const origFetch = window.fetch;
  window.fetch = function(input) {
    try {
      const u = typeof input === 'string' ? input : (input && input.url);
      report(u);
    } catch (_) {}
    return origFetch.apply(this, arguments);
  };
  const origOpen = XMLHttpRequest.prototype.open;
  XMLHttpRequest.prototype.open = function(method, url) {
    try { report(url); } catch (_) {}
    return origOpen.apply(this, arguments);
  };
  setInterval(function() {
    document.querySelectorAll('video, source').forEach(function(el) {
      if (el.src) report(el.src);
      if (el.currentSrc) report(el.currentSrc);
    });
  }, 1500);
})();
''';
}
