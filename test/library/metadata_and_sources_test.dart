import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reellog/data/db/app_database.dart';
import 'package:reellog/data/db/models/db_enums.dart';
import 'package:reellog/data/db/seed/demo_seed_service.dart';
import 'package:reellog/features/library/services/metadata_service.dart';
import 'package:reellog/features/sources/services/rule_source_parser.dart';
import 'package:reellog/features/sources/services/source_aggregator_service.dart';
import 'package:reellog/features/sources/services/stream_url_sniffer.dart';
import 'package:reellog/features/sources/services/webdav_source_client.dart';

class _StubHttpAdapter implements HttpClientAdapter {
  _StubHttpAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Object payload, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(payload),
    statusCode,
    headers: const <String, List<String>>{
      Headers.contentTypeHeader: <String>['application/json; charset=utf-8'],
    },
  );
}

ResponseBody _textResponse(String body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    body,
    statusCode,
    headers: const <String, List<String>>{
      Headers.contentTypeHeader: <String>['text/plain; charset=utf-8'],
    },
  );
}

void main() {
  group('MetadataService (Bangumi + TMDB)', () {
    test(
      'merges Bangumi and TMDB search results and normalizes categories',
      () async {
        final dio = Dio();
        dio.httpClientAdapter = _StubHttpAdapter((opts) async {
          if (opts.uri.host == 'api.bgm.tv') {
            return _jsonResponse(<String, Object?>{
              'data': <Map<String, Object?>>[
                <String, Object?>{
                  'id': 400602,
                  'type': 2,
                  'name': '葬送のフリーレン',
                  'name_cn': '葬送的芙莉莲',
                  'date': '2023-09-29',
                  'eps': 28,
                  'summary': '勇者一行打倒魔王之后的故事',
                  'images': <String, Object?>{
                    'large': 'https://lain.bgm.tv/pic/cover/l/frieren.jpg',
                  },
                  'rating': <String, Object?>{'score': 8.7},
                },
              ],
            });
          }
          if (opts.uri.host == 'api.themoviedb.org') {
            return _jsonResponse(<String, Object?>{
              'results': <Map<String, Object?>>[
                <String, Object?>{
                  'id': 94605,
                  'media_type': 'tv',
                  'name': '双城之战',
                  'original_name': 'Arcane',
                  'first_air_date': '2021-11-06',
                  'poster_path': '/arcane.jpg',
                  'vote_average': 8.8,
                  'genre_ids': <int>[16, 10765],
                  'origin_country': <String>['US'],
                  'original_language': 'en',
                  'overview': '皮尔特沃夫与祖安的双城冲突',
                },
                <String, Object?>{
                  'id': 33320,
                  'media_type': 'movie',
                  'title': '千年女优',
                  'original_title': '千年女優',
                  'release_date': '2001-07-28',
                  'poster_path': '/actress.jpg',
                  'vote_average': 8.2,
                  'genre_ids': <int>[16, 18],
                  'original_language': 'ja',
                  'overview': '银盐记忆中的追寻',
                },
              ],
            });
          }
          return _jsonResponse(<String, Object?>{}, statusCode: 404);
        });

        final service = MetadataService(dio: dio, tmdbApiKey: 'test_tmdb_key');
        final results = await service.search('芙莉莲');

        expect(results.length, 3);
        expect(results[0].externalId, 'bgm_400602');
        expect(results[0].category, MediaCategories.animeJp);
        expect(results[1].externalId, 'tmdb_tv_94605');
        expect(results[1].category, MediaCategories.animeUs);
        expect(results[2].externalId, 'tmdb_movie_33320');
        expect(results[2].category, MediaCategories.movie);
      },
    );

    test(
      'computes local fallback recommendation based on watch duration',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        await DemoSeedService.seedIfEmpty(db);

        final library = await db.select(db.mediaItems).get();
        final service = MetadataService();
        final rec = await service.computeRecommendation(
          library: library,
          durationByMediaId: const <String, int>{'bgm_frieren': 7200},
          ratingByMediaId: const <String, double>{'bgm_frieren': 5.0},
        );

        expect(rec, isNotNull);
        expect(rec!.localMedia, isNotNull);
        expect(rec.reasonLabel, contains('葬送的芙莉莲'));
      },
    );
  });

  group('Open-Source Video Dual-Track (Rule JSON/XPath + WebDAV + Sniffer)', () {
    test(
      'RuleSourceParser parses MacCMS JSON API and HTML XPath rules',
      () async {
        final now = DateTime.now().toUtc();
        final jsonSrc = VideoSource(
          sourceId: 'src-json',
          name: 'TVBox JSON 源',
          type: VideoSourceType.ruleJson.dbValue,
          rulePayload: jsonEncode(<String, Object>{
            'searchUrl': 'https://vod.test/api?wd={keyword}',
            'listPath': 'list',
            'titleField': 'vod_name',
            'urlField': 'vod_play_url',
          }),
          priority: 1,
          enabled: true,
          updatedAt: now,
        );

        final xpathSrc = VideoSource(
          sourceId: 'src-xpath',
          name: 'Kazumi XPath 源',
          type: VideoSourceType.ruleJson.dbValue,
          rulePayload: jsonEncode(<String, Object>{
            'searchUrl': 'https://anime.test/search?q={keyword}',
            'baseUrl': 'https://anime.test',
            'searchListXpath': '//ul[@class="results"]/li',
            'titleXpath': './/a/text()',
            'hrefXpath': './/a/@href',
          }),
          priority: 2,
          enabled: true,
          updatedAt: now,
        );

        final dio = Dio();
        dio.httpClientAdapter = _StubHttpAdapter((opts) async {
          if (opts.uri.host == 'vod.test') {
            return _textResponse(
              jsonEncode(<String, Object>{
                'list': <Map<String, Object>>[
                  <String, Object>{
                    'vod_name': '葬送的芙莉莲',
                    'vod_remarks': '更新至28集',
                    'vod_play_url': '第01集\$https://cdn.vod.test/frieren/01.m3u8#第02集\$https://cdn.vod.test/frieren/02.m3u8',
                  },
                ],
              }),
            );
          }
          if (opts.uri.host == 'anime.test') {
            return _textResponse('''
            <html><body>
              <ul class="results">
                <li><a href="/watch/frieren-08">葬送的芙莉莲 第08集</a></li>
              </ul>
            </body></html>
          ''');
          }
          return _textResponse('', statusCode: 404);
        });

        final parser = RuleSourceParser(dio: dio);

        final jsonHits = await parser.search(jsonSrc, '芙莉莲');
        expect(jsonHits.length, 1);
        expect(jsonHits.first.isDirectPlayable, isTrue);
        expect(
          jsonHits.first.streamUrl,
          'https://cdn.vod.test/frieren/01.m3u8',
        );

        final xpathHits = await parser.search(xpathSrc, '芙莉莲');
        expect(xpathHits.length, 1);
        expect(xpathHits.first.title, '葬送的芙莉莲 第08集');
        expect(xpathHits.first.pageUrl, 'https://anime.test/watch/frieren-08');
      },
    );

    test(
      'WebDavSourceClient parses 207 Multi-Status XML and filters video files',
      () {
        const sampleXml = '''<?xml version="1.0" encoding="utf-8"?>
<D:multistatus xmlns:D="DAV:">
  <D:response>
    <D:href>/movies/</D:href>
    <D:propstat><D:prop><D:resourcetype><D:collection/></D:resourcetype></D:prop></D:propstat>
  </D:response>
  <D:response>
    <D:href>/movies/Millennium.Actress.4K.mkv</D:href>
    <D:propstat><D:prop><D:getcontentlength>4294967296</D:getcontentlength></D:prop></D:propstat>
  </D:response>
  <D:response>
    <D:href>/movies/readme.txt</D:href>
    <D:propstat><D:prop><D:getcontentlength>128</D:getcontentlength></D:prop></D:propstat>
  </D:response>
</D:multistatus>''';

        final entries = WebDavSourceClient.parsePropfindXml(
          rawXml: sampleXml,
          baseUrl: 'https://dav.example.com/movies/',
        );
        expect(entries.length, 2);
        expect(entries.first.name, 'Millennium.Actress.4K.mkv');
        expect(
          entries.first.url,
          'https://dav.example.com/movies/Millennium.Actress.4K.mkv',
        );
        expect(entries.first.sizeBytes, 4294967296);

        final auth = WebDavSourceClient.buildAuthHeaders(
          username: 'aya',
          password: 'secret',
        );
        expect(auth['Authorization'], startsWith('Basic '));
      },
    );

    test(
      'StreamUrlSniffer identifies m3u8/mp4 streams and filters images/ads',
      () {
        expect(
          StreamUrlSniffer.isMediaStreamUrl(
            'https://cdn.test/hls/master.m3u8?token=abc',
          ),
          isTrue,
        );
        expect(
          StreamUrlSniffer.isMediaStreamUrl('https://cdn.test/poster.jpg'),
          isFalse,
        );
        final extracted = StreamUrlSniffer.extractStreamUrlsFromText(
          r'''var player={"url":"https:\/\/play.test\/ep08\/index.m3u8","thumb":"https://play.test/a.png"};''',
        );
        expect(extracted, <String>['https://play.test/ep08/index.m3u8']);
      },
    );

    test(
      'SourceAggregatorService pings sources and sorts priorities by latency',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final now = DateTime.now().toUtc();

        await db.sourceDao.upsertSource(
          VideoSourcesCompanion.insert(
            sourceId: 'slow-src',
            name: '慢速源',
            type: VideoSourceType.ruleJson.dbValue,
            rulePayload: '{"baseUrl":"https://slow.test"}',
            priority: const Value(1),
            updatedAt: now,
          ),
        );
        await db.sourceDao.upsertSource(
          VideoSourcesCompanion.insert(
            sourceId: 'fast-src',
            name: '极速源',
            type: VideoSourceType.ruleJson.dbValue,
            rulePayload: '{"baseUrl":"https://fast.test"}',
            priority: const Value(2),
            updatedAt: now,
          ),
        );

        final dio = Dio();
        dio.httpClientAdapter = _StubHttpAdapter((opts) async {
          if (opts.uri.host == 'slow.test') {
            await Future<void>.delayed(const Duration(milliseconds: 60));
            return _textResponse('ok');
          }
          await Future<void>.delayed(const Duration(milliseconds: 5));
          return _textResponse('ok');
        });

        final aggregator = SourceAggregatorService(
          sourceDao: db.sourceDao,
          dio: dio,
        );
        final initial = await db.sourceDao.getEnabledSources();
        final results = await aggregator.pingAllSources(initial);

        expect(results.first.sourceId, 'fast-src');
        expect(results.first.reachable, isTrue);

        final reordered = await db.sourceDao.getEnabledSources();
        expect(reordered.first.sourceId, 'fast-src');
        expect(reordered.first.priority, 1);
        expect(
          SourceAggregatorService.readCachedPingMs(reordered.first.rulePayload),
          isNotNull,
        );
      },
    );

    test('RuleSourceParser natively runs Kazumi XPath + API v9 rules and imports arrays/Base64/TVBox', () async {
      // 1. JSON Array import (like Kazumi index/bundle export)
      final arrayDrafts = RuleSourceParser.parseImportPayload(
        jsonEncode(<Map<String, Object?>>[
          <String, Object?>{
            'api': '9',
            'name': 'BlBl 规则',
            'baseURL': 'https://blbl.example.test/',
            'searchURL': 'https://blbl.example.test/search/@keyword',
            'searchList': '//ul[@class="list"]/li',
            'searchName': '//h2/a',
            'searchResult': '//h2/a',
          },
          <String, Object?>{
            'api': '9',
            'name': '第二规则',
            'baseURL': 'https://second.example.test/',
          },
        ]),
      );
      expect(arrayDrafts.length, 2);
      expect(arrayDrafts.first.name, 'BlBl 规则');

      // 2. Kazumi Base64 share string import
      final singleRuleJson = jsonEncode(<String, Object?>{
        'api': '9',
        'name': 'Base64 分享规则',
        'baseURL': 'https://b64.test/',
      });
      final b64Drafts = RuleSourceParser.parseImportPayload(
        base64Encode(utf8.encode(singleRuleJson)),
      );
      expect(b64Drafts.single.name, 'Base64 分享规则');

      // 3. TVBox sites JSON with // comments
      final tvboxDrafts = RuleSourceParser.parseImportPayload('''
// TVBox 订阅示例
{
  "sites": [
    {"key": "demo", "name": "公开接口源", "type": 1, "api": "https://api.tvbox.test/provide/vod/"}
  ]
}
''');
      expect(tvboxDrafts.single.name, '公开接口源');

      // 4. GitHub blob -> raw URL conversion
      expect(
        RuleSourceParser.normalizeRawJsonUrl(
          'https://github.com/Predidit/KazumiRules/blob/main/AGE.json',
        ),
        'https://raw.githubusercontent.com/Predidit/KazumiRules/main/AGE.json',
      );

      // 5. Real Kazumi XPath + chapterRoads/chapterResult + Kazumi API v9 execution
      final now = DateTime.now().toUtc();
      final kazumiXpathSource = VideoSource(
        sourceId: 'kzm-xpath',
        name: 'Kazumi XPath',
        type: VideoSourceType.ruleJson.dbValue,
        rulePayload: jsonEncode(<String, Object?>{
          'api': '5',
          'name': 'Kazumi XPath',
          'baseURL': 'https://kzm.test/',
          'searchURL': 'https://kzm.test/s?wd=@keyword',
          'searchList': '//ul[@class="list"]/li',
          'searchName': '//h2/a',
          'searchResult': '//h2/a',
          'chapterRoads': '//div[@class="road"]',
          'chapterResult': '//a',
          'referer': 'https://kzm.test/',
        }),
        priority: 1,
        enabled: true,
        updatedAt: now,
      );

      final kazumiApiSource = VideoSource(
        sourceId: 'kzm-api',
        name: 'Kazumi API v9',
        type: VideoSourceType.ruleJson.dbValue,
        rulePayload: jsonEncode(<String, Object?>{
          'api': '9',
          'name': 'Kazumi API v9',
          'baseURL': 'https://api.kzm.test/',
          'searchMode': 'api',
          'chapterMode': 'api',
          'searchApiConfig': <String, Object?>{
            'request': <String, Object?>{
              'method': 'GET',
              'url': 'https://api.kzm.test/videos/search',
              'query': <String, Object?>{'q': '@keyword'},
            },
            'listPath': r'$.data.videos[*]',
            'namePath': r'$.name',
            'sourcePath': r'$.id',
          },
          'chapterApiConfig': <String, Object?>{
            'request': <String, Object?>{
              'method': 'GET',
              'url': 'https://api.kzm.test/videos/@source',
            },
            'format': 'nested',
            'variables': <String, Object?>{'slug': r'$.data.slug'},
            'episodePage': <String, Object?>{
              'url': 'https://api.kzm.test/video/@slug/play',
              'query': <String, Object?>{
                'source': '@roadIndex',
                'episode': '@episodeIndex',
              },
            },
          },
        }),
        priority: 2,
        enabled: true,
        updatedAt: now,
      );

      final dio = Dio();
      dio.httpClientAdapter = _StubHttpAdapter((opts) async {
        if (opts.uri.host == 'kzm.test' && opts.uri.path == '/s') {
          return _textResponse('''
            <html><body>
              <ul class="list">
                <li><h2><a href="/detail/101">葬送的芙莉莲</a></h2></li>
              </ul>
            </body></html>
          ''');
        }
        if (opts.uri.host == 'kzm.test' && opts.uri.path == '/detail/101') {
          return _textResponse('''
            <html><body>
              <div class="road"><a href="/play/101-1">第01集</a></div>
            </body></html>
          ''');
        }
        if (opts.uri.host == 'api.kzm.test' &&
            opts.uri.path == '/videos/search') {
          return _textResponse(
            jsonEncode(<String, Object?>{
              'data': <String, Object?>{
                'videos': <Map<String, Object?>>[
                  <String, Object?>{'id': 'vid_42', 'name': '双城之战'},
                ],
              },
            }),
          );
        }
        if (opts.uri.host == 'api.kzm.test' &&
            opts.uri.path == '/videos/vid_42') {
          return _textResponse(
            jsonEncode(<String, Object?>{
              'data': <String, Object?>{'slug': 'arcane_99'},
            }),
          );
        }
        return _textResponse('', statusCode: 404);
      });

      final parser = RuleSourceParser(dio: dio);

      final xpathHits = await parser.search(kazumiXpathSource, '芙莉莲');
      expect(xpathHits.length, 1);
      expect(xpathHits.first.title, '葬送的芙莉莲');
      expect(xpathHits.first.pageUrl, 'https://kzm.test/detail/101');
      expect(xpathHits.first.headers['Referer'], 'https://kzm.test/');

      final resolvedEp = await parser.resolvePlayPageUrl(
        source: kazumiXpathSource,
        detailOrSourceValue: xpathHits.first.pageUrl!,
      );
      expect(resolvedEp, 'https://kzm.test/play/101-1');

      final apiHits = await parser.search(kazumiApiSource, '双城');
      expect(apiHits.length, 1);
      expect(apiHits.first.title, '双城之战');
      expect(
        apiHits.first.pageUrl,
        'https://api.kzm.test/video/arcane_99/play?source=0&episode=0',
      );
    });
  });
}
