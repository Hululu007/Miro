import 'package:dio/dio.dart';

import '../../../core/constants/reel_emblems.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/models/db_enums.dart';
import 'metadata_models.dart';

/// TMDB + Bangumi 元数据双轨检索与关联推荐服务
///
/// - Bangumi API v0 无需强制 Key 即可检索日漫与番剧（可选附加 Bearer Token）；
/// - TMDB API v3 在用户配置 API Key 或 Bearer Read Access Token 后自动启用；
/// - 并发检索双方并在网络不可用时优雅降级，不影响本地影库体验。
class MetadataService {
  MetadataService({
    Dio? dio,
    this.tmdbApiKey = '',
    this.bangumiToken = '',
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 6),
                receiveTimeout: const Duration(seconds: 8),
                headers: const <String, Object>{
                  'User-Agent': 'ReelLog/1.0 (https://github.com/satakeaya63-source/Miro)',
                  'Accept': 'application/json',
                },
              ),
            );

  static const String tmdbImageBase = 'https://image.tmdb.org/t/p/w500';
  static const String bangumiBaseUrl = 'https://api.bgm.tv';
  static const String tmdbBaseUrl = 'https://api.themoviedb.org/3';

  final Dio _dio;
  final String tmdbApiKey;
  final String bangumiToken;

  bool get hasTmdbKey => tmdbApiKey.trim().isNotEmpty;

  /// 并发搜索 Bangumi 与 TMDB，按相关度合并去重
  Future<List<MetadataCandidate>> search(
    String query, {
    String? categoryFilter,
    int limit = 12,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const <MetadataCandidate>[];

    final tasks = <Future<List<MetadataCandidate>>>[
      searchBangumi(trimmed, limit: limit),
      if (hasTmdbKey) searchTmdb(trimmed, limit: limit),
    ];

    final settled = await Future.wait(
      tasks.map(
        (task) => task.catchError((_) => const <MetadataCandidate>[]),
      ),
    );

    final merged = <MetadataCandidate>[];
    final seenTitles = <String>{};
    for (final batch in settled) {
      for (final item in batch) {
        if (categoryFilter != null &&
            categoryFilter.isNotEmpty &&
            categoryFilter != '全部' &&
            item.category != categoryFilter) {
          continue;
        }
        final normKey = '${item.title.toLowerCase()}_${item.year}';
        if (seenTitles.add(normKey)) {
          merged.add(item);
        }
      }
    }
    return merged.take(limit).toList(growable: false);
  }

  /// Bangumi API v0 检索（日漫 / 三次元剧集）
  Future<List<MetadataCandidate>> searchBangumi(
    String query, {
    int limit = 10,
  }) async {
    final headers = <String, Object>{
      'User-Agent': 'ReelLog/1.0 (https://github.com/satakeaya63-source/Miro)',
      if (bangumiToken.trim().isNotEmpty)
        'Authorization': 'Bearer ${bangumiToken.trim()}',
    };

    final response = await _dio.post<dynamic>(
      '$bangumiBaseUrl/v0/search/subjects',
      queryParameters: <String, Object>{'limit': limit, 'offset': 0},
      data: <String, Object>{
        'keyword': query,
        'filter': <String, Object>{
          // 2 = 动画, 6 = 三次元剧集
          'type': <int>[2, 6],
        },
      },
      options: Options(headers: headers),
    );

    final data = response.data;
    if (data is! Map<String, dynamic>) return const <MetadataCandidate>[];
    final rawList = data['data'];
    if (rawList is! List) return const <MetadataCandidate>[];

    final results = <MetadataCandidate>[];
    for (final raw in rawList) {
      if (raw is! Map<String, dynamic>) continue;
      final id = raw['id'];
      if (id == null) continue;
      final nameCn = (raw['name_cn'] as String?)?.trim() ?? '';
      final name = (raw['name'] as String?)?.trim() ?? '';
      final title = nameCn.isNotEmpty ? nameCn : name;
      if (title.isEmpty) continue;

      final typeCode = (raw['type'] as num?)?.toInt() ?? 2;
      final dateStr = (raw['date'] as String?) ?? '';
      final year = dateStr.length >= 4 ? dateStr.substring(0, 4) : '';
      final eps = (raw['eps'] as num?)?.toInt() ??
          (raw['total_episodes'] as num?)?.toInt() ??
          0;
      final images = raw['images'];
      String? poster;
      if (images is Map<String, dynamic>) {
        poster = (images['large'] as String?) ??
            (images['common'] as String?) ??
            (images['medium'] as String?);
      }
      double? score;
      final ratingMap = raw['rating'];
      if (ratingMap is Map<String, dynamic>) {
        score = (ratingMap['score'] as num?)?.toDouble();
      }

      results.add(
        MetadataCandidate(
          externalId: 'bgm_$id',
          provider: MetadataProviderType.bangumi,
          title: title,
          originalTitle: name,
          category: typeCode == 2
              ? MediaCategories.animeJp
              : MediaCategories.dramaCn,
          year: year,
          posterUrl: poster,
          totalEpisodes: eps,
          overview: (raw['summary'] as String?)?.trim() ?? '',
          rating: score,
          emblemId: ReelEmblems.forSeed(title).id,
        ),
      );
    }
    return results;
  }

  /// TMDB API v3 多媒体检索（电影 / 剧集 / 美漫 / 国产剧）
  Future<List<MetadataCandidate>> searchTmdb(
    String query, {
    int limit = 10,
  }) async {
    final key = tmdbApiKey.trim();
    if (key.isEmpty) return const <MetadataCandidate>[];

    final isBearer = key.length > 40 || key.contains('.');
    final queryParams = <String, Object>{
      'query': query,
      'language': 'zh-CN',
      'include_adult': false,
      if (!isBearer) 'api_key': key,
    };
    final headers = <String, Object>{
      if (isBearer) 'Authorization': 'Bearer $key',
    };

    final response = await _dio.get<dynamic>(
      '$tmdbBaseUrl/search/multi',
      queryParameters: queryParams,
      options: Options(headers: headers),
    );

    final data = response.data;
    if (data is! Map<String, dynamic>) return const <MetadataCandidate>[];
    final rawList = data['results'];
    if (rawList is! List) return const <MetadataCandidate>[];

    final results = <MetadataCandidate>[];
    for (final raw in rawList) {
      if (raw is! Map<String, dynamic>) continue;
      final mediaType = (raw['media_type'] as String?) ?? '';
      if (mediaType != 'tv' && mediaType != 'movie') continue;
      final id = raw['id'];
      if (id == null) continue;

      final title = ((raw['title'] ?? raw['name']) as String?)?.trim() ?? '';
      if (title.isEmpty) continue;
      final origTitle =
          ((raw['original_title'] ?? raw['original_name']) as String?)?.trim() ??
              '';
      final dateStr =
          ((raw['release_date'] ?? raw['first_air_date']) as String?) ?? '';
      final year = dateStr.length >= 4 ? dateStr.substring(0, 4) : '';
      final posterPath = raw['poster_path'] as String?;
      final posterUrl = (posterPath != null && posterPath.isNotEmpty)
          ? '$tmdbImageBase$posterPath'
          : null;
      final score = (raw['vote_average'] as num?)?.toDouble();
      final genreIds = (raw['genre_ids'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<num>()
          .map((e) => e.toInt())
          .toSet();
      final originCountries =
          (raw['origin_country'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<String>()
              .toSet();
      final origLang = (raw['original_language'] as String?) ?? '';

      final category = _classifyTmdbCategory(
        mediaType: mediaType,
        genreIds: genreIds,
        originCountries: originCountries,
        origLang: origLang,
      );

      results.add(
        MetadataCandidate(
          externalId: 'tmdb_${mediaType}_$id',
          provider: MetadataProviderType.tmdb,
          title: title,
          originalTitle: origTitle,
          category: category,
          year: year,
          posterUrl: posterUrl,
          totalEpisodes: mediaType == 'movie' ? 1 : 0,
          overview: (raw['overview'] as String?)?.trim() ?? '',
          rating: score,
          emblemId: ReelEmblems.forSeed(title).id,
        ),
      );
      if (results.length >= limit) break;
    }
    return results;
  }

  /// 猜你喜欢：优先结合本地高时长/高分作品与 TMDB/Bangumi 关联接口计算，离线时无缝回退至本地高契合待看作品
  Future<LibraryRecommendation?> computeRecommendation({
    required List<MediaItem> library,
    required Map<String, int> durationByMediaId,
    required Map<String, double> ratingByMediaId,
    bool allowRemote = false,
  }) async {
    if (library.isEmpty) return null;

    // 找出用户观看耗时最长或评分最高的作品作为种子
    MediaItem? anchor;
    double bestScore = -1;
    for (final item in library) {
      final dur = durationByMediaId[item.id] ?? 0;
      final rate = ratingByMediaId[item.id] ?? 0;
      final score = dur / 60.0 + rate * 45.0;
      if (score > bestScore) {
        bestScore = score;
        anchor = item;
      }
    }

    // 联网模式下尝试查询 TMDB 关联推荐
    if (allowRemote && hasTmdbKey && anchor != null && anchor.id.startsWith('tmdb_')) {
      final parts = anchor.id.split('_');
      if (parts.length == 3 && int.tryParse(parts[2]) != null) {
        try {
          final remote = await _fetchTmdbRelated(
            mediaType: parts[1],
            tmdbId: parts[2],
            existingIds: library.map((e) => e.id).toSet(),
          );
          if (remote != null) {
            return LibraryRecommendation(
              title: '${remote.title}${remote.year.isNotEmpty ? ' · ${remote.year}' : ''}',
              subtitle: remote.overview.isNotEmpty
                  ? remote.overview
                  : '${remote.category} · TMDB 关联推荐',
              reasonLabel: '✦ FOR YOU · 基于《${anchor.title}》的 TMDB 关联推荐',
              remoteCandidate: remote,
            );
          }
        } catch (_) {
          // 网络失败时平滑回退本地推荐
        }
      }
    }

    // 本地智能回退：优先挑出「想看」列表中的作品（与 prototype.html 的《千年女优》体验一致）
    final wishlist = library
        .where((m) => MediaStatus.fromDb(m.status) == MediaStatus.wishlist)
        .toList(growable: false);

    final candidate = wishlist.isNotEmpty
        ? wishlist.first
        : library.firstWhere(
            (m) => m.id != anchor?.id,
            orElse: () => library.first,
          );

    final epHint = candidate.currentEpTitle?.trim().isNotEmpty == true
        ? '${candidate.title} · ${candidate.currentEpTitle}'
        : candidate.title;
    final reason = anchor != null && anchor.id != candidate.id
        ? '✦ FOR YOU · 基于你对《${anchor.title}》的高时长记录推荐'
        : '✦ FOR YOU · 基于你的高时长记录推荐';

    return LibraryRecommendation(
      title: epHint,
      subtitle: '${candidate.category} · ${MediaStatus.fromDb(candidate.status).label}',
      reasonLabel: reason,
      localMedia: candidate,
    );
  }

  Future<MetadataCandidate?> _fetchTmdbRelated({
    required String mediaType,
    required String tmdbId,
    required Set<String> existingIds,
  }) async {
    final key = tmdbApiKey.trim();
    final isBearer = key.length > 40 || key.contains('.');
    final response = await _dio.get<dynamic>(
      '$tmdbBaseUrl/$mediaType/$tmdbId/recommendations',
      queryParameters: <String, Object>{
        'language': 'zh-CN',
        if (!isBearer) 'api_key': key,
      },
      options: Options(
        headers: <String, Object>{
          if (isBearer) 'Authorization': 'Bearer $key',
        },
      ),
    );
    final data = response.data;
    if (data is! Map<String, dynamic>) return null;
    final results = data['results'];
    if (results is! List) return null;
    for (final raw in results) {
      if (raw is! Map<String, dynamic>) continue;
      final id = raw['id'];
      if (id == null) continue;
      final extId = 'tmdb_${mediaType}_$id';
      if (existingIds.contains(extId)) continue;
      final title = ((raw['title'] ?? raw['name']) as String?)?.trim() ?? '';
      if (title.isEmpty) continue;
      final dateStr =
          ((raw['release_date'] ?? raw['first_air_date']) as String?) ?? '';
      final posterPath = raw['poster_path'] as String?;
      return MetadataCandidate(
        externalId: extId,
        provider: MetadataProviderType.tmdb,
        title: title,
        category: mediaType == 'movie'
            ? MediaCategories.movie
            : MediaCategories.animeJp,
        year: dateStr.length >= 4 ? dateStr.substring(0, 4) : '',
        posterUrl: posterPath != null ? '$tmdbImageBase$posterPath' : null,
        totalEpisodes: mediaType == 'movie' ? 1 : 0,
        overview: (raw['overview'] as String?)?.trim() ?? '',
        rating: (raw['vote_average'] as num?)?.toDouble(),
        emblemId: ReelEmblems.forSeed(title).id,
      );
    }
    return null;
  }

  static String _classifyTmdbCategory({
    required String mediaType,
    required Set<int> genreIds,
    required Set<String> originCountries,
    required String origLang,
  }) {
    if (mediaType == 'movie') return MediaCategories.movie;
    final isAnimation = genreIds.contains(16);
    if (isAnimation) {
      if (origLang == 'ja' || originCountries.contains('JP')) {
        return MediaCategories.animeJp;
      }
      return MediaCategories.animeUs;
    }
    if (origLang == 'zh' ||
        originCountries.contains('CN') ||
        originCountries.contains('TW') ||
        originCountries.contains('HK')) {
      return MediaCategories.dramaCn;
    }
    return MediaCategories.dramaCn;
  }
}
