/// 三套剧场版画主题枚举（默认：锈湖朱墨）
enum ReelThemeType {
  rusty(
    storageKey: 'rusty',
    displayName: '锈湖朱墨',
    subtitle: '墨绿炭黑 × 铁锈朱红',
  ),
  cobalt(
    storageKey: 'cobalt',
    displayName: '先锋钴蓝',
    subtitle: '午夜深蓝 × 钴蓝深红',
  ),
  silent(
    storageKey: 'silent',
    displayName: '暗房默片',
    subtitle: '银盐暗房 × 胶片暗红',
  );

  const ReelThemeType({
    required this.storageKey,
    required this.displayName,
    required this.subtitle,
  });

  final String storageKey;
  final String displayName;
  final String subtitle;

  static ReelThemeType fromStorageKey(String? key) {
    for (final value in values) {
      if (value.storageKey == key) return value;
    }
    return ReelThemeType.rusty;
  }
}
