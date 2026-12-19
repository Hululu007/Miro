import 'dart:convert';

import 'package:dio/dio.dart';

import '../../sources/services/source_aggregator_service.dart';

/// 片库目录项（红牛资源 MacCMS 接口，12 万+ 条目，分页可翻）
class CatalogEntry {
  const CatalogEntry({
    required this.id,
    required this.title,
    required this.posterUrl,
    required this.year,
    required this.area,
    required this.category,
    required this.episodeLabel,
    required this.overview,
    this.streamUrl,
  });

  final String id;
  final String title;
  final String posterUrl;
  final String year;
  final String area;
  final String category;
  final String episodeLabel;
  final String overview;
  final String? streamUrl;
}

class CatalogPage {
  const CatalogPage({required this.items, required this.hasMore});

  final List<CatalogEntry> items;
  final bool hasMore;
}

class MaccmsCatalogService {
  MaccmsCatalogService({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 8),
              receiveTimeout: const Duration(seconds: 12),
            ),
          );

  final Dio _dio;

  static const String _baseUrl =
      'https://www.hongniuzy2.com/api.php/provide/vod/';
  static const String _ua =
      'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';

  /// MacCMS 的 t 参数只认叶子分类；父分类（1 电影 / 2 连续剧）几乎没条目。
  static const List<(int, String, String)> tabs = <(int, String, String)>[
    (5, '动作片', '电影'),
    (6, '喜剧片', '电影'),
    (8, '科幻片', '电影'),
    (10, '剧情片', '电影'),
    (7, '爱情片', '电影'),
    (9, '恐怖片', '电影'),
    (11, '战争片', '电影'),
    (12, '国产剧', '国产剧'),
    (15, '欧美剧', '国产剧'),
    (18, '韩剧', '国产剧'),
    (14, '日剧', '国产剧'),
    (37, '日本动漫', '日漫'),
    (36, '中国动漫', '日漫'),
    (20, '动漫电影', '日漫'),
    (3, '综艺', '其他'),
    (19, '纪录片', '其他'),
  ];

  /// 不带叶子分类拉全量时，用接口返回的 type_name 归到馆藏分区
  static String categoryForName(String name) {
    if (name.contains('动漫') || name.contains('动画')) return '日漫';
    if (name.contains('电影') || name.endsWith('片')) return '电影';
    if (name.contains('剧')) return '国产剧';
    return '其他';
  }

  static String categoryFor(int typeId) {
    for (final tab in tabs) {
      if (tab.$1 == typeId) return tab.$3;
    }
    return '其他';
  }

  Future<CatalogPage> fetchPage({
    int? typeId,
    String query = '',
    required int page,
    int pageSize = 24,
  }) async {
    final response = await _dio.get<dynamic>(
      _baseUrl,
      queryParameters: <String, Object>{
        'ac': 'detail',
        't': ?typeId,
        if (query.trim().isNotEmpty) 'wd': query.trim(),
        'pg': page,
        'pagesize': pageSize,
      },
      options: Options(
        responseType: ResponseType.json,
        headers: <String, Object>{'User-Agent': _ua},
      ),
    );
    var data = response.data;
    if (data is String) {
      try {
        data = jsonDecode(data);
      } catch (_) {
        return const CatalogPage(items: [], hasMore: false);
      }
    }
    if (data is! Map) return const CatalogPage(items: [], hasMore: false);
    final list = data['list'];
    if (list is! List) return const CatalogPage(items: [], hasMore: false);
    final pageCount = (data['pagecount'] as num?)?.toInt() ?? 0;
    final items = <CatalogEntry>[];
    for (final raw in list) {
      if (raw is! Map) continue;
      final id = raw['vod_id']?.toString() ?? '';
      final title = (raw['vod_name'] as String?)?.trim() ?? '';
      if (id.isEmpty || title.isEmpty) continue;
      final playUrl = SourceAggregatorService.sanitizeStreamUrl(
        (raw['vod_play_url'] as String?) ?? '',
      );
      final remark = (raw['vod_remark'] as String?)?.trim() ?? '';
      final typeName = (raw['type_name'] as String?)?.trim() ?? '';
      items.add(
        CatalogEntry(
          id: 'hongniu_$id',
          title: title,
          posterUrl: (raw['vod_pic'] as String?)?.trim() ?? '',
          year: raw['vod_year']?.toString().trim() ?? '',
          area: (raw['vod_area'] as String?)?.trim() ?? '',
          category: typeId != null
              ? categoryFor(typeId)
              : categoryForName(typeName),
          episodeLabel: remark,
          overview: (raw['vod_content'] as String?)?.trim() ?? '',
          streamUrl: playUrl,
        ),
      );
    }
    return CatalogPage(items: items, hasMore: page < pageCount);
  }
}
