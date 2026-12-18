import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:xml/xml.dart';

import '../../../data/db/app_database.dart';
import '../../../data/db/models/db_enums.dart';
import '../models/source_models.dart';
import 'rule_source_parser.dart';

/// WebDAV 私有影片库挂载与目录检索客户端
///
/// 支持 `rule_payload` JSON：
/// ```json
/// {
///   "url": "https://dav.example.com/movies/",
///   "username": "user",
///   "password": "secret"
/// }
/// ```
class WebDavSourceClient {
  WebDavSourceClient({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 6),
                receiveTimeout: const Duration(seconds: 8),
                responseType: ResponseType.plain,
              ),
            );

  static const Set<String> _videoExtensions = <String>{
    '.mp4',
    '.mkv',
    '.m3u8',
    '.mov',
    '.webm',
    '.flv',
    '.ts',
    '.avi',
  };

  final Dio _dio;

  /// 向 WebDAV 端点发送 `PROPFIND` (Depth: 1) 并列出目录条目
  Future<List<WebDavEntry>> listDirectory({
    required String baseUrl,
    String? username,
    String? password,
  }) async {
    final headers = buildAuthHeaders(username: username, password: password);
    final response = await _dio.request<String>(
      baseUrl,
      data: '''<?xml version="1.0" encoding="utf-8" ?>
<D:propfind xmlns:D="DAV:">
  <D:prop>
    <D:resourcetype/>
    <D:getcontentlength/>
    <D:displayname/>
  </D:prop>
</D:propfind>''',
      options: Options(
        method: 'PROPFIND',
        headers: <String, Object>{
          ...headers,
          'Depth': '1',
          'Content-Type': 'application/xml; charset=utf-8',
        },
        responseType: ResponseType.plain,
        validateStatus: (code) => code != null && code >= 200 && code < 300,
      ),
    );

    return parsePropfindXml(
      rawXml: response.data ?? '',
      baseUrl: baseUrl,
    );
  }

  /// 在 WebDAV 源中检索匹配关键词的视频直链
  Future<List<SourceSearchResult>> search(
    VideoSource source,
    String keyword,
  ) async {
    final config = RuleSourceParser.parsePayloadMap(source.rulePayload);
    if (config == null) return const <SourceSearchResult>[];

    final url = (config['url'] as String?)?.trim() ?? '';
    if (url.isEmpty) return const <SourceSearchResult>[];

    final username = (config['username'] as String?)?.trim();
    final password = (config['password'] as String?)?.trim();
    final authHeaders = buildAuthHeaders(
      username: username,
      password: password,
    );

    final sw = Stopwatch()..start();
    final entries = await listDirectory(
      baseUrl: url,
      username: username,
      password: password,
    );
    sw.stop();

    final queryLower = keyword.trim().toLowerCase();
    final results = <SourceSearchResult>[];

    for (final entry in entries) {
      if (entry.isDirectory) continue;
      if (!_isPlayableVideoFile(entry.name)) continue;
      if (queryLower.isNotEmpty &&
          !entry.name.toLowerCase().contains(queryLower)) {
        continue;
      }
      results.add(
        SourceSearchResult(
          sourceId: source.sourceId,
          sourceName: source.name,
          sourceType: VideoSourceType.webdav,
          title: _stripExtension(entry.name),
          episodeLabel: _formatSizeBadge(entry.sizeBytes),
          streamUrl: entry.url,
          headers: authHeaders,
          latencyMs: sw.elapsedMilliseconds,
        ),
      );
    }

    return results;
  }

  /// 解析标准 WebDAV `207 Multi-Status` XML（支持 `D:` / `d:` / 无前缀命名空间）
  static List<WebDavEntry> parsePropfindXml({
    required String rawXml,
    required String baseUrl,
  }) {
    if (rawXml.trim().isEmpty) return const <WebDavEntry>[];
    final doc = XmlDocument.parse(rawXml);
    final baseUri = Uri.parse(baseUrl);
    final normalizedBasePath = baseUri.path.endsWith('/')
        ? baseUri.path
        : '${baseUri.path}/';

    final entries = <WebDavEntry>[];
    for (final resp in doc.descendants.whereType<XmlElement>()) {
      if (resp.name.local.toLowerCase() != 'response') continue;

      String? href;
      String? displayName;
      int? sizeBytes;
      bool isDir = false;

      for (final node in resp.descendants.whereType<XmlElement>()) {
        final local = node.name.local.toLowerCase();
        if (local == 'href' && href == null) {
          href = node.innerText.trim();
        } else if (local == 'displayname' && displayName == null) {
          displayName = node.innerText.trim();
        } else if (local == 'getcontentlength' && sizeBytes == null) {
          sizeBytes = int.tryParse(node.innerText.trim());
        } else if (local == 'collection') {
          isDir = true;
        }
      }

      if (href == null || href.isEmpty) continue;
      final resolvedUri = baseUri.resolve(href);
      final resolvedPath = resolvedUri.path.endsWith('/')
          ? resolvedUri.path
          : '${resolvedUri.path}/';

      // 跳过父目录本身
      if (resolvedPath == normalizedBasePath) continue;

      final decodedName = displayName != null && displayName.isNotEmpty
          ? displayName
          : Uri.decodeComponent(
              resolvedUri.pathSegments
                  .where((s) => s.isNotEmpty)
                  .lastOrNull ??
                  href,
            );

      entries.add(
        WebDavEntry(
          name: decodedName,
          url: resolvedUri.toString(),
          isDirectory: isDir || href.endsWith('/'),
          sizeBytes: sizeBytes,
        ),
      );
    }
    return entries;
  }

  static Map<String, String> buildAuthHeaders({
    String? username,
    String? password,
  }) {
    if (username == null || username.isEmpty) {
      return const <String, String>{};
    }
    final raw = '$username:${password ?? ''}';
    final encoded = base64Encode(utf8.encode(raw));
    return <String, String>{'Authorization': 'Basic $encoded'};
  }

  static bool _isPlayableVideoFile(String filename) {
    final lower = filename.toLowerCase();
    for (final ext in _videoExtensions) {
      if (lower.endsWith(ext)) return true;
    }
    return false;
  }

  static String _stripExtension(String name) {
    final dot = name.lastIndexOf('.');
    if (dot <= 0) return name;
    return name.substring(0, dot);
  }

  static String _formatSizeBadge(int? bytes) {
    if (bytes == null || bytes <= 0) return 'WebDAV';
    final mb = bytes / (1024 * 1024);
    if (mb >= 1024) {
      return 'DAV · ${(mb / 1024).toStringAsFixed(1)}GB';
    }
    return 'DAV · ${mb.round()}MB';
  }
}
