/// 影视作品状态（严格对应 SPEC.md 4.1）
enum MediaStatus {
  watching('watching', '在看'),
  wishlist('wishlist', '想看'),
  completed('completed', '看完'),
  onHold('on_hold', '搁置'),
  dropped('dropped', '抛弃'),

  /// 片库浏览用的临时记录，不进首页/统计
  browsed('browsed', '片库');

  const MediaStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static MediaStatus fromDb(String value) {
    for (final item in values) {
      if (item.dbValue == value) return item;
    }
    return MediaStatus.wishlist;
  }
}

/// 影视分区常量
class MediaCategories {
  const MediaCategories._();

  static const String animeJp = '日漫';
  static const String animeUs = '美漫';
  static const String dramaCn = '国产剧';
  static const String movie = '电影';
  static const String other = '其他';

  static const List<String> defaults = <String>[
    animeJp,
    animeUs,
    dramaCn,
    movie,
  ];
}

/// 观看设备类型（严格对应 SPEC.md 4.1）
enum ReelDeviceType {
  androidPhone('android_phone', '手机'),
  ipad('ipad', 'iPad');

  const ReelDeviceType(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static ReelDeviceType fromDb(String value) {
    for (final item in values) {
      if (item.dbValue == value) return item;
    }
    return ReelDeviceType.androidPhone;
  }
}

/// 影评票根视觉风格（严格对应 SPEC.md 4.1）
enum TicketStyle {
  light('light', '骨白纸质版'),
  dark('dark', '墨黑典藏版');

  const TicketStyle(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static TicketStyle fromDb(String value) {
    for (final item in values) {
      if (item.dbValue == value) return item;
    }
    return TicketStyle.light;
  }
}

/// 开源影视源类型（严格对应 SPEC.md 4.1）
enum VideoSourceType {
  ruleJson('rule_json', '规则解析源'),
  webviewSniff('webview_sniff', '网页嗅探源'),
  webdav('webdav', 'WebDAV 影片库');

  const VideoSourceType(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static VideoSourceType fromDb(String value) {
    for (final item in values) {
      if (item.dbValue == value) return item;
    }
    return VideoSourceType.ruleJson;
  }
}
