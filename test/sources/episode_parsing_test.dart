import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:reellog/data/db/models/db_enums.dart';
import 'package:reellog/data/db/app_database.dart';
import 'package:reellog/data/db/models/media_meta.dart';
import 'package:reellog/features/sources/services/rule_source_parser.dart';

VideoSource _src() => VideoSource(
  sourceId: 's1',
  name: '测试源',
  type: VideoSourceType.ruleJson.dbValue,
  rulePayload: '{}',
  enabled: true,
  priority: 1,
  updatedAt: DateTime(2026),
);

void main() {
  test('meta 源信息往返', _metaRoundTrip);

  test('MacCMS 多集 vod_play_url 拆成剧集列表', () {
    final parser = RuleSourceParser();
    final body = jsonEncode(<String, Object>{
      'list': <Object>[
        <String, Object>{
          'vod_name': '芙莉莲',
          'vod_remarks': '更新至03集',
          'vod_play_url': '第01集\$https://cdn.example.com/1.m3u8#第02集\$https://cdn.example.com/2.m3u8#第03集\$https://cdn.example.com/3.m3u8',
        },
      ],
    });
    final hits = parser.parseJsonResponse(
      source: _src(),
      rawJson: body,
      config: const <String, dynamic>{},
    );
    expect(hits, hasLength(1));
    expect(hits.first.episodes, hasLength(3));
    expect(hits.first.episodes[1].label, '第02集');
    expect(hits.first.episodes[1].streamUrl, 'https://cdn.example.com/2.m3u8');
  });
}

// 详情页选集依赖 metaJson 里的源信息往返
void _metaRoundTrip() {
  const meta = MediaMeta(
    year: '2024',
    sourceId: 's1',
    sourceName: '测试源',
    episodes: <MediaEpisode>[
      MediaEpisode(label: '第01集', url: 'https://cdn.example.com/1.m3u8'),
    ],
  );
  final back = MediaMeta.parse(meta.toJsonString());
  assert(back.sourceId == 's1');
  assert(back.episodes.length == 1);
  assert(back.episodes.first.url == 'https://cdn.example.com/1.m3u8');
}
