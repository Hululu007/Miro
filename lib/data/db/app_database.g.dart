// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $MediaItemsTable extends MediaItems
    with TableInfo<$MediaItemsTable, MediaItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MediaItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _posterUrlMeta = const VerificationMeta(
    'posterUrl',
  );
  @override
  late final GeneratedColumn<String> posterUrl = GeneratedColumn<String>(
    'poster_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('wishlist'),
  );
  static const VerificationMeta _totalEpisodesMeta = const VerificationMeta(
    'totalEpisodes',
  );
  @override
  late final GeneratedColumn<int> totalEpisodes = GeneratedColumn<int>(
    'total_episodes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _currentEpisodeMeta = const VerificationMeta(
    'currentEpisode',
  );
  @override
  late final GeneratedColumn<int> currentEpisode = GeneratedColumn<int>(
    'current_episode',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _currentEpTitleMeta = const VerificationMeta(
    'currentEpTitle',
  );
  @override
  late final GeneratedColumn<String> currentEpTitle = GeneratedColumn<String>(
    'current_ep_title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastPositionSecMeta = const VerificationMeta(
    'lastPositionSec',
  );
  @override
  late final GeneratedColumn<int> lastPositionSec = GeneratedColumn<int>(
    'last_position_sec',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _airWeekdayMeta = const VerificationMeta(
    'airWeekday',
  );
  @override
  late final GeneratedColumn<int> airWeekday = GeneratedColumn<int>(
    'air_weekday',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _metaJsonMeta = const VerificationMeta(
    'metaJson',
  );
  @override
  late final GeneratedColumn<String> metaJson = GeneratedColumn<String>(
    'meta_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    category,
    posterUrl,
    status,
    totalEpisodes,
    currentEpisode,
    currentEpTitle,
    lastPositionSec,
    airWeekday,
    metaJson,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'media_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<MediaItem> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('poster_url')) {
      context.handle(
        _posterUrlMeta,
        posterUrl.isAcceptableOrUnknown(data['poster_url']!, _posterUrlMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('total_episodes')) {
      context.handle(
        _totalEpisodesMeta,
        totalEpisodes.isAcceptableOrUnknown(
          data['total_episodes']!,
          _totalEpisodesMeta,
        ),
      );
    }
    if (data.containsKey('current_episode')) {
      context.handle(
        _currentEpisodeMeta,
        currentEpisode.isAcceptableOrUnknown(
          data['current_episode']!,
          _currentEpisodeMeta,
        ),
      );
    }
    if (data.containsKey('current_ep_title')) {
      context.handle(
        _currentEpTitleMeta,
        currentEpTitle.isAcceptableOrUnknown(
          data['current_ep_title']!,
          _currentEpTitleMeta,
        ),
      );
    }
    if (data.containsKey('last_position_sec')) {
      context.handle(
        _lastPositionSecMeta,
        lastPositionSec.isAcceptableOrUnknown(
          data['last_position_sec']!,
          _lastPositionSecMeta,
        ),
      );
    }
    if (data.containsKey('air_weekday')) {
      context.handle(
        _airWeekdayMeta,
        airWeekday.isAcceptableOrUnknown(data['air_weekday']!, _airWeekdayMeta),
      );
    }
    if (data.containsKey('meta_json')) {
      context.handle(
        _metaJsonMeta,
        metaJson.isAcceptableOrUnknown(data['meta_json']!, _metaJsonMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MediaItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MediaItem(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      posterUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}poster_url'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      totalEpisodes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_episodes'],
      )!,
      currentEpisode: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}current_episode'],
      )!,
      currentEpTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}current_ep_title'],
      ),
      lastPositionSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_position_sec'],
      )!,
      airWeekday: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}air_weekday'],
      ),
      metaJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}meta_json'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $MediaItemsTable createAlias(String alias) {
    return $MediaItemsTable(attachedDatabase, alias);
  }
}

class MediaItem extends DataClass implements Insertable<MediaItem> {
  final String id;
  final String title;
  final String category;
  final String? posterUrl;

  /// watching / wishlist / completed / on_hold / dropped
  final String status;
  final int totalEpisodes;
  final int currentEpisode;
  final String? currentEpTitle;
  final int lastPositionSec;

  /// 连载更新星期几（1=周一 .. 7=周日）
  final int? airWeekday;

  /// 扩展元数据 JSON（年份、默认徽标、导演、制作公司、简介等）
  final String? metaJson;
  final DateTime updatedAt;
  const MediaItem({
    required this.id,
    required this.title,
    required this.category,
    this.posterUrl,
    required this.status,
    required this.totalEpisodes,
    required this.currentEpisode,
    this.currentEpTitle,
    required this.lastPositionSec,
    this.airWeekday,
    this.metaJson,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['category'] = Variable<String>(category);
    if (!nullToAbsent || posterUrl != null) {
      map['poster_url'] = Variable<String>(posterUrl);
    }
    map['status'] = Variable<String>(status);
    map['total_episodes'] = Variable<int>(totalEpisodes);
    map['current_episode'] = Variable<int>(currentEpisode);
    if (!nullToAbsent || currentEpTitle != null) {
      map['current_ep_title'] = Variable<String>(currentEpTitle);
    }
    map['last_position_sec'] = Variable<int>(lastPositionSec);
    if (!nullToAbsent || airWeekday != null) {
      map['air_weekday'] = Variable<int>(airWeekday);
    }
    if (!nullToAbsent || metaJson != null) {
      map['meta_json'] = Variable<String>(metaJson);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  MediaItemsCompanion toCompanion(bool nullToAbsent) {
    return MediaItemsCompanion(
      id: Value(id),
      title: Value(title),
      category: Value(category),
      posterUrl: posterUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(posterUrl),
      status: Value(status),
      totalEpisodes: Value(totalEpisodes),
      currentEpisode: Value(currentEpisode),
      currentEpTitle: currentEpTitle == null && nullToAbsent
          ? const Value.absent()
          : Value(currentEpTitle),
      lastPositionSec: Value(lastPositionSec),
      airWeekday: airWeekday == null && nullToAbsent
          ? const Value.absent()
          : Value(airWeekday),
      metaJson: metaJson == null && nullToAbsent
          ? const Value.absent()
          : Value(metaJson),
      updatedAt: Value(updatedAt),
    );
  }

  factory MediaItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MediaItem(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      category: serializer.fromJson<String>(json['category']),
      posterUrl: serializer.fromJson<String?>(json['posterUrl']),
      status: serializer.fromJson<String>(json['status']),
      totalEpisodes: serializer.fromJson<int>(json['totalEpisodes']),
      currentEpisode: serializer.fromJson<int>(json['currentEpisode']),
      currentEpTitle: serializer.fromJson<String?>(json['currentEpTitle']),
      lastPositionSec: serializer.fromJson<int>(json['lastPositionSec']),
      airWeekday: serializer.fromJson<int?>(json['airWeekday']),
      metaJson: serializer.fromJson<String?>(json['metaJson']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'category': serializer.toJson<String>(category),
      'posterUrl': serializer.toJson<String?>(posterUrl),
      'status': serializer.toJson<String>(status),
      'totalEpisodes': serializer.toJson<int>(totalEpisodes),
      'currentEpisode': serializer.toJson<int>(currentEpisode),
      'currentEpTitle': serializer.toJson<String?>(currentEpTitle),
      'lastPositionSec': serializer.toJson<int>(lastPositionSec),
      'airWeekday': serializer.toJson<int?>(airWeekday),
      'metaJson': serializer.toJson<String?>(metaJson),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  MediaItem copyWith({
    String? id,
    String? title,
    String? category,
    Value<String?> posterUrl = const Value.absent(),
    String? status,
    int? totalEpisodes,
    int? currentEpisode,
    Value<String?> currentEpTitle = const Value.absent(),
    int? lastPositionSec,
    Value<int?> airWeekday = const Value.absent(),
    Value<String?> metaJson = const Value.absent(),
    DateTime? updatedAt,
  }) => MediaItem(
    id: id ?? this.id,
    title: title ?? this.title,
    category: category ?? this.category,
    posterUrl: posterUrl.present ? posterUrl.value : this.posterUrl,
    status: status ?? this.status,
    totalEpisodes: totalEpisodes ?? this.totalEpisodes,
    currentEpisode: currentEpisode ?? this.currentEpisode,
    currentEpTitle: currentEpTitle.present
        ? currentEpTitle.value
        : this.currentEpTitle,
    lastPositionSec: lastPositionSec ?? this.lastPositionSec,
    airWeekday: airWeekday.present ? airWeekday.value : this.airWeekday,
    metaJson: metaJson.present ? metaJson.value : this.metaJson,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  MediaItem copyWithCompanion(MediaItemsCompanion data) {
    return MediaItem(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      category: data.category.present ? data.category.value : this.category,
      posterUrl: data.posterUrl.present ? data.posterUrl.value : this.posterUrl,
      status: data.status.present ? data.status.value : this.status,
      totalEpisodes: data.totalEpisodes.present
          ? data.totalEpisodes.value
          : this.totalEpisodes,
      currentEpisode: data.currentEpisode.present
          ? data.currentEpisode.value
          : this.currentEpisode,
      currentEpTitle: data.currentEpTitle.present
          ? data.currentEpTitle.value
          : this.currentEpTitle,
      lastPositionSec: data.lastPositionSec.present
          ? data.lastPositionSec.value
          : this.lastPositionSec,
      airWeekday: data.airWeekday.present
          ? data.airWeekday.value
          : this.airWeekday,
      metaJson: data.metaJson.present ? data.metaJson.value : this.metaJson,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MediaItem(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('category: $category, ')
          ..write('posterUrl: $posterUrl, ')
          ..write('status: $status, ')
          ..write('totalEpisodes: $totalEpisodes, ')
          ..write('currentEpisode: $currentEpisode, ')
          ..write('currentEpTitle: $currentEpTitle, ')
          ..write('lastPositionSec: $lastPositionSec, ')
          ..write('airWeekday: $airWeekday, ')
          ..write('metaJson: $metaJson, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    category,
    posterUrl,
    status,
    totalEpisodes,
    currentEpisode,
    currentEpTitle,
    lastPositionSec,
    airWeekday,
    metaJson,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MediaItem &&
          other.id == this.id &&
          other.title == this.title &&
          other.category == this.category &&
          other.posterUrl == this.posterUrl &&
          other.status == this.status &&
          other.totalEpisodes == this.totalEpisodes &&
          other.currentEpisode == this.currentEpisode &&
          other.currentEpTitle == this.currentEpTitle &&
          other.lastPositionSec == this.lastPositionSec &&
          other.airWeekday == this.airWeekday &&
          other.metaJson == this.metaJson &&
          other.updatedAt == this.updatedAt);
}

class MediaItemsCompanion extends UpdateCompanion<MediaItem> {
  final Value<String> id;
  final Value<String> title;
  final Value<String> category;
  final Value<String?> posterUrl;
  final Value<String> status;
  final Value<int> totalEpisodes;
  final Value<int> currentEpisode;
  final Value<String?> currentEpTitle;
  final Value<int> lastPositionSec;
  final Value<int?> airWeekday;
  final Value<String?> metaJson;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const MediaItemsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.category = const Value.absent(),
    this.posterUrl = const Value.absent(),
    this.status = const Value.absent(),
    this.totalEpisodes = const Value.absent(),
    this.currentEpisode = const Value.absent(),
    this.currentEpTitle = const Value.absent(),
    this.lastPositionSec = const Value.absent(),
    this.airWeekday = const Value.absent(),
    this.metaJson = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MediaItemsCompanion.insert({
    required String id,
    required String title,
    required String category,
    this.posterUrl = const Value.absent(),
    this.status = const Value.absent(),
    this.totalEpisodes = const Value.absent(),
    this.currentEpisode = const Value.absent(),
    this.currentEpTitle = const Value.absent(),
    this.lastPositionSec = const Value.absent(),
    this.airWeekday = const Value.absent(),
    this.metaJson = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       category = Value(category),
       updatedAt = Value(updatedAt);
  static Insertable<MediaItem> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? category,
    Expression<String>? posterUrl,
    Expression<String>? status,
    Expression<int>? totalEpisodes,
    Expression<int>? currentEpisode,
    Expression<String>? currentEpTitle,
    Expression<int>? lastPositionSec,
    Expression<int>? airWeekday,
    Expression<String>? metaJson,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (category != null) 'category': category,
      if (posterUrl != null) 'poster_url': posterUrl,
      if (status != null) 'status': status,
      if (totalEpisodes != null) 'total_episodes': totalEpisodes,
      if (currentEpisode != null) 'current_episode': currentEpisode,
      if (currentEpTitle != null) 'current_ep_title': currentEpTitle,
      if (lastPositionSec != null) 'last_position_sec': lastPositionSec,
      if (airWeekday != null) 'air_weekday': airWeekday,
      if (metaJson != null) 'meta_json': metaJson,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MediaItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<String>? category,
    Value<String?>? posterUrl,
    Value<String>? status,
    Value<int>? totalEpisodes,
    Value<int>? currentEpisode,
    Value<String?>? currentEpTitle,
    Value<int>? lastPositionSec,
    Value<int?>? airWeekday,
    Value<String?>? metaJson,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return MediaItemsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      posterUrl: posterUrl ?? this.posterUrl,
      status: status ?? this.status,
      totalEpisodes: totalEpisodes ?? this.totalEpisodes,
      currentEpisode: currentEpisode ?? this.currentEpisode,
      currentEpTitle: currentEpTitle ?? this.currentEpTitle,
      lastPositionSec: lastPositionSec ?? this.lastPositionSec,
      airWeekday: airWeekday ?? this.airWeekday,
      metaJson: metaJson ?? this.metaJson,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (posterUrl.present) {
      map['poster_url'] = Variable<String>(posterUrl.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (totalEpisodes.present) {
      map['total_episodes'] = Variable<int>(totalEpisodes.value);
    }
    if (currentEpisode.present) {
      map['current_episode'] = Variable<int>(currentEpisode.value);
    }
    if (currentEpTitle.present) {
      map['current_ep_title'] = Variable<String>(currentEpTitle.value);
    }
    if (lastPositionSec.present) {
      map['last_position_sec'] = Variable<int>(lastPositionSec.value);
    }
    if (airWeekday.present) {
      map['air_weekday'] = Variable<int>(airWeekday.value);
    }
    if (metaJson.present) {
      map['meta_json'] = Variable<String>(metaJson.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MediaItemsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('category: $category, ')
          ..write('posterUrl: $posterUrl, ')
          ..write('status: $status, ')
          ..write('totalEpisodes: $totalEpisodes, ')
          ..write('currentEpisode: $currentEpisode, ')
          ..write('currentEpTitle: $currentEpTitle, ')
          ..write('lastPositionSec: $lastPositionSec, ')
          ..write('airWeekday: $airWeekday, ')
          ..write('metaJson: $metaJson, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WatchSessionsTable extends WatchSessions
    with TableInfo<$WatchSessionsTable, WatchSession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WatchSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mediaIdMeta = const VerificationMeta(
    'mediaId',
  );
  @override
  late final GeneratedColumn<String> mediaId = GeneratedColumn<String>(
    'media_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _episodeNumMeta = const VerificationMeta(
    'episodeNum',
  );
  @override
  late final GeneratedColumn<int> episodeNum = GeneratedColumn<int>(
    'episode_num',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _episodeTitleMeta = const VerificationMeta(
    'episodeTitle',
  );
  @override
  late final GeneratedColumn<String> episodeTitle = GeneratedColumn<String>(
    'episode_title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startTimeMeta = const VerificationMeta(
    'startTime',
  );
  @override
  late final GeneratedColumn<DateTime> startTime = GeneratedColumn<DateTime>(
    'start_time',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endTimeMeta = const VerificationMeta(
    'endTime',
  );
  @override
  late final GeneratedColumn<DateTime> endTime = GeneratedColumn<DateTime>(
    'end_time',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _wallDurationSecMeta = const VerificationMeta(
    'wallDurationSec',
  );
  @override
  late final GeneratedColumn<int> wallDurationSec = GeneratedColumn<int>(
    'wall_duration_sec',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mediaDurationSecMeta = const VerificationMeta(
    'mediaDurationSec',
  );
  @override
  late final GeneratedColumn<int> mediaDurationSec = GeneratedColumn<int>(
    'media_duration_sec',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _playbackSpeedMeta = const VerificationMeta(
    'playbackSpeed',
  );
  @override
  late final GeneratedColumn<double> playbackSpeed = GeneratedColumn<double>(
    'playback_speed',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(1.0),
  );
  static const VerificationMeta _rewatchCountMeta = const VerificationMeta(
    'rewatchCount',
  );
  @override
  late final GeneratedColumn<int> rewatchCount = GeneratedColumn<int>(
    'rewatch_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _deviceTypeMeta = const VerificationMeta(
    'deviceType',
  );
  @override
  late final GeneratedColumn<String> deviceType = GeneratedColumn<String>(
    'device_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isManualMeta = const VerificationMeta(
    'isManual',
  );
  @override
  late final GeneratedColumn<bool> isManual = GeneratedColumn<bool>(
    'is_manual',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_manual" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    sessionId,
    mediaId,
    episodeNum,
    episodeTitle,
    startTime,
    endTime,
    wallDurationSec,
    mediaDurationSec,
    playbackSpeed,
    rewatchCount,
    deviceType,
    isManual,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'watch_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<WatchSession> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('media_id')) {
      context.handle(
        _mediaIdMeta,
        mediaId.isAcceptableOrUnknown(data['media_id']!, _mediaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_mediaIdMeta);
    }
    if (data.containsKey('episode_num')) {
      context.handle(
        _episodeNumMeta,
        episodeNum.isAcceptableOrUnknown(data['episode_num']!, _episodeNumMeta),
      );
    }
    if (data.containsKey('episode_title')) {
      context.handle(
        _episodeTitleMeta,
        episodeTitle.isAcceptableOrUnknown(
          data['episode_title']!,
          _episodeTitleMeta,
        ),
      );
    }
    if (data.containsKey('start_time')) {
      context.handle(
        _startTimeMeta,
        startTime.isAcceptableOrUnknown(data['start_time']!, _startTimeMeta),
      );
    } else if (isInserting) {
      context.missing(_startTimeMeta);
    }
    if (data.containsKey('end_time')) {
      context.handle(
        _endTimeMeta,
        endTime.isAcceptableOrUnknown(data['end_time']!, _endTimeMeta),
      );
    } else if (isInserting) {
      context.missing(_endTimeMeta);
    }
    if (data.containsKey('wall_duration_sec')) {
      context.handle(
        _wallDurationSecMeta,
        wallDurationSec.isAcceptableOrUnknown(
          data['wall_duration_sec']!,
          _wallDurationSecMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_wallDurationSecMeta);
    }
    if (data.containsKey('media_duration_sec')) {
      context.handle(
        _mediaDurationSecMeta,
        mediaDurationSec.isAcceptableOrUnknown(
          data['media_duration_sec']!,
          _mediaDurationSecMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_mediaDurationSecMeta);
    }
    if (data.containsKey('playback_speed')) {
      context.handle(
        _playbackSpeedMeta,
        playbackSpeed.isAcceptableOrUnknown(
          data['playback_speed']!,
          _playbackSpeedMeta,
        ),
      );
    }
    if (data.containsKey('rewatch_count')) {
      context.handle(
        _rewatchCountMeta,
        rewatchCount.isAcceptableOrUnknown(
          data['rewatch_count']!,
          _rewatchCountMeta,
        ),
      );
    }
    if (data.containsKey('device_type')) {
      context.handle(
        _deviceTypeMeta,
        deviceType.isAcceptableOrUnknown(data['device_type']!, _deviceTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceTypeMeta);
    }
    if (data.containsKey('is_manual')) {
      context.handle(
        _isManualMeta,
        isManual.isAcceptableOrUnknown(data['is_manual']!, _isManualMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sessionId};
  @override
  WatchSession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WatchSession(
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      )!,
      mediaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}media_id'],
      )!,
      episodeNum: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}episode_num'],
      )!,
      episodeTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}episode_title'],
      ),
      startTime: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}start_time'],
      )!,
      endTime: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}end_time'],
      )!,
      wallDurationSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}wall_duration_sec'],
      )!,
      mediaDurationSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}media_duration_sec'],
      )!,
      playbackSpeed: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}playback_speed'],
      )!,
      rewatchCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rewatch_count'],
      )!,
      deviceType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_type'],
      )!,
      isManual: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_manual'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $WatchSessionsTable createAlias(String alias) {
    return $WatchSessionsTable(attachedDatabase, alias);
  }
}

class WatchSession extends DataClass implements Insertable<WatchSession> {
  final String sessionId;
  final String mediaId;
  final int episodeNum;
  final String? episodeTitle;
  final DateTime startTime;
  final DateTime endTime;

  /// 真实物理耗时（秒）
  final int wallDurationSec;

  /// 影片推进时长（秒）
  final int mediaDurationSec;
  final double playbackSpeed;

  /// 观看遍数（TAKE）
  final int rewatchCount;

  /// android_phone / ipad
  final String deviceType;

  /// 是否手动场记板补录
  final bool isManual;
  final DateTime createdAt;
  const WatchSession({
    required this.sessionId,
    required this.mediaId,
    required this.episodeNum,
    this.episodeTitle,
    required this.startTime,
    required this.endTime,
    required this.wallDurationSec,
    required this.mediaDurationSec,
    required this.playbackSpeed,
    required this.rewatchCount,
    required this.deviceType,
    required this.isManual,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['session_id'] = Variable<String>(sessionId);
    map['media_id'] = Variable<String>(mediaId);
    map['episode_num'] = Variable<int>(episodeNum);
    if (!nullToAbsent || episodeTitle != null) {
      map['episode_title'] = Variable<String>(episodeTitle);
    }
    map['start_time'] = Variable<DateTime>(startTime);
    map['end_time'] = Variable<DateTime>(endTime);
    map['wall_duration_sec'] = Variable<int>(wallDurationSec);
    map['media_duration_sec'] = Variable<int>(mediaDurationSec);
    map['playback_speed'] = Variable<double>(playbackSpeed);
    map['rewatch_count'] = Variable<int>(rewatchCount);
    map['device_type'] = Variable<String>(deviceType);
    map['is_manual'] = Variable<bool>(isManual);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  WatchSessionsCompanion toCompanion(bool nullToAbsent) {
    return WatchSessionsCompanion(
      sessionId: Value(sessionId),
      mediaId: Value(mediaId),
      episodeNum: Value(episodeNum),
      episodeTitle: episodeTitle == null && nullToAbsent
          ? const Value.absent()
          : Value(episodeTitle),
      startTime: Value(startTime),
      endTime: Value(endTime),
      wallDurationSec: Value(wallDurationSec),
      mediaDurationSec: Value(mediaDurationSec),
      playbackSpeed: Value(playbackSpeed),
      rewatchCount: Value(rewatchCount),
      deviceType: Value(deviceType),
      isManual: Value(isManual),
      createdAt: Value(createdAt),
    );
  }

  factory WatchSession.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WatchSession(
      sessionId: serializer.fromJson<String>(json['sessionId']),
      mediaId: serializer.fromJson<String>(json['mediaId']),
      episodeNum: serializer.fromJson<int>(json['episodeNum']),
      episodeTitle: serializer.fromJson<String?>(json['episodeTitle']),
      startTime: serializer.fromJson<DateTime>(json['startTime']),
      endTime: serializer.fromJson<DateTime>(json['endTime']),
      wallDurationSec: serializer.fromJson<int>(json['wallDurationSec']),
      mediaDurationSec: serializer.fromJson<int>(json['mediaDurationSec']),
      playbackSpeed: serializer.fromJson<double>(json['playbackSpeed']),
      rewatchCount: serializer.fromJson<int>(json['rewatchCount']),
      deviceType: serializer.fromJson<String>(json['deviceType']),
      isManual: serializer.fromJson<bool>(json['isManual']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sessionId': serializer.toJson<String>(sessionId),
      'mediaId': serializer.toJson<String>(mediaId),
      'episodeNum': serializer.toJson<int>(episodeNum),
      'episodeTitle': serializer.toJson<String?>(episodeTitle),
      'startTime': serializer.toJson<DateTime>(startTime),
      'endTime': serializer.toJson<DateTime>(endTime),
      'wallDurationSec': serializer.toJson<int>(wallDurationSec),
      'mediaDurationSec': serializer.toJson<int>(mediaDurationSec),
      'playbackSpeed': serializer.toJson<double>(playbackSpeed),
      'rewatchCount': serializer.toJson<int>(rewatchCount),
      'deviceType': serializer.toJson<String>(deviceType),
      'isManual': serializer.toJson<bool>(isManual),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  WatchSession copyWith({
    String? sessionId,
    String? mediaId,
    int? episodeNum,
    Value<String?> episodeTitle = const Value.absent(),
    DateTime? startTime,
    DateTime? endTime,
    int? wallDurationSec,
    int? mediaDurationSec,
    double? playbackSpeed,
    int? rewatchCount,
    String? deviceType,
    bool? isManual,
    DateTime? createdAt,
  }) => WatchSession(
    sessionId: sessionId ?? this.sessionId,
    mediaId: mediaId ?? this.mediaId,
    episodeNum: episodeNum ?? this.episodeNum,
    episodeTitle: episodeTitle.present ? episodeTitle.value : this.episodeTitle,
    startTime: startTime ?? this.startTime,
    endTime: endTime ?? this.endTime,
    wallDurationSec: wallDurationSec ?? this.wallDurationSec,
    mediaDurationSec: mediaDurationSec ?? this.mediaDurationSec,
    playbackSpeed: playbackSpeed ?? this.playbackSpeed,
    rewatchCount: rewatchCount ?? this.rewatchCount,
    deviceType: deviceType ?? this.deviceType,
    isManual: isManual ?? this.isManual,
    createdAt: createdAt ?? this.createdAt,
  );
  WatchSession copyWithCompanion(WatchSessionsCompanion data) {
    return WatchSession(
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      mediaId: data.mediaId.present ? data.mediaId.value : this.mediaId,
      episodeNum: data.episodeNum.present
          ? data.episodeNum.value
          : this.episodeNum,
      episodeTitle: data.episodeTitle.present
          ? data.episodeTitle.value
          : this.episodeTitle,
      startTime: data.startTime.present ? data.startTime.value : this.startTime,
      endTime: data.endTime.present ? data.endTime.value : this.endTime,
      wallDurationSec: data.wallDurationSec.present
          ? data.wallDurationSec.value
          : this.wallDurationSec,
      mediaDurationSec: data.mediaDurationSec.present
          ? data.mediaDurationSec.value
          : this.mediaDurationSec,
      playbackSpeed: data.playbackSpeed.present
          ? data.playbackSpeed.value
          : this.playbackSpeed,
      rewatchCount: data.rewatchCount.present
          ? data.rewatchCount.value
          : this.rewatchCount,
      deviceType: data.deviceType.present
          ? data.deviceType.value
          : this.deviceType,
      isManual: data.isManual.present ? data.isManual.value : this.isManual,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WatchSession(')
          ..write('sessionId: $sessionId, ')
          ..write('mediaId: $mediaId, ')
          ..write('episodeNum: $episodeNum, ')
          ..write('episodeTitle: $episodeTitle, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('wallDurationSec: $wallDurationSec, ')
          ..write('mediaDurationSec: $mediaDurationSec, ')
          ..write('playbackSpeed: $playbackSpeed, ')
          ..write('rewatchCount: $rewatchCount, ')
          ..write('deviceType: $deviceType, ')
          ..write('isManual: $isManual, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    sessionId,
    mediaId,
    episodeNum,
    episodeTitle,
    startTime,
    endTime,
    wallDurationSec,
    mediaDurationSec,
    playbackSpeed,
    rewatchCount,
    deviceType,
    isManual,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WatchSession &&
          other.sessionId == this.sessionId &&
          other.mediaId == this.mediaId &&
          other.episodeNum == this.episodeNum &&
          other.episodeTitle == this.episodeTitle &&
          other.startTime == this.startTime &&
          other.endTime == this.endTime &&
          other.wallDurationSec == this.wallDurationSec &&
          other.mediaDurationSec == this.mediaDurationSec &&
          other.playbackSpeed == this.playbackSpeed &&
          other.rewatchCount == this.rewatchCount &&
          other.deviceType == this.deviceType &&
          other.isManual == this.isManual &&
          other.createdAt == this.createdAt);
}

class WatchSessionsCompanion extends UpdateCompanion<WatchSession> {
  final Value<String> sessionId;
  final Value<String> mediaId;
  final Value<int> episodeNum;
  final Value<String?> episodeTitle;
  final Value<DateTime> startTime;
  final Value<DateTime> endTime;
  final Value<int> wallDurationSec;
  final Value<int> mediaDurationSec;
  final Value<double> playbackSpeed;
  final Value<int> rewatchCount;
  final Value<String> deviceType;
  final Value<bool> isManual;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const WatchSessionsCompanion({
    this.sessionId = const Value.absent(),
    this.mediaId = const Value.absent(),
    this.episodeNum = const Value.absent(),
    this.episodeTitle = const Value.absent(),
    this.startTime = const Value.absent(),
    this.endTime = const Value.absent(),
    this.wallDurationSec = const Value.absent(),
    this.mediaDurationSec = const Value.absent(),
    this.playbackSpeed = const Value.absent(),
    this.rewatchCount = const Value.absent(),
    this.deviceType = const Value.absent(),
    this.isManual = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WatchSessionsCompanion.insert({
    required String sessionId,
    required String mediaId,
    this.episodeNum = const Value.absent(),
    this.episodeTitle = const Value.absent(),
    required DateTime startTime,
    required DateTime endTime,
    required int wallDurationSec,
    required int mediaDurationSec,
    this.playbackSpeed = const Value.absent(),
    this.rewatchCount = const Value.absent(),
    required String deviceType,
    this.isManual = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : sessionId = Value(sessionId),
       mediaId = Value(mediaId),
       startTime = Value(startTime),
       endTime = Value(endTime),
       wallDurationSec = Value(wallDurationSec),
       mediaDurationSec = Value(mediaDurationSec),
       deviceType = Value(deviceType),
       createdAt = Value(createdAt);
  static Insertable<WatchSession> custom({
    Expression<String>? sessionId,
    Expression<String>? mediaId,
    Expression<int>? episodeNum,
    Expression<String>? episodeTitle,
    Expression<DateTime>? startTime,
    Expression<DateTime>? endTime,
    Expression<int>? wallDurationSec,
    Expression<int>? mediaDurationSec,
    Expression<double>? playbackSpeed,
    Expression<int>? rewatchCount,
    Expression<String>? deviceType,
    Expression<bool>? isManual,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sessionId != null) 'session_id': sessionId,
      if (mediaId != null) 'media_id': mediaId,
      if (episodeNum != null) 'episode_num': episodeNum,
      if (episodeTitle != null) 'episode_title': episodeTitle,
      if (startTime != null) 'start_time': startTime,
      if (endTime != null) 'end_time': endTime,
      if (wallDurationSec != null) 'wall_duration_sec': wallDurationSec,
      if (mediaDurationSec != null) 'media_duration_sec': mediaDurationSec,
      if (playbackSpeed != null) 'playback_speed': playbackSpeed,
      if (rewatchCount != null) 'rewatch_count': rewatchCount,
      if (deviceType != null) 'device_type': deviceType,
      if (isManual != null) 'is_manual': isManual,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WatchSessionsCompanion copyWith({
    Value<String>? sessionId,
    Value<String>? mediaId,
    Value<int>? episodeNum,
    Value<String?>? episodeTitle,
    Value<DateTime>? startTime,
    Value<DateTime>? endTime,
    Value<int>? wallDurationSec,
    Value<int>? mediaDurationSec,
    Value<double>? playbackSpeed,
    Value<int>? rewatchCount,
    Value<String>? deviceType,
    Value<bool>? isManual,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return WatchSessionsCompanion(
      sessionId: sessionId ?? this.sessionId,
      mediaId: mediaId ?? this.mediaId,
      episodeNum: episodeNum ?? this.episodeNum,
      episodeTitle: episodeTitle ?? this.episodeTitle,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      wallDurationSec: wallDurationSec ?? this.wallDurationSec,
      mediaDurationSec: mediaDurationSec ?? this.mediaDurationSec,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      rewatchCount: rewatchCount ?? this.rewatchCount,
      deviceType: deviceType ?? this.deviceType,
      isManual: isManual ?? this.isManual,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (mediaId.present) {
      map['media_id'] = Variable<String>(mediaId.value);
    }
    if (episodeNum.present) {
      map['episode_num'] = Variable<int>(episodeNum.value);
    }
    if (episodeTitle.present) {
      map['episode_title'] = Variable<String>(episodeTitle.value);
    }
    if (startTime.present) {
      map['start_time'] = Variable<DateTime>(startTime.value);
    }
    if (endTime.present) {
      map['end_time'] = Variable<DateTime>(endTime.value);
    }
    if (wallDurationSec.present) {
      map['wall_duration_sec'] = Variable<int>(wallDurationSec.value);
    }
    if (mediaDurationSec.present) {
      map['media_duration_sec'] = Variable<int>(mediaDurationSec.value);
    }
    if (playbackSpeed.present) {
      map['playback_speed'] = Variable<double>(playbackSpeed.value);
    }
    if (rewatchCount.present) {
      map['rewatch_count'] = Variable<int>(rewatchCount.value);
    }
    if (deviceType.present) {
      map['device_type'] = Variable<String>(deviceType.value);
    }
    if (isManual.present) {
      map['is_manual'] = Variable<bool>(isManual.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WatchSessionsCompanion(')
          ..write('sessionId: $sessionId, ')
          ..write('mediaId: $mediaId, ')
          ..write('episodeNum: $episodeNum, ')
          ..write('episodeTitle: $episodeTitle, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('wallDurationSec: $wallDurationSec, ')
          ..write('mediaDurationSec: $mediaDurationSec, ')
          ..write('playbackSpeed: $playbackSpeed, ')
          ..write('rewatchCount: $rewatchCount, ')
          ..write('deviceType: $deviceType, ')
          ..write('isManual: $isManual, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReviewsTable extends Reviews with TableInfo<$ReviewsTable, Review> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReviewsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _reviewIdMeta = const VerificationMeta(
    'reviewId',
  );
  @override
  late final GeneratedColumn<String> reviewId = GeneratedColumn<String>(
    'review_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mediaIdMeta = const VerificationMeta(
    'mediaId',
  );
  @override
  late final GeneratedColumn<String> mediaId = GeneratedColumn<String>(
    'media_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ratingMeta = const VerificationMeta('rating');
  @override
  late final GeneratedColumn<double> rating = GeneratedColumn<double>(
    'rating',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ticketStyleMeta = const VerificationMeta(
    'ticketStyle',
  );
  @override
  late final GeneratedColumn<String> ticketStyle = GeneratedColumn<String>(
    'ticket_style',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('light'),
  );
  static const VerificationMeta _watchedSummaryMeta = const VerificationMeta(
    'watchedSummary',
  );
  @override
  late final GeneratedColumn<String> watchedSummary = GeneratedColumn<String>(
    'watched_summary',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    reviewId,
    mediaId,
    rating,
    content,
    ticketStyle,
    watchedSummary,
    isDeleted,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reviews';
  @override
  VerificationContext validateIntegrity(
    Insertable<Review> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('review_id')) {
      context.handle(
        _reviewIdMeta,
        reviewId.isAcceptableOrUnknown(data['review_id']!, _reviewIdMeta),
      );
    } else if (isInserting) {
      context.missing(_reviewIdMeta);
    }
    if (data.containsKey('media_id')) {
      context.handle(
        _mediaIdMeta,
        mediaId.isAcceptableOrUnknown(data['media_id']!, _mediaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_mediaIdMeta);
    }
    if (data.containsKey('rating')) {
      context.handle(
        _ratingMeta,
        rating.isAcceptableOrUnknown(data['rating']!, _ratingMeta),
      );
    } else if (isInserting) {
      context.missing(_ratingMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('ticket_style')) {
      context.handle(
        _ticketStyleMeta,
        ticketStyle.isAcceptableOrUnknown(
          data['ticket_style']!,
          _ticketStyleMeta,
        ),
      );
    }
    if (data.containsKey('watched_summary')) {
      context.handle(
        _watchedSummaryMeta,
        watchedSummary.isAcceptableOrUnknown(
          data['watched_summary']!,
          _watchedSummaryMeta,
        ),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {reviewId};
  @override
  Review map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Review(
      reviewId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}review_id'],
      )!,
      mediaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}media_id'],
      )!,
      rating: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}rating'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
      ticketStyle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ticket_style'],
      )!,
      watchedSummary: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}watched_summary'],
      ),
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ReviewsTable createAlias(String alias) {
    return $ReviewsTable(attachedDatabase, alias);
  }
}

class Review extends DataClass implements Insertable<Review> {
  final String reviewId;
  final String mediaId;
  final double rating;
  final String content;

  /// light（骨白纸质版） / dark（墨黑典藏版）
  final String ticketStyle;
  final String? watchedSummary;
  final bool isDeleted;
  final DateTime updatedAt;
  const Review({
    required this.reviewId,
    required this.mediaId,
    required this.rating,
    required this.content,
    required this.ticketStyle,
    this.watchedSummary,
    required this.isDeleted,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['review_id'] = Variable<String>(reviewId);
    map['media_id'] = Variable<String>(mediaId);
    map['rating'] = Variable<double>(rating);
    map['content'] = Variable<String>(content);
    map['ticket_style'] = Variable<String>(ticketStyle);
    if (!nullToAbsent || watchedSummary != null) {
      map['watched_summary'] = Variable<String>(watchedSummary);
    }
    map['is_deleted'] = Variable<bool>(isDeleted);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  ReviewsCompanion toCompanion(bool nullToAbsent) {
    return ReviewsCompanion(
      reviewId: Value(reviewId),
      mediaId: Value(mediaId),
      rating: Value(rating),
      content: Value(content),
      ticketStyle: Value(ticketStyle),
      watchedSummary: watchedSummary == null && nullToAbsent
          ? const Value.absent()
          : Value(watchedSummary),
      isDeleted: Value(isDeleted),
      updatedAt: Value(updatedAt),
    );
  }

  factory Review.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Review(
      reviewId: serializer.fromJson<String>(json['reviewId']),
      mediaId: serializer.fromJson<String>(json['mediaId']),
      rating: serializer.fromJson<double>(json['rating']),
      content: serializer.fromJson<String>(json['content']),
      ticketStyle: serializer.fromJson<String>(json['ticketStyle']),
      watchedSummary: serializer.fromJson<String?>(json['watchedSummary']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'reviewId': serializer.toJson<String>(reviewId),
      'mediaId': serializer.toJson<String>(mediaId),
      'rating': serializer.toJson<double>(rating),
      'content': serializer.toJson<String>(content),
      'ticketStyle': serializer.toJson<String>(ticketStyle),
      'watchedSummary': serializer.toJson<String?>(watchedSummary),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  Review copyWith({
    String? reviewId,
    String? mediaId,
    double? rating,
    String? content,
    String? ticketStyle,
    Value<String?> watchedSummary = const Value.absent(),
    bool? isDeleted,
    DateTime? updatedAt,
  }) => Review(
    reviewId: reviewId ?? this.reviewId,
    mediaId: mediaId ?? this.mediaId,
    rating: rating ?? this.rating,
    content: content ?? this.content,
    ticketStyle: ticketStyle ?? this.ticketStyle,
    watchedSummary: watchedSummary.present
        ? watchedSummary.value
        : this.watchedSummary,
    isDeleted: isDeleted ?? this.isDeleted,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Review copyWithCompanion(ReviewsCompanion data) {
    return Review(
      reviewId: data.reviewId.present ? data.reviewId.value : this.reviewId,
      mediaId: data.mediaId.present ? data.mediaId.value : this.mediaId,
      rating: data.rating.present ? data.rating.value : this.rating,
      content: data.content.present ? data.content.value : this.content,
      ticketStyle: data.ticketStyle.present
          ? data.ticketStyle.value
          : this.ticketStyle,
      watchedSummary: data.watchedSummary.present
          ? data.watchedSummary.value
          : this.watchedSummary,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Review(')
          ..write('reviewId: $reviewId, ')
          ..write('mediaId: $mediaId, ')
          ..write('rating: $rating, ')
          ..write('content: $content, ')
          ..write('ticketStyle: $ticketStyle, ')
          ..write('watchedSummary: $watchedSummary, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    reviewId,
    mediaId,
    rating,
    content,
    ticketStyle,
    watchedSummary,
    isDeleted,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Review &&
          other.reviewId == this.reviewId &&
          other.mediaId == this.mediaId &&
          other.rating == this.rating &&
          other.content == this.content &&
          other.ticketStyle == this.ticketStyle &&
          other.watchedSummary == this.watchedSummary &&
          other.isDeleted == this.isDeleted &&
          other.updatedAt == this.updatedAt);
}

class ReviewsCompanion extends UpdateCompanion<Review> {
  final Value<String> reviewId;
  final Value<String> mediaId;
  final Value<double> rating;
  final Value<String> content;
  final Value<String> ticketStyle;
  final Value<String?> watchedSummary;
  final Value<bool> isDeleted;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const ReviewsCompanion({
    this.reviewId = const Value.absent(),
    this.mediaId = const Value.absent(),
    this.rating = const Value.absent(),
    this.content = const Value.absent(),
    this.ticketStyle = const Value.absent(),
    this.watchedSummary = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReviewsCompanion.insert({
    required String reviewId,
    required String mediaId,
    required double rating,
    required String content,
    this.ticketStyle = const Value.absent(),
    this.watchedSummary = const Value.absent(),
    this.isDeleted = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : reviewId = Value(reviewId),
       mediaId = Value(mediaId),
       rating = Value(rating),
       content = Value(content),
       updatedAt = Value(updatedAt);
  static Insertable<Review> custom({
    Expression<String>? reviewId,
    Expression<String>? mediaId,
    Expression<double>? rating,
    Expression<String>? content,
    Expression<String>? ticketStyle,
    Expression<String>? watchedSummary,
    Expression<bool>? isDeleted,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (reviewId != null) 'review_id': reviewId,
      if (mediaId != null) 'media_id': mediaId,
      if (rating != null) 'rating': rating,
      if (content != null) 'content': content,
      if (ticketStyle != null) 'ticket_style': ticketStyle,
      if (watchedSummary != null) 'watched_summary': watchedSummary,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReviewsCompanion copyWith({
    Value<String>? reviewId,
    Value<String>? mediaId,
    Value<double>? rating,
    Value<String>? content,
    Value<String>? ticketStyle,
    Value<String?>? watchedSummary,
    Value<bool>? isDeleted,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return ReviewsCompanion(
      reviewId: reviewId ?? this.reviewId,
      mediaId: mediaId ?? this.mediaId,
      rating: rating ?? this.rating,
      content: content ?? this.content,
      ticketStyle: ticketStyle ?? this.ticketStyle,
      watchedSummary: watchedSummary ?? this.watchedSummary,
      isDeleted: isDeleted ?? this.isDeleted,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (reviewId.present) {
      map['review_id'] = Variable<String>(reviewId.value);
    }
    if (mediaId.present) {
      map['media_id'] = Variable<String>(mediaId.value);
    }
    if (rating.present) {
      map['rating'] = Variable<double>(rating.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (ticketStyle.present) {
      map['ticket_style'] = Variable<String>(ticketStyle.value);
    }
    if (watchedSummary.present) {
      map['watched_summary'] = Variable<String>(watchedSummary.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReviewsCompanion(')
          ..write('reviewId: $reviewId, ')
          ..write('mediaId: $mediaId, ')
          ..write('rating: $rating, ')
          ..write('content: $content, ')
          ..write('ticketStyle: $ticketStyle, ')
          ..write('watchedSummary: $watchedSummary, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TimestampNotesTable extends TimestampNotes
    with TableInfo<$TimestampNotesTable, TimestampNote> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TimestampNotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _noteIdMeta = const VerificationMeta('noteId');
  @override
  late final GeneratedColumn<String> noteId = GeneratedColumn<String>(
    'note_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mediaIdMeta = const VerificationMeta(
    'mediaId',
  );
  @override
  late final GeneratedColumn<String> mediaId = GeneratedColumn<String>(
    'media_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _episodeNumMeta = const VerificationMeta(
    'episodeNum',
  );
  @override
  late final GeneratedColumn<int> episodeNum = GeneratedColumn<int>(
    'episode_num',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _mediaTimestampSecMeta = const VerificationMeta(
    'mediaTimestampSec',
  );
  @override
  late final GeneratedColumn<int> mediaTimestampSec = GeneratedColumn<int>(
    'media_timestamp_sec',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteTextMeta = const VerificationMeta(
    'noteText',
  );
  @override
  late final GeneratedColumn<String> noteText = GeneratedColumn<String>(
    'note_text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _snapshotPathMeta = const VerificationMeta(
    'snapshotPath',
  );
  @override
  late final GeneratedColumn<String> snapshotPath = GeneratedColumn<String>(
    'snapshot_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    noteId,
    mediaId,
    episodeNum,
    mediaTimestampSec,
    noteText,
    snapshotPath,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'timestamp_notes';
  @override
  VerificationContext validateIntegrity(
    Insertable<TimestampNote> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('note_id')) {
      context.handle(
        _noteIdMeta,
        noteId.isAcceptableOrUnknown(data['note_id']!, _noteIdMeta),
      );
    } else if (isInserting) {
      context.missing(_noteIdMeta);
    }
    if (data.containsKey('media_id')) {
      context.handle(
        _mediaIdMeta,
        mediaId.isAcceptableOrUnknown(data['media_id']!, _mediaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_mediaIdMeta);
    }
    if (data.containsKey('episode_num')) {
      context.handle(
        _episodeNumMeta,
        episodeNum.isAcceptableOrUnknown(data['episode_num']!, _episodeNumMeta),
      );
    }
    if (data.containsKey('media_timestamp_sec')) {
      context.handle(
        _mediaTimestampSecMeta,
        mediaTimestampSec.isAcceptableOrUnknown(
          data['media_timestamp_sec']!,
          _mediaTimestampSecMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_mediaTimestampSecMeta);
    }
    if (data.containsKey('note_text')) {
      context.handle(
        _noteTextMeta,
        noteText.isAcceptableOrUnknown(data['note_text']!, _noteTextMeta),
      );
    } else if (isInserting) {
      context.missing(_noteTextMeta);
    }
    if (data.containsKey('snapshot_path')) {
      context.handle(
        _snapshotPathMeta,
        snapshotPath.isAcceptableOrUnknown(
          data['snapshot_path']!,
          _snapshotPathMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {noteId};
  @override
  TimestampNote map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TimestampNote(
      noteId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note_id'],
      )!,
      mediaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}media_id'],
      )!,
      episodeNum: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}episode_num'],
      )!,
      mediaTimestampSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}media_timestamp_sec'],
      )!,
      noteText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note_text'],
      )!,
      snapshotPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}snapshot_path'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $TimestampNotesTable createAlias(String alias) {
    return $TimestampNotesTable(attachedDatabase, alias);
  }
}

class TimestampNote extends DataClass implements Insertable<TimestampNote> {
  final String noteId;
  final String mediaId;
  final int episodeNum;
  final int mediaTimestampSec;
  final String noteText;

  /// 仅存本地截帧路径，不同步至 VPS
  final String? snapshotPath;
  final DateTime createdAt;
  const TimestampNote({
    required this.noteId,
    required this.mediaId,
    required this.episodeNum,
    required this.mediaTimestampSec,
    required this.noteText,
    this.snapshotPath,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['note_id'] = Variable<String>(noteId);
    map['media_id'] = Variable<String>(mediaId);
    map['episode_num'] = Variable<int>(episodeNum);
    map['media_timestamp_sec'] = Variable<int>(mediaTimestampSec);
    map['note_text'] = Variable<String>(noteText);
    if (!nullToAbsent || snapshotPath != null) {
      map['snapshot_path'] = Variable<String>(snapshotPath);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  TimestampNotesCompanion toCompanion(bool nullToAbsent) {
    return TimestampNotesCompanion(
      noteId: Value(noteId),
      mediaId: Value(mediaId),
      episodeNum: Value(episodeNum),
      mediaTimestampSec: Value(mediaTimestampSec),
      noteText: Value(noteText),
      snapshotPath: snapshotPath == null && nullToAbsent
          ? const Value.absent()
          : Value(snapshotPath),
      createdAt: Value(createdAt),
    );
  }

  factory TimestampNote.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TimestampNote(
      noteId: serializer.fromJson<String>(json['noteId']),
      mediaId: serializer.fromJson<String>(json['mediaId']),
      episodeNum: serializer.fromJson<int>(json['episodeNum']),
      mediaTimestampSec: serializer.fromJson<int>(json['mediaTimestampSec']),
      noteText: serializer.fromJson<String>(json['noteText']),
      snapshotPath: serializer.fromJson<String?>(json['snapshotPath']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'noteId': serializer.toJson<String>(noteId),
      'mediaId': serializer.toJson<String>(mediaId),
      'episodeNum': serializer.toJson<int>(episodeNum),
      'mediaTimestampSec': serializer.toJson<int>(mediaTimestampSec),
      'noteText': serializer.toJson<String>(noteText),
      'snapshotPath': serializer.toJson<String?>(snapshotPath),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  TimestampNote copyWith({
    String? noteId,
    String? mediaId,
    int? episodeNum,
    int? mediaTimestampSec,
    String? noteText,
    Value<String?> snapshotPath = const Value.absent(),
    DateTime? createdAt,
  }) => TimestampNote(
    noteId: noteId ?? this.noteId,
    mediaId: mediaId ?? this.mediaId,
    episodeNum: episodeNum ?? this.episodeNum,
    mediaTimestampSec: mediaTimestampSec ?? this.mediaTimestampSec,
    noteText: noteText ?? this.noteText,
    snapshotPath: snapshotPath.present ? snapshotPath.value : this.snapshotPath,
    createdAt: createdAt ?? this.createdAt,
  );
  TimestampNote copyWithCompanion(TimestampNotesCompanion data) {
    return TimestampNote(
      noteId: data.noteId.present ? data.noteId.value : this.noteId,
      mediaId: data.mediaId.present ? data.mediaId.value : this.mediaId,
      episodeNum: data.episodeNum.present
          ? data.episodeNum.value
          : this.episodeNum,
      mediaTimestampSec: data.mediaTimestampSec.present
          ? data.mediaTimestampSec.value
          : this.mediaTimestampSec,
      noteText: data.noteText.present ? data.noteText.value : this.noteText,
      snapshotPath: data.snapshotPath.present
          ? data.snapshotPath.value
          : this.snapshotPath,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TimestampNote(')
          ..write('noteId: $noteId, ')
          ..write('mediaId: $mediaId, ')
          ..write('episodeNum: $episodeNum, ')
          ..write('mediaTimestampSec: $mediaTimestampSec, ')
          ..write('noteText: $noteText, ')
          ..write('snapshotPath: $snapshotPath, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    noteId,
    mediaId,
    episodeNum,
    mediaTimestampSec,
    noteText,
    snapshotPath,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TimestampNote &&
          other.noteId == this.noteId &&
          other.mediaId == this.mediaId &&
          other.episodeNum == this.episodeNum &&
          other.mediaTimestampSec == this.mediaTimestampSec &&
          other.noteText == this.noteText &&
          other.snapshotPath == this.snapshotPath &&
          other.createdAt == this.createdAt);
}

class TimestampNotesCompanion extends UpdateCompanion<TimestampNote> {
  final Value<String> noteId;
  final Value<String> mediaId;
  final Value<int> episodeNum;
  final Value<int> mediaTimestampSec;
  final Value<String> noteText;
  final Value<String?> snapshotPath;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const TimestampNotesCompanion({
    this.noteId = const Value.absent(),
    this.mediaId = const Value.absent(),
    this.episodeNum = const Value.absent(),
    this.mediaTimestampSec = const Value.absent(),
    this.noteText = const Value.absent(),
    this.snapshotPath = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TimestampNotesCompanion.insert({
    required String noteId,
    required String mediaId,
    this.episodeNum = const Value.absent(),
    required int mediaTimestampSec,
    required String noteText,
    this.snapshotPath = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : noteId = Value(noteId),
       mediaId = Value(mediaId),
       mediaTimestampSec = Value(mediaTimestampSec),
       noteText = Value(noteText),
       createdAt = Value(createdAt);
  static Insertable<TimestampNote> custom({
    Expression<String>? noteId,
    Expression<String>? mediaId,
    Expression<int>? episodeNum,
    Expression<int>? mediaTimestampSec,
    Expression<String>? noteText,
    Expression<String>? snapshotPath,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (noteId != null) 'note_id': noteId,
      if (mediaId != null) 'media_id': mediaId,
      if (episodeNum != null) 'episode_num': episodeNum,
      if (mediaTimestampSec != null) 'media_timestamp_sec': mediaTimestampSec,
      if (noteText != null) 'note_text': noteText,
      if (snapshotPath != null) 'snapshot_path': snapshotPath,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TimestampNotesCompanion copyWith({
    Value<String>? noteId,
    Value<String>? mediaId,
    Value<int>? episodeNum,
    Value<int>? mediaTimestampSec,
    Value<String>? noteText,
    Value<String?>? snapshotPath,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return TimestampNotesCompanion(
      noteId: noteId ?? this.noteId,
      mediaId: mediaId ?? this.mediaId,
      episodeNum: episodeNum ?? this.episodeNum,
      mediaTimestampSec: mediaTimestampSec ?? this.mediaTimestampSec,
      noteText: noteText ?? this.noteText,
      snapshotPath: snapshotPath ?? this.snapshotPath,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (noteId.present) {
      map['note_id'] = Variable<String>(noteId.value);
    }
    if (mediaId.present) {
      map['media_id'] = Variable<String>(mediaId.value);
    }
    if (episodeNum.present) {
      map['episode_num'] = Variable<int>(episodeNum.value);
    }
    if (mediaTimestampSec.present) {
      map['media_timestamp_sec'] = Variable<int>(mediaTimestampSec.value);
    }
    if (noteText.present) {
      map['note_text'] = Variable<String>(noteText.value);
    }
    if (snapshotPath.present) {
      map['snapshot_path'] = Variable<String>(snapshotPath.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TimestampNotesCompanion(')
          ..write('noteId: $noteId, ')
          ..write('mediaId: $mediaId, ')
          ..write('episodeNum: $episodeNum, ')
          ..write('mediaTimestampSec: $mediaTimestampSec, ')
          ..write('noteText: $noteText, ')
          ..write('snapshotPath: $snapshotPath, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $VideoSourcesTable extends VideoSources
    with TableInfo<$VideoSourcesTable, VideoSource> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VideoSourcesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rulePayloadMeta = const VerificationMeta(
    'rulePayload',
  );
  @override
  late final GeneratedColumn<String> rulePayload = GeneratedColumn<String>(
    'rule_payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _priorityMeta = const VerificationMeta(
    'priority',
  );
  @override
  late final GeneratedColumn<int> priority = GeneratedColumn<int>(
    'priority',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    sourceId,
    name,
    type,
    rulePayload,
    priority,
    enabled,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'video_sources';
  @override
  VerificationContext validateIntegrity(
    Insertable<VideoSource> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('rule_payload')) {
      context.handle(
        _rulePayloadMeta,
        rulePayload.isAcceptableOrUnknown(
          data['rule_payload']!,
          _rulePayloadMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_rulePayloadMeta);
    }
    if (data.containsKey('priority')) {
      context.handle(
        _priorityMeta,
        priority.isAcceptableOrUnknown(data['priority']!, _priorityMeta),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceId};
  @override
  VideoSource map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return VideoSource(
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      rulePayload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_payload'],
      )!,
      priority: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}priority'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $VideoSourcesTable createAlias(String alias) {
    return $VideoSourcesTable(attachedDatabase, alias);
  }
}

class VideoSource extends DataClass implements Insertable<VideoSource> {
  final String sourceId;
  final String name;

  /// rule_json / webview_sniff / webdav
  final String type;
  final String rulePayload;
  final int priority;
  final bool enabled;
  final DateTime updatedAt;
  const VideoSource({
    required this.sourceId,
    required this.name,
    required this.type,
    required this.rulePayload,
    required this.priority,
    required this.enabled,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_id'] = Variable<String>(sourceId);
    map['name'] = Variable<String>(name);
    map['type'] = Variable<String>(type);
    map['rule_payload'] = Variable<String>(rulePayload);
    map['priority'] = Variable<int>(priority);
    map['enabled'] = Variable<bool>(enabled);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  VideoSourcesCompanion toCompanion(bool nullToAbsent) {
    return VideoSourcesCompanion(
      sourceId: Value(sourceId),
      name: Value(name),
      type: Value(type),
      rulePayload: Value(rulePayload),
      priority: Value(priority),
      enabled: Value(enabled),
      updatedAt: Value(updatedAt),
    );
  }

  factory VideoSource.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return VideoSource(
      sourceId: serializer.fromJson<String>(json['sourceId']),
      name: serializer.fromJson<String>(json['name']),
      type: serializer.fromJson<String>(json['type']),
      rulePayload: serializer.fromJson<String>(json['rulePayload']),
      priority: serializer.fromJson<int>(json['priority']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sourceId': serializer.toJson<String>(sourceId),
      'name': serializer.toJson<String>(name),
      'type': serializer.toJson<String>(type),
      'rulePayload': serializer.toJson<String>(rulePayload),
      'priority': serializer.toJson<int>(priority),
      'enabled': serializer.toJson<bool>(enabled),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  VideoSource copyWith({
    String? sourceId,
    String? name,
    String? type,
    String? rulePayload,
    int? priority,
    bool? enabled,
    DateTime? updatedAt,
  }) => VideoSource(
    sourceId: sourceId ?? this.sourceId,
    name: name ?? this.name,
    type: type ?? this.type,
    rulePayload: rulePayload ?? this.rulePayload,
    priority: priority ?? this.priority,
    enabled: enabled ?? this.enabled,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  VideoSource copyWithCompanion(VideoSourcesCompanion data) {
    return VideoSource(
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      name: data.name.present ? data.name.value : this.name,
      type: data.type.present ? data.type.value : this.type,
      rulePayload: data.rulePayload.present
          ? data.rulePayload.value
          : this.rulePayload,
      priority: data.priority.present ? data.priority.value : this.priority,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('VideoSource(')
          ..write('sourceId: $sourceId, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('rulePayload: $rulePayload, ')
          ..write('priority: $priority, ')
          ..write('enabled: $enabled, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    sourceId,
    name,
    type,
    rulePayload,
    priority,
    enabled,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is VideoSource &&
          other.sourceId == this.sourceId &&
          other.name == this.name &&
          other.type == this.type &&
          other.rulePayload == this.rulePayload &&
          other.priority == this.priority &&
          other.enabled == this.enabled &&
          other.updatedAt == this.updatedAt);
}

class VideoSourcesCompanion extends UpdateCompanion<VideoSource> {
  final Value<String> sourceId;
  final Value<String> name;
  final Value<String> type;
  final Value<String> rulePayload;
  final Value<int> priority;
  final Value<bool> enabled;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const VideoSourcesCompanion({
    this.sourceId = const Value.absent(),
    this.name = const Value.absent(),
    this.type = const Value.absent(),
    this.rulePayload = const Value.absent(),
    this.priority = const Value.absent(),
    this.enabled = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  VideoSourcesCompanion.insert({
    required String sourceId,
    required String name,
    required String type,
    required String rulePayload,
    this.priority = const Value.absent(),
    this.enabled = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : sourceId = Value(sourceId),
       name = Value(name),
       type = Value(type),
       rulePayload = Value(rulePayload),
       updatedAt = Value(updatedAt);
  static Insertable<VideoSource> custom({
    Expression<String>? sourceId,
    Expression<String>? name,
    Expression<String>? type,
    Expression<String>? rulePayload,
    Expression<int>? priority,
    Expression<bool>? enabled,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceId != null) 'source_id': sourceId,
      if (name != null) 'name': name,
      if (type != null) 'type': type,
      if (rulePayload != null) 'rule_payload': rulePayload,
      if (priority != null) 'priority': priority,
      if (enabled != null) 'enabled': enabled,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  VideoSourcesCompanion copyWith({
    Value<String>? sourceId,
    Value<String>? name,
    Value<String>? type,
    Value<String>? rulePayload,
    Value<int>? priority,
    Value<bool>? enabled,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return VideoSourcesCompanion(
      sourceId: sourceId ?? this.sourceId,
      name: name ?? this.name,
      type: type ?? this.type,
      rulePayload: rulePayload ?? this.rulePayload,
      priority: priority ?? this.priority,
      enabled: enabled ?? this.enabled,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (rulePayload.present) {
      map['rule_payload'] = Variable<String>(rulePayload.value);
    }
    if (priority.present) {
      map['priority'] = Variable<int>(priority.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VideoSourcesCompanion(')
          ..write('sourceId: $sourceId, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('rulePayload: $rulePayload, ')
          ..write('priority: $priority, ')
          ..write('enabled: $enabled, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $MediaItemsTable mediaItems = $MediaItemsTable(this);
  late final $WatchSessionsTable watchSessions = $WatchSessionsTable(this);
  late final $ReviewsTable reviews = $ReviewsTable(this);
  late final $TimestampNotesTable timestampNotes = $TimestampNotesTable(this);
  late final $VideoSourcesTable videoSources = $VideoSourcesTable(this);
  late final Index idxMediaItemsStatus = Index(
    'idx_media_items_status',
    'CREATE INDEX idx_media_items_status ON media_items (status)',
  );
  late final Index idxMediaItemsCategory = Index(
    'idx_media_items_category',
    'CREATE INDEX idx_media_items_category ON media_items (category)',
  );
  late final Index idxMediaItemsUpdatedAt = Index(
    'idx_media_items_updated_at',
    'CREATE INDEX idx_media_items_updated_at ON media_items (updated_at)',
  );
  late final Index idxWatchSessionsMediaId = Index(
    'idx_watch_sessions_media_id',
    'CREATE INDEX idx_watch_sessions_media_id ON watch_sessions (media_id)',
  );
  late final Index idxWatchSessionsStartTime = Index(
    'idx_watch_sessions_start_time',
    'CREATE INDEX idx_watch_sessions_start_time ON watch_sessions (start_time)',
  );
  late final Index idxWatchSessionsDeviceType = Index(
    'idx_watch_sessions_device_type',
    'CREATE INDEX idx_watch_sessions_device_type ON watch_sessions (device_type)',
  );
  late final Index idxReviewsMediaId = Index(
    'idx_reviews_media_id',
    'CREATE INDEX idx_reviews_media_id ON reviews (media_id)',
  );
  late final Index idxReviewsUpdatedAt = Index(
    'idx_reviews_updated_at',
    'CREATE INDEX idx_reviews_updated_at ON reviews (updated_at)',
  );
  late final Index idxTimestampNotesMediaId = Index(
    'idx_timestamp_notes_media_id',
    'CREATE INDEX idx_timestamp_notes_media_id ON timestamp_notes (media_id)',
  );
  late final Index idxTimestampNotesCreatedAt = Index(
    'idx_timestamp_notes_created_at',
    'CREATE INDEX idx_timestamp_notes_created_at ON timestamp_notes (created_at)',
  );
  late final Index idxVideoSourcesPriority = Index(
    'idx_video_sources_priority',
    'CREATE INDEX idx_video_sources_priority ON video_sources (priority)',
  );
  late final MediaDao mediaDao = MediaDao(this as AppDatabase);
  late final SessionDao sessionDao = SessionDao(this as AppDatabase);
  late final ReviewDao reviewDao = ReviewDao(this as AppDatabase);
  late final NoteDao noteDao = NoteDao(this as AppDatabase);
  late final SourceDao sourceDao = SourceDao(this as AppDatabase);
  late final StatsDao statsDao = StatsDao(this as AppDatabase);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    mediaItems,
    watchSessions,
    reviews,
    timestampNotes,
    videoSources,
    idxMediaItemsStatus,
    idxMediaItemsCategory,
    idxMediaItemsUpdatedAt,
    idxWatchSessionsMediaId,
    idxWatchSessionsStartTime,
    idxWatchSessionsDeviceType,
    idxReviewsMediaId,
    idxReviewsUpdatedAt,
    idxTimestampNotesMediaId,
    idxTimestampNotesCreatedAt,
    idxVideoSourcesPriority,
  ];
}

typedef $$MediaItemsTableCreateCompanionBuilder = MediaItemsCompanion Function({
  required String id,
  required String title,
  required String category,
  Value<String?> posterUrl,
  Value<String> status,
  Value<int> totalEpisodes,
  Value<int> currentEpisode,
  Value<String?> currentEpTitle,
  Value<int> lastPositionSec,
  Value<int?> airWeekday,
  Value<String?> metaJson,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$MediaItemsTableUpdateCompanionBuilder = MediaItemsCompanion Function({
  Value<String> id,
  Value<String> title,
  Value<String> category,
  Value<String?> posterUrl,
  Value<String> status,
  Value<int> totalEpisodes,
  Value<int> currentEpisode,
  Value<String?> currentEpTitle,
  Value<int> lastPositionSec,
  Value<int?> airWeekday,
  Value<String?> metaJson,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$MediaItemsTableFilterComposer
    extends Composer<_$AppDatabase, $MediaItemsTable> {
  $$MediaItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get posterUrl => $composableBuilder(
    column: $table.posterUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalEpisodes => $composableBuilder(
    column: $table.totalEpisodes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get currentEpisode => $composableBuilder(
    column: $table.currentEpisode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currentEpTitle => $composableBuilder(
    column: $table.currentEpTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastPositionSec => $composableBuilder(
    column: $table.lastPositionSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get airWeekday => $composableBuilder(
    column: $table.airWeekday,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get metaJson => $composableBuilder(
    column: $table.metaJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MediaItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $MediaItemsTable> {
  $$MediaItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get posterUrl => $composableBuilder(
    column: $table.posterUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalEpisodes => $composableBuilder(
    column: $table.totalEpisodes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get currentEpisode => $composableBuilder(
    column: $table.currentEpisode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currentEpTitle => $composableBuilder(
    column: $table.currentEpTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastPositionSec => $composableBuilder(
    column: $table.lastPositionSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get airWeekday => $composableBuilder(
    column: $table.airWeekday,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get metaJson => $composableBuilder(
    column: $table.metaJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MediaItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MediaItemsTable> {
  $$MediaItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get posterUrl =>
      $composableBuilder(column: $table.posterUrl, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get totalEpisodes => $composableBuilder(
    column: $table.totalEpisodes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get currentEpisode => $composableBuilder(
    column: $table.currentEpisode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get currentEpTitle => $composableBuilder(
    column: $table.currentEpTitle,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastPositionSec => $composableBuilder(
    column: $table.lastPositionSec,
    builder: (column) => column,
  );

  GeneratedColumn<int> get airWeekday => $composableBuilder(
    column: $table.airWeekday,
    builder: (column) => column,
  );

  GeneratedColumn<String> get metaJson =>
      $composableBuilder(column: $table.metaJson, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$MediaItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MediaItemsTable,
          MediaItem,
          $$MediaItemsTableFilterComposer,
          $$MediaItemsTableOrderingComposer,
          $$MediaItemsTableAnnotationComposer,
          $$MediaItemsTableCreateCompanionBuilder,
          $$MediaItemsTableUpdateCompanionBuilder,
          (
            MediaItem,
            BaseReferences<_$AppDatabase, $MediaItemsTable, MediaItem>,
          ),
          MediaItem,
          PrefetchHooks Function()
        > {
  $$MediaItemsTableTableManager(_$AppDatabase db, $MediaItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MediaItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MediaItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MediaItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String?> posterUrl = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> totalEpisodes = const Value.absent(),
                Value<int> currentEpisode = const Value.absent(),
                Value<String?> currentEpTitle = const Value.absent(),
                Value<int> lastPositionSec = const Value.absent(),
                Value<int?> airWeekday = const Value.absent(),
                Value<String?> metaJson = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MediaItemsCompanion(
                id: id,
                title: title,
                category: category,
                posterUrl: posterUrl,
                status: status,
                totalEpisodes: totalEpisodes,
                currentEpisode: currentEpisode,
                currentEpTitle: currentEpTitle,
                lastPositionSec: lastPositionSec,
                airWeekday: airWeekday,
                metaJson: metaJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String title,
                required String category,
                Value<String?> posterUrl = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> totalEpisodes = const Value.absent(),
                Value<int> currentEpisode = const Value.absent(),
                Value<String?> currentEpTitle = const Value.absent(),
                Value<int> lastPositionSec = const Value.absent(),
                Value<int?> airWeekday = const Value.absent(),
                Value<String?> metaJson = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => MediaItemsCompanion.insert(
                id: id,
                title: title,
                category: category,
                posterUrl: posterUrl,
                status: status,
                totalEpisodes: totalEpisodes,
                currentEpisode: currentEpisode,
                currentEpTitle: currentEpTitle,
                lastPositionSec: lastPositionSec,
                airWeekday: airWeekday,
                metaJson: metaJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MediaItemsTable, MediaItem>(table),
                  BaseReferences<_$AppDatabase, $MediaItemsTable, MediaItem>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MediaItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MediaItemsTable,
      MediaItem,
      $$MediaItemsTableFilterComposer,
      $$MediaItemsTableOrderingComposer,
      $$MediaItemsTableAnnotationComposer,
      $$MediaItemsTableCreateCompanionBuilder,
      $$MediaItemsTableUpdateCompanionBuilder,
      (MediaItem, BaseReferences<_$AppDatabase, $MediaItemsTable, MediaItem>),
      MediaItem,
      PrefetchHooks Function()
    >;
typedef $$WatchSessionsTableCreateCompanionBuilder =
    WatchSessionsCompanion Function({
      required String sessionId,
      required String mediaId,
      Value<int> episodeNum,
      Value<String?> episodeTitle,
      required DateTime startTime,
      required DateTime endTime,
      required int wallDurationSec,
      required int mediaDurationSec,
      Value<double> playbackSpeed,
      Value<int> rewatchCount,
      required String deviceType,
      Value<bool> isManual,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$WatchSessionsTableUpdateCompanionBuilder =
    WatchSessionsCompanion Function({
      Value<String> sessionId,
      Value<String> mediaId,
      Value<int> episodeNum,
      Value<String?> episodeTitle,
      Value<DateTime> startTime,
      Value<DateTime> endTime,
      Value<int> wallDurationSec,
      Value<int> mediaDurationSec,
      Value<double> playbackSpeed,
      Value<int> rewatchCount,
      Value<String> deviceType,
      Value<bool> isManual,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$WatchSessionsTableFilterComposer
    extends Composer<_$AppDatabase, $WatchSessionsTable> {
  $$WatchSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mediaId => $composableBuilder(
    column: $table.mediaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get episodeNum => $composableBuilder(
    column: $table.episodeNum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get episodeTitle => $composableBuilder(
    column: $table.episodeTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startTime => $composableBuilder(
    column: $table.startTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get endTime => $composableBuilder(
    column: $table.endTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get wallDurationSec => $composableBuilder(
    column: $table.wallDurationSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get mediaDurationSec => $composableBuilder(
    column: $table.mediaDurationSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get playbackSpeed => $composableBuilder(
    column: $table.playbackSpeed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rewatchCount => $composableBuilder(
    column: $table.rewatchCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceType => $composableBuilder(
    column: $table.deviceType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isManual => $composableBuilder(
    column: $table.isManual,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WatchSessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $WatchSessionsTable> {
  $$WatchSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mediaId => $composableBuilder(
    column: $table.mediaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get episodeNum => $composableBuilder(
    column: $table.episodeNum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get episodeTitle => $composableBuilder(
    column: $table.episodeTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startTime => $composableBuilder(
    column: $table.startTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get endTime => $composableBuilder(
    column: $table.endTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get wallDurationSec => $composableBuilder(
    column: $table.wallDurationSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get mediaDurationSec => $composableBuilder(
    column: $table.mediaDurationSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get playbackSpeed => $composableBuilder(
    column: $table.playbackSpeed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rewatchCount => $composableBuilder(
    column: $table.rewatchCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceType => $composableBuilder(
    column: $table.deviceType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isManual => $composableBuilder(
    column: $table.isManual,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WatchSessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $WatchSessionsTable> {
  $$WatchSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get mediaId =>
      $composableBuilder(column: $table.mediaId, builder: (column) => column);

  GeneratedColumn<int> get episodeNum => $composableBuilder(
    column: $table.episodeNum,
    builder: (column) => column,
  );

  GeneratedColumn<String> get episodeTitle => $composableBuilder(
    column: $table.episodeTitle,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get startTime =>
      $composableBuilder(column: $table.startTime, builder: (column) => column);

  GeneratedColumn<DateTime> get endTime =>
      $composableBuilder(column: $table.endTime, builder: (column) => column);

  GeneratedColumn<int> get wallDurationSec => $composableBuilder(
    column: $table.wallDurationSec,
    builder: (column) => column,
  );

  GeneratedColumn<int> get mediaDurationSec => $composableBuilder(
    column: $table.mediaDurationSec,
    builder: (column) => column,
  );

  GeneratedColumn<double> get playbackSpeed => $composableBuilder(
    column: $table.playbackSpeed,
    builder: (column) => column,
  );

  GeneratedColumn<int> get rewatchCount => $composableBuilder(
    column: $table.rewatchCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceType => $composableBuilder(
    column: $table.deviceType,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isManual =>
      $composableBuilder(column: $table.isManual, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$WatchSessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WatchSessionsTable,
          WatchSession,
          $$WatchSessionsTableFilterComposer,
          $$WatchSessionsTableOrderingComposer,
          $$WatchSessionsTableAnnotationComposer,
          $$WatchSessionsTableCreateCompanionBuilder,
          $$WatchSessionsTableUpdateCompanionBuilder,
          (
            WatchSession,
            BaseReferences<_$AppDatabase, $WatchSessionsTable, WatchSession>,
          ),
          WatchSession,
          PrefetchHooks Function()
        > {
  $$WatchSessionsTableTableManager(_$AppDatabase db, $WatchSessionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WatchSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WatchSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WatchSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sessionId = const Value.absent(),
                Value<String> mediaId = const Value.absent(),
                Value<int> episodeNum = const Value.absent(),
                Value<String?> episodeTitle = const Value.absent(),
                Value<DateTime> startTime = const Value.absent(),
                Value<DateTime> endTime = const Value.absent(),
                Value<int> wallDurationSec = const Value.absent(),
                Value<int> mediaDurationSec = const Value.absent(),
                Value<double> playbackSpeed = const Value.absent(),
                Value<int> rewatchCount = const Value.absent(),
                Value<String> deviceType = const Value.absent(),
                Value<bool> isManual = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WatchSessionsCompanion(
                sessionId: sessionId,
                mediaId: mediaId,
                episodeNum: episodeNum,
                episodeTitle: episodeTitle,
                startTime: startTime,
                endTime: endTime,
                wallDurationSec: wallDurationSec,
                mediaDurationSec: mediaDurationSec,
                playbackSpeed: playbackSpeed,
                rewatchCount: rewatchCount,
                deviceType: deviceType,
                isManual: isManual,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sessionId,
                required String mediaId,
                Value<int> episodeNum = const Value.absent(),
                Value<String?> episodeTitle = const Value.absent(),
                required DateTime startTime,
                required DateTime endTime,
                required int wallDurationSec,
                required int mediaDurationSec,
                Value<double> playbackSpeed = const Value.absent(),
                Value<int> rewatchCount = const Value.absent(),
                required String deviceType,
                Value<bool> isManual = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => WatchSessionsCompanion.insert(
                sessionId: sessionId,
                mediaId: mediaId,
                episodeNum: episodeNum,
                episodeTitle: episodeTitle,
                startTime: startTime,
                endTime: endTime,
                wallDurationSec: wallDurationSec,
                mediaDurationSec: mediaDurationSec,
                playbackSpeed: playbackSpeed,
                rewatchCount: rewatchCount,
                deviceType: deviceType,
                isManual: isManual,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WatchSessionsTable, WatchSession>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $WatchSessionsTable,
                    WatchSession
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WatchSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WatchSessionsTable,
      WatchSession,
      $$WatchSessionsTableFilterComposer,
      $$WatchSessionsTableOrderingComposer,
      $$WatchSessionsTableAnnotationComposer,
      $$WatchSessionsTableCreateCompanionBuilder,
      $$WatchSessionsTableUpdateCompanionBuilder,
      (
        WatchSession,
        BaseReferences<_$AppDatabase, $WatchSessionsTable, WatchSession>,
      ),
      WatchSession,
      PrefetchHooks Function()
    >;
typedef $$ReviewsTableCreateCompanionBuilder = ReviewsCompanion Function({
  required String reviewId,
  required String mediaId,
  required double rating,
  required String content,
  Value<String> ticketStyle,
  Value<String?> watchedSummary,
  Value<bool> isDeleted,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$ReviewsTableUpdateCompanionBuilder = ReviewsCompanion Function({
  Value<String> reviewId,
  Value<String> mediaId,
  Value<double> rating,
  Value<String> content,
  Value<String> ticketStyle,
  Value<String?> watchedSummary,
  Value<bool> isDeleted,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$ReviewsTableFilterComposer
    extends Composer<_$AppDatabase, $ReviewsTable> {
  $$ReviewsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get reviewId => $composableBuilder(
    column: $table.reviewId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mediaId => $composableBuilder(
    column: $table.mediaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get rating => $composableBuilder(
    column: $table.rating,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ticketStyle => $composableBuilder(
    column: $table.ticketStyle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get watchedSummary => $composableBuilder(
    column: $table.watchedSummary,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReviewsTableOrderingComposer
    extends Composer<_$AppDatabase, $ReviewsTable> {
  $$ReviewsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get reviewId => $composableBuilder(
    column: $table.reviewId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mediaId => $composableBuilder(
    column: $table.mediaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get rating => $composableBuilder(
    column: $table.rating,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ticketStyle => $composableBuilder(
    column: $table.ticketStyle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get watchedSummary => $composableBuilder(
    column: $table.watchedSummary,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReviewsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReviewsTable> {
  $$ReviewsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get reviewId =>
      $composableBuilder(column: $table.reviewId, builder: (column) => column);

  GeneratedColumn<String> get mediaId =>
      $composableBuilder(column: $table.mediaId, builder: (column) => column);

  GeneratedColumn<double> get rating =>
      $composableBuilder(column: $table.rating, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<String> get ticketStyle => $composableBuilder(
    column: $table.ticketStyle,
    builder: (column) => column,
  );

  GeneratedColumn<String> get watchedSummary => $composableBuilder(
    column: $table.watchedSummary,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ReviewsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReviewsTable,
          Review,
          $$ReviewsTableFilterComposer,
          $$ReviewsTableOrderingComposer,
          $$ReviewsTableAnnotationComposer,
          $$ReviewsTableCreateCompanionBuilder,
          $$ReviewsTableUpdateCompanionBuilder,
          (Review, BaseReferences<_$AppDatabase, $ReviewsTable, Review>),
          Review,
          PrefetchHooks Function()
        > {
  $$ReviewsTableTableManager(_$AppDatabase db, $ReviewsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReviewsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReviewsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReviewsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> reviewId = const Value.absent(),
                Value<String> mediaId = const Value.absent(),
                Value<double> rating = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<String> ticketStyle = const Value.absent(),
                Value<String?> watchedSummary = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReviewsCompanion(
                reviewId: reviewId,
                mediaId: mediaId,
                rating: rating,
                content: content,
                ticketStyle: ticketStyle,
                watchedSummary: watchedSummary,
                isDeleted: isDeleted,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String reviewId,
                required String mediaId,
                required double rating,
                required String content,
                Value<String> ticketStyle = const Value.absent(),
                Value<String?> watchedSummary = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ReviewsCompanion.insert(
                reviewId: reviewId,
                mediaId: mediaId,
                rating: rating,
                content: content,
                ticketStyle: ticketStyle,
                watchedSummary: watchedSummary,
                isDeleted: isDeleted,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReviewsTable, Review>(table),
                  BaseReferences<_$AppDatabase, $ReviewsTable, Review>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReviewsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReviewsTable,
      Review,
      $$ReviewsTableFilterComposer,
      $$ReviewsTableOrderingComposer,
      $$ReviewsTableAnnotationComposer,
      $$ReviewsTableCreateCompanionBuilder,
      $$ReviewsTableUpdateCompanionBuilder,
      (Review, BaseReferences<_$AppDatabase, $ReviewsTable, Review>),
      Review,
      PrefetchHooks Function()
    >;
typedef $$TimestampNotesTableCreateCompanionBuilder =
    TimestampNotesCompanion Function({
      required String noteId,
      required String mediaId,
      Value<int> episodeNum,
      required int mediaTimestampSec,
      required String noteText,
      Value<String?> snapshotPath,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$TimestampNotesTableUpdateCompanionBuilder =
    TimestampNotesCompanion Function({
      Value<String> noteId,
      Value<String> mediaId,
      Value<int> episodeNum,
      Value<int> mediaTimestampSec,
      Value<String> noteText,
      Value<String?> snapshotPath,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$TimestampNotesTableFilterComposer
    extends Composer<_$AppDatabase, $TimestampNotesTable> {
  $$TimestampNotesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get noteId => $composableBuilder(
    column: $table.noteId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mediaId => $composableBuilder(
    column: $table.mediaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get episodeNum => $composableBuilder(
    column: $table.episodeNum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get mediaTimestampSec => $composableBuilder(
    column: $table.mediaTimestampSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get noteText => $composableBuilder(
    column: $table.noteText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get snapshotPath => $composableBuilder(
    column: $table.snapshotPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TimestampNotesTableOrderingComposer
    extends Composer<_$AppDatabase, $TimestampNotesTable> {
  $$TimestampNotesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get noteId => $composableBuilder(
    column: $table.noteId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mediaId => $composableBuilder(
    column: $table.mediaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get episodeNum => $composableBuilder(
    column: $table.episodeNum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get mediaTimestampSec => $composableBuilder(
    column: $table.mediaTimestampSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get noteText => $composableBuilder(
    column: $table.noteText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get snapshotPath => $composableBuilder(
    column: $table.snapshotPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TimestampNotesTableAnnotationComposer
    extends Composer<_$AppDatabase, $TimestampNotesTable> {
  $$TimestampNotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get noteId =>
      $composableBuilder(column: $table.noteId, builder: (column) => column);

  GeneratedColumn<String> get mediaId =>
      $composableBuilder(column: $table.mediaId, builder: (column) => column);

  GeneratedColumn<int> get episodeNum => $composableBuilder(
    column: $table.episodeNum,
    builder: (column) => column,
  );

  GeneratedColumn<int> get mediaTimestampSec => $composableBuilder(
    column: $table.mediaTimestampSec,
    builder: (column) => column,
  );

  GeneratedColumn<String> get noteText =>
      $composableBuilder(column: $table.noteText, builder: (column) => column);

  GeneratedColumn<String> get snapshotPath => $composableBuilder(
    column: $table.snapshotPath,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$TimestampNotesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TimestampNotesTable,
          TimestampNote,
          $$TimestampNotesTableFilterComposer,
          $$TimestampNotesTableOrderingComposer,
          $$TimestampNotesTableAnnotationComposer,
          $$TimestampNotesTableCreateCompanionBuilder,
          $$TimestampNotesTableUpdateCompanionBuilder,
          (
            TimestampNote,
            BaseReferences<_$AppDatabase, $TimestampNotesTable, TimestampNote>,
          ),
          TimestampNote,
          PrefetchHooks Function()
        > {
  $$TimestampNotesTableTableManager(
    _$AppDatabase db,
    $TimestampNotesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TimestampNotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TimestampNotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TimestampNotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> noteId = const Value.absent(),
                Value<String> mediaId = const Value.absent(),
                Value<int> episodeNum = const Value.absent(),
                Value<int> mediaTimestampSec = const Value.absent(),
                Value<String> noteText = const Value.absent(),
                Value<String?> snapshotPath = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TimestampNotesCompanion(
                noteId: noteId,
                mediaId: mediaId,
                episodeNum: episodeNum,
                mediaTimestampSec: mediaTimestampSec,
                noteText: noteText,
                snapshotPath: snapshotPath,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String noteId,
                required String mediaId,
                Value<int> episodeNum = const Value.absent(),
                required int mediaTimestampSec,
                required String noteText,
                Value<String?> snapshotPath = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => TimestampNotesCompanion.insert(
                noteId: noteId,
                mediaId: mediaId,
                episodeNum: episodeNum,
                mediaTimestampSec: mediaTimestampSec,
                noteText: noteText,
                snapshotPath: snapshotPath,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TimestampNotesTable, TimestampNote>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $TimestampNotesTable,
                    TimestampNote
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TimestampNotesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TimestampNotesTable,
      TimestampNote,
      $$TimestampNotesTableFilterComposer,
      $$TimestampNotesTableOrderingComposer,
      $$TimestampNotesTableAnnotationComposer,
      $$TimestampNotesTableCreateCompanionBuilder,
      $$TimestampNotesTableUpdateCompanionBuilder,
      (
        TimestampNote,
        BaseReferences<_$AppDatabase, $TimestampNotesTable, TimestampNote>,
      ),
      TimestampNote,
      PrefetchHooks Function()
    >;
typedef $$VideoSourcesTableCreateCompanionBuilder =
    VideoSourcesCompanion Function({
      required String sourceId,
      required String name,
      required String type,
      required String rulePayload,
      Value<int> priority,
      Value<bool> enabled,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$VideoSourcesTableUpdateCompanionBuilder =
    VideoSourcesCompanion Function({
      Value<String> sourceId,
      Value<String> name,
      Value<String> type,
      Value<String> rulePayload,
      Value<int> priority,
      Value<bool> enabled,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$VideoSourcesTableFilterComposer
    extends Composer<_$AppDatabase, $VideoSourcesTable> {
  $$VideoSourcesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rulePayload => $composableBuilder(
    column: $table.rulePayload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$VideoSourcesTableOrderingComposer
    extends Composer<_$AppDatabase, $VideoSourcesTable> {
  $$VideoSourcesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rulePayload => $composableBuilder(
    column: $table.rulePayload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$VideoSourcesTableAnnotationComposer
    extends Composer<_$AppDatabase, $VideoSourcesTable> {
  $$VideoSourcesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get rulePayload => $composableBuilder(
    column: $table.rulePayload,
    builder: (column) => column,
  );

  GeneratedColumn<int> get priority =>
      $composableBuilder(column: $table.priority, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$VideoSourcesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $VideoSourcesTable,
          VideoSource,
          $$VideoSourcesTableFilterComposer,
          $$VideoSourcesTableOrderingComposer,
          $$VideoSourcesTableAnnotationComposer,
          $$VideoSourcesTableCreateCompanionBuilder,
          $$VideoSourcesTableUpdateCompanionBuilder,
          (
            VideoSource,
            BaseReferences<_$AppDatabase, $VideoSourcesTable, VideoSource>,
          ),
          VideoSource,
          PrefetchHooks Function()
        > {
  $$VideoSourcesTableTableManager(_$AppDatabase db, $VideoSourcesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VideoSourcesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VideoSourcesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$VideoSourcesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String> rulePayload = const Value.absent(),
                Value<int> priority = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VideoSourcesCompanion(
                sourceId: sourceId,
                name: name,
                type: type,
                rulePayload: rulePayload,
                priority: priority,
                enabled: enabled,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceId,
                required String name,
                required String type,
                required String rulePayload,
                Value<int> priority = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => VideoSourcesCompanion.insert(
                sourceId: sourceId,
                name: name,
                type: type,
                rulePayload: rulePayload,
                priority: priority,
                enabled: enabled,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$VideoSourcesTable, VideoSource>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $VideoSourcesTable,
                    VideoSource
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$VideoSourcesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $VideoSourcesTable,
      VideoSource,
      $$VideoSourcesTableFilterComposer,
      $$VideoSourcesTableOrderingComposer,
      $$VideoSourcesTableAnnotationComposer,
      $$VideoSourcesTableCreateCompanionBuilder,
      $$VideoSourcesTableUpdateCompanionBuilder,
      (
        VideoSource,
        BaseReferences<_$AppDatabase, $VideoSourcesTable, VideoSource>,
      ),
      VideoSource,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$MediaItemsTableTableManager get mediaItems =>
      $$MediaItemsTableTableManager(_db, _db.mediaItems);
  $$WatchSessionsTableTableManager get watchSessions =>
      $$WatchSessionsTableTableManager(_db, _db.watchSessions);
  $$ReviewsTableTableManager get reviews =>
      $$ReviewsTableTableManager(_db, _db.reviews);
  $$TimestampNotesTableTableManager get timestampNotes =>
      $$TimestampNotesTableTableManager(_db, _db.timestampNotes);
  $$VideoSourcesTableTableManager get videoSources =>
      $$VideoSourcesTableTableManager(_db, _db.videoSources);
}
