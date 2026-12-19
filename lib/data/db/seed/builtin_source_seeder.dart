import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../data/db/app_database.dart';
import '../../../../data/db/models/db_enums.dart';

/// 内置开源影视源（首次启动写入；来自 GitHub 上近期仍在维护的
/// [Predidit/KazumiRules]（MIT，2026-12 仍在每日更新）与
/// [xingheyewang/tvbox-config]（MacCMS JSON 接口），用户可自行停用/删除，
/// 删除后不会随重启反复出现。
class BuiltInSourceSeeder {
  BuiltInSourceSeeder._();

  static const String seededPrefKey = 'builtin_sources_seeded_v1';

  static Future<void> seedIfNeeded(
    AppDatabase db,
    SharedPreferences prefs,
  ) async {
    if (prefs.getBool(seededPrefKey) ?? false) return;
    await forceSeed(db);
    await prefs.setBool(seededPrefKey, true);
  }

  /// 设置页「补回内置源」：只补缺失的源，不覆盖用户改过的同名源
  static Future<int> forceSeed(AppDatabase db) async {
    final all = await db.sourceDao.watchAll().first;
    final names = <String>{for (final s in all) s.name};
    final now = DateTime.now().toUtc();
    var added = 0;

    for (final rule in _kazumiRules) {
      try {
        final map = jsonDecode(rule) as Map<String, dynamic>;
        final name = (map['name'] as String?)?.trim() ?? '';
        if (name.isEmpty || names.contains(name)) continue;
        await db.sourceDao.upsertSource(
          VideoSourcesCompanion.insert(
            sourceId: 'builtin-kazumi-${name.toLowerCase()}',
            name: name,
            type: VideoSourceType.ruleJson.dbValue,
            rulePayload: rule,
            priority: Value(10 + added),
            updatedAt: now,
          ),
        );
        added++;
      } catch (_) {}
    }

    for (final site in _maccmsSites) {
      if (names.contains(site['name'])) continue;
      final payload = jsonEncode(site);
      await db.sourceDao.upsertSource(
        VideoSourcesCompanion.insert(
          sourceId: 'builtin-maccms-${site['key']}',
          name: site['name'] as String,
          type: VideoSourceType.ruleJson.dbValue,
          rulePayload: payload,
          priority: Value(30 + added),
          updatedAt: now,
        ),
      );
      added++;
    }
    return added;
  }

  static const List<Map<String, Object?>> _maccmsSites = <Map<String, Object?>>[
    <String, Object?>{
      'name': '量子资源（内置）',
      'key': 'lziapi',
      'baseUrl': 'https://cj.lziapi.com/api.php/provide/vod/',
      'searchUrl':
          'https://cj.lziapi.com/api.php/provide/vod/?ac=detail&wd={keyword}',
      'listPath': 'list',
      'titleField': 'vod_name',
      'urlField': 'vod_play_url',
    },
    <String, Object?>{
      'name': '极速资源（内置）',
      'key': 'jszyapi',
      'baseUrl': 'https://jszyapi.com/api.php/provide/vod/',
      'searchUrl':
          'https://jszyapi.com/api.php/provide/vod/?ac=detail&wd={keyword}',
      'listPath': 'list',
      'titleField': 'vod_name',
      'urlField': 'vod_play_url',
    },
    <String, Object?>{
      'name': '红牛资源（内置）',
      'key': 'hongniu',
      'baseUrl': 'https://www.hongniuzy2.com/api.php/provide/vod/',
      'searchUrl':
          'https://www.hongniuzy2.com/api.php/provide/vod/?ac=detail&wd={keyword}',
      'listPath': 'list',
      'titleField': 'vod_name',
      'urlField': 'vod_play_url',
    },
    <String, Object?>{
      'name': '暴风资源（内置）',
      'key': 'bfzyapi',
      'baseUrl': 'https://bfzyapi.com/api.php/provide/vod/',
      'searchUrl':
          'https://bfzyapi.com/api.php/provide/vod/?ac=detail&wd={keyword}',
      'listPath': 'list',
      'titleField': 'vod_name',
      'urlField': 'vod_play_url',
    },
  ];

  /// Kazumi 规则原文（XPath/API 混合，规则由上游维护；改版失效时可在「源」页删除或更新）
  static const List<String> _kazumiRules = <String>[
    r'''{
  "deprecated": true,
  "api": "9",
  "type": "anime",
  "name": "TvTFun",
  "version": "1.3",
  "muliSources": true,
  "useWebview": true,
  "useNativePlayer": true,
  "usePost": false,
  "useLegacyParser": false,
  "adBlocker": true,
  "userAgent": "",
  "baseURL": "https://www.tvtfun.net",
  "searchURL": "",
  "searchList": "",
  "searchName": "",
  "searchResult": "",
  "chapterRoads": "//ol[@class*='tvt-watch-episodes']",
  "chapterResult": "//li/a",
  "referer": "",
  "searchMode": "api",
  "chapterMode": "xpath",
  "searchApiConfig": {
    "request": {
      "method": "GET",
      "url": "https://www.tvtfun.net/api/client/anime",
      "query": {
        "keyword": "@keyword",
        "page": 1,
        "pageSize": 24
      }
    },
    "listPath": "$.data.items[*]",
    "namePath": "$.name",
    "sourcePath": "$.slug",
    "sourceTemplate": "https://www.tvtfun.net/watch/@source/1"
  },
  "antiCrawlerConfig": {
    "enabled": false,
    "captchaType": 1,
    "captchaImage": "",
    "captchaInput": "",
    "captchaButton": "",
    "captchaDetectType": 1,
    "captchaDetectValue": "",
    "captchaScript": ""
  }
}
''',
    r'''{
  "deprecated": true,
  "api": "8",
  "type": "anime",
  "name": "sorani",
  "version": "1.0",
  "muliSources": false,
  "useWebview": true,
  "useNativePlayer": true,
  "usePost": false,
  "useLegacyParser": false,
  "adBlocker": true,
  "userAgent": "",
  "baseURL": "https://www.sorani.net/",
  "searchURL": "",
  "searchList": "",
  "searchName": "",
  "searchResult": "",
  "chapterRoads": "",
  "chapterResult": "",
  "referer": "https://www.sorani.net/",
  "searchMode": "api",
  "chapterMode": "api",
  "searchApiConfig": {
    "request": {
      "method": "GET",
      "url": "https://api.sorani.cc/sorani-cms/api/video",
      "query": {
        "page": 1,
        "size": 50,
        "keyword": "@keyword",
        "enabled": true,
        "sortMode": "latest",
        "sortDesc": false
      }
    },
    "listPath": "$.data.records[*]",
    "namePath": "$.title",
    "sourcePath": "$.id"
  },
  "chapterApiConfig": {
    "request": {
      "method": "GET",
      "url": "https://api.sorani.cc/sorani-cms/api/video/@source"
    },
    "format": "nested",
    "roadsPath": "$.data",
    "roadNamePath": "",
    "episodesPath": "$.episodes[*]",
    "episodeNamePath": "$.episodeLabel",
    "episodeUrlPath": "$.episodeOrder",
    "episodePage": {
      "url": "https://www.sorani.net/anime/mal/@source/episode/@episodeUrl",
      "query": {}
    }
  },
  "antiCrawlerConfig": {
    "enabled": false,
    "captchaType": 1,
    "captchaImage": "",
    "captchaInput": "",
    "captchaButton": "",
    "captchaDetectType": 1,
    "captchaDetectValue": "",
    "captchaScript": ""
  }
}''',
    r'''{
  "deprecated": true,
  "api": "8",
  "type": "anime",
  "name": "huazidm",
  "version": "1.0",
  "muliSources": true,
  "useWebview": true,
  "useNativePlayer": true,
  "usePost": false,
  "useLegacyParser": false,
  "adBlocker": false,
  "userAgent": "",
  "baseURL": "https://www.huazidm.com",
  "searchURL": "",
  "searchList": "",
  "searchName": "",
  "searchResult": "",
  "chapterRoads": "",
  "chapterResult": "",
  "searchMode": "api",
  "chapterMode": "api",
  "searchApiConfig": {
    "request": {
      "method": "GET",
      "url": "https://www.huazidm.com/api/videos",
      "query": {
        "q": "@keyword",
        "page": "1",
        "pageSize": "48"
      }
    },
    "listPath": "$.list[*]",
    "namePath": "$.vodName",
    "sourcePath": "$.vodId"
  },
  "chapterApiConfig": {
    "request": {
      "method": "GET",
      "url": "https://www.huazidm.com/api/videos/@source"
    },
    "format": "nested",
    "roadsPath": "$.data.playSources[*]",
    "roadNamePath": "$.sourceName",
    "episodesPath": "$.episodes[*]",
    "episodeNamePath": "$.name",
    "episodeUrlPath": "",
    "episodePage": {
      "url": "https://www.huazidm.com/#/anime/@source?from=@roadIndex&ep=@episodeNumber",
      "query": {}
    }
  },
  "antiCrawlerConfig": {
    "enabled": false,
    "captchaType": 1,
    "captchaImage": "",
    "captchaInput": "",
    "captchaButton": "",
    "captchaDetectType": 1,
    "captchaDetectValue": "",
    "captchaScript": ""
  }
}''',
    r'''{
  "api": "10",
  "type": "anime",
  "name": "lzizy",
  "version": "1.0.1",
  "muliSources": true,
  "useWebview": false,
  "useNativePlayer": true,
  "usePost": false,
  "useLegacyParser": false,
  "adBlocker": true,
  "userAgent": "",
  "baseURL": "https://lzizy.net/",
  "searchURL": "",
  "searchList": "",
  "searchName": "",
  "searchResult": "",
  "chapterRoads": "",
  "chapterResult": "",
  "referer": "",
  "searchMode": "api",
  "chapterMode": "api",
  "searchApiConfig": {
    "request": {
      "method": "GET",
      "url": "https://lzizy.net/api.php/provide/vod/",
      "headers": {
        "Accept": "application/json",
        "Referer": "https://lzizy.net/"
      },
      "query": {
        "ac": "detail",
        "wd": "@keyword"
      }
    },
    "listPath": "$.list[*]",
    "namePath": "$.vod_name",
    "sourcePath": "$.vod_id"
  },
  "chapterApiConfig": {
    "request": {
      "method": "GET",
      "url": "https://lzizy.net/api.php/provide/vod/",
      "headers": {
        "Accept": "application/json",
        "Referer": "https://lzizy.net/"
      },
      "query": {
        "ac": "detail",
        "ids": "@source"
      }
    },
    "format": "delimited",
    "roadNamesPath": "$.list[0].vod_play_from",
    "roadEpisodesPath": "$.list[0].vod_play_url",
    "roadSeparator": "$$$",
    "episodeSeparator": "#",
    "fieldSeparator": "$"
  }
}
''',
    r'''{
    "api": "9",
    "type": "anime",
    "name": "giriGiriLove",
    "version": "2.7",
    "muliSources": true,
    "useWebview": true,
    "useNativePlayer": true,
    "usePost": false,
    "useLegacyParser": false,
    "adBlocker": false,
    "userAgent": "",
    "baseURL": "https://ani.girigirilove.com",
    "searchMode": "api",
    "chapterMode": "api",
    "searchApiConfig": {
        "request": {
            "method": "GET",
            "url": "https://m3u8.girigirilove.com/api.php/Vod/get_list",
            "query": {
                "vod_name": "@keyword",
                "offset": "0",
                "limit": "24"
            }
        },
        "listPath": "$.info.rows[*]",
        "namePath": "$.vod_name",
        "sourcePath": "$.vod_id",
        "sourceTemplate": ""
    },
    "chapterApiConfig": {
        "request": {
            "method": "GET",
            "url": "https://m3u8.girigirilove.com/api.php/Vod/get_detail",
            "query": {
                "vod_id": "@source"
            }
        },
        "format": "delimited",
        "roadNamesPath": "$.info.vod_play_from",
        "roadEpisodesPath": "$.info.vod_play_url",
        "roadSeparator": "$$$",
        "episodeSeparator": "#",
        "fieldSeparator": "$",
        "episodePage": {
            "url": "https://pl.girigirilove.com/addons/aplyer/atom.php",
            "query": {
                "key": "0",
                "url": "@episodeUrl"
            }
        }
    },
    "searchURL": "",
    "searchList": "",
    "searchName": "",
    "searchResult": "",
    "chapterRoads": "",
    "chapterResult": "",
    "referer": ""
}
''',
  ];
}
