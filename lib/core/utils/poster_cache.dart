import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 把受 Referer/UA 限制的图床（豆瓣等）封面下载到本地，返回本地文件路径；
/// 失败返回 null，调用方继续使用原始 URL。
Future<String?> cachePosterLocally(String? url) async {
  final raw = (url ?? '').trim();
  if (raw.isEmpty) return null;
  if (raw.startsWith('/') || raw.startsWith('file://')) return raw;
  final normalized = raw.startsWith('//') ? 'https:$raw' : raw;
  try {
    final dir = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'posters'),
    );
    if (!await dir.exists()) await dir.create(recursive: true);
    final name = base64Url.encode(utf8.encode(normalized)).replaceAll('=', '');
    final file = File(
      p.join(
        dir.path,
        '${name.length > 100 ? name.substring(0, 100) : name}.img',
      ),
    );
    if (await file.exists() && await file.length() > 0) return file.path;
    final resp = await Dio().get<List<int>>(
      normalized,
      options: Options(
        responseType: ResponseType.bytes,
        headers: normalized.contains('douban')
            ? const <String, String>{
                'User-Agent':
                    'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) '
                    'AppleWebKit/605.1.15 Mobile/15E148',
                'Referer': 'https://m.douban.com/',
              }
            : null,
      ),
    );
    final bytes = resp.data;
    if (bytes == null || bytes.isEmpty) return null;
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  } catch (_) {
    return null;
  }
}
