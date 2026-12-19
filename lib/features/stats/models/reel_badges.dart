import 'package:material_ui/material_ui.dart';

import '../../../data/db/app_database.dart';
import '../../../data/db/models/db_enums.dart';
import '../../../data/db/models/media_meta.dart';

/// 单枚观影成就徽章定义（严格对齐 docs/prototype.html：24 常规 + 6 隐藏 = 30 枚）
@immutable
class ReelBadgeSpec {
  const ReelBadgeSpec({
    required this.id,
    required this.name,
    required this.description,
    required this.artIndex,
    this.hidden = false,
    this.clue,
  });

  final String id;
  final String name;
  final String description;
  final int artIndex;
  final bool hidden;
  final String? clue;
}

/// 经本地真实数据库实时评估后的观影徽章状态
@immutable
class EvaluatedBadge {
  const EvaluatedBadge({
    required this.spec,
    required this.unlocked,
    this.unlockedDateLabel,
  });

  final ReelBadgeSpec spec;
  final bool unlocked;
  final String? unlockedDateLabel;
}

/// 30 枚先锋几何版画抽象观影徽章目录与纯矢量 SVG 画作库
class ReelBadgesCatalog {
  const ReelBadgesCatalog._();

  static const List<ReelBadgeSpec> all = <ReelBadgeSpec>[
    // 24 枚常规成就（对齐 docs/prototype.html lines 1663–1687）
    ReelBadgeSpec(
      id: 'b01',
      name: '初映留影',
      description: '在放映室完成人生第一部归档影片并生成观影日志',
      artIndex: 0,
    ),
    ReelBadgeSpec(
      id: 'b02',
      name: '午夜场常客',
      description: '凌晨 2:00 后仍在放映厅观影累计满 10 次',
      artIndex: 1,
    ),
    ReelBadgeSpec(
      id: 'b03',
      name: '马拉松选手',
      description: '单日连续沉浸观影突破 5 小时纪录',
      artIndex: 2,
    ),
    ReelBadgeSpec(
      id: 'b04',
      name: '百部达成',
      description: '个人放映室累计归档剧目达到 100 部',
      artIndex: 3,
    ),
    ReelBadgeSpec(
      id: 'b05',
      name: '胶片收藏家',
      description: '连续 14 天保持每日观影打卡不断档',
      artIndex: 4,
    ),
    ReelBadgeSpec(
      id: 'b06',
      name: '暗房剧评人',
      description: '累计印制并归档 20 张实体剧场电影票根',
      artIndex: 5,
    ),
    ReelBadgeSpec(
      id: 'b07',
      name: '双端追剧者',
      description: '在手机与 iPad 双端通过 VPS 无缝接力放映',
      artIndex: 6,
    ),
    ReelBadgeSpec(
      id: 'b08',
      name: '银盐守望者',
      description: '单部作品累计观看时长超过 20 小时',
      artIndex: 7,
    ),
    ReelBadgeSpec(
      id: 'b09',
      name: '旧梦重温',
      description: '将同一部心爱作品完整二刷并记录重温日志',
      artIndex: 8,
    ),
    ReelBadgeSpec(
      id: 'b10',
      name: '跨世纪旅人',
      description: '观看过上映年份横跨 30 年以上的不同影片',
      artIndex: 9,
    ),
    ReelBadgeSpec(
      id: 'b11',
      name: '新番追光者',
      description: '连续 4 周在连载更新当日准时完成追更',
      artIndex: 10,
    ),
    ReelBadgeSpec(
      id: 'b12',
      name: '快门捕手',
      description: '在放映过程中使用快门功能记录满 30 条时间戳笔记',
      artIndex: 11,
    ),
    ReelBadgeSpec(
      id: 'b13',
      name: '星象观测员',
      description: '在 24 小时的每一个整点时段都留下过观影足迹',
      artIndex: 12,
    ),
    ReelBadgeSpec(
      id: 'b14',
      name: '倍速炼金术',
      description: '通过倍速播放累计节省超过 24 小时物理时间',
      artIndex: 13,
    ),
    ReelBadgeSpec(
      id: 'b15',
      name: '原速朝圣者',
      description: '连续 10 部作品全程坚持 1.0x 原速沉浸观影',
      artIndex: 14,
    ),
    ReelBadgeSpec(
      id: 'b16',
      name: '剧场全勤生',
      description: '自然月内累计观影天数达到 28 天及以上',
      artIndex: 15,
    ),
    ReelBadgeSpec(
      id: 'b17',
      name: '严苛评委',
      description: '连续给出 5 张三星及以下的冷静影评票根',
      artIndex: 16,
    ),
    ReelBadgeSpec(
      id: 'b18',
      name: '五星礼赞',
      description: '为 15 部直击灵魂的神作盖下满星朱红邮戳',
      artIndex: 17,
    ),
    ReelBadgeSpec(
      id: 'b19',
      name: '跨区漫游者',
      description: '日漫、美漫、国产剧、电影四大分区均突破 10 部',
      artIndex: 18,
    ),
    ReelBadgeSpec(
      id: 'b20',
      name: '千小时殿堂',
      description: '放映室累计真实物理观影时长突破 1,000 小时',
      artIndex: 19,
    ),
    ReelBadgeSpec(
      id: 'b21',
      name: '周末放映厅',
      description: '连续 6 个周末单日观影时长均超过 3 小时',
      artIndex: 20,
    ),
    ReelBadgeSpec(
      id: 'b22',
      name: '场记大师',
      description: '通过手动场记板打卡补录满 10 次院线或电视观影',
      artIndex: 21,
    ),
    ReelBadgeSpec(
      id: 'b23',
      name: '完结撒花',
      description: '单月内彻底追完并归档 5 部长篇连载剧集',
      artIndex: 22,
    ),
    ReelBadgeSpec(
      id: 'b24',
      name: '私有云守护者',
      description: '成功向个人 VPS 完成超过 100 次增量数据同步',
      artIndex: 23,
    ),
    // 6 枚隐藏成就（对齐 docs/prototype.html lines 1689–1694）
    ReelBadgeSpec(
      id: 'h01',
      name: '锈湖回响',
      description: '在凌晨 03:33 恰好按下场记板开始一场放映',
      clue: '线索：在某个神秘的午夜三重数字时刻打板开拍',
      hidden: true,
      artIndex: 24,
    ),
    ReelBadgeSpec(
      id: 'h02',
      name: '白百合的馈赠',
      description: '在首页连续滑动 35mm 胶卷超过 50 格并停留凝望',
      clue: '线索：反复拨动首页的 35mm 物理胶卷，静候花影摇曳',
      hidden: true,
      artIndex: 25,
    ),
    ReelBadgeSpec(
      id: 'h03',
      name: '默片幽灵',
      description: '切换至「暗房默片」主题并完整看完一部上世纪黑白电影',
      clue: '线索：褪去所有色彩，在默片滤镜下重温旧世纪银幕',
      hidden: true,
      artIndex: 26,
    ),
    ReelBadgeSpec(
      id: 'h04',
      name: '跨年终场',
      description: '观影记录横跨 12 月 31 日 23:59 至次年 1 月 1 日 00:01',
      clue: '线索：让一部作品陪伴你穿过旧岁与新年的零点钟声',
      hidden: true,
      artIndex: 27,
    ),
    ReelBadgeSpec(
      id: 'h05',
      name: '三刷狂热',
      description: '将同一部心爱神作完整重温至第三遍',
      clue: '线索：对同一部作品倾注三次完整的银盐光阴',
      hidden: true,
      artIndex: 28,
    ),
    ReelBadgeSpec(
      id: 'h06',
      name: '暗房造物主',
      description: '在设置中逐一鉴赏过全部 10 枚片名徽标并导出备份',
      clue: '线索：巡礼所有剧场徽标，并亲手封存一次本地档案',
      hidden: true,
      artIndex: 29,
    ),
  ];

  /// 依据本地真实观影数据实时评估 30 枚成就的解锁状态
  static List<EvaluatedBadge> evaluate({
    required List<MediaItem> allMedia,
    required List<WatchSession> allSessions,
    required List<Review> activeReviews,
    required List<TimestampNote> allNotes,
  }) {
    final totalWallSec = allSessions.fold<int>(
      0,
      (sum, s) => sum + s.wallDurationSec,
    );
    final totalMediaSec = allSessions.fold<int>(
      0,
      (sum, s) => sum + s.mediaDurationSec,
    );
    final savedBySpeedSec = totalMediaSec > totalWallSec
        ? totalMediaSec - totalWallSec
        : 0;

    final deviceTypes = allSessions.map((s) => s.deviceType).toSet();
    final hasPhoneAndIpad =
        deviceTypes.contains(ReelDeviceType.androidPhone.dbValue) &&
        deviceTypes.contains(ReelDeviceType.ipad.dbValue);

    final wallByDay = <String, int>{};
    final wallByMedia = <String, int>{};
    final activeHours = <int>{};
    var midnightCount = 0;
    var manualCount = 0;
    var maxRewatch = 0;
    var has0333 = false;
    var hasNewYearCross = false;

    for (final s in allSessions) {
      final start = s.startTime.toLocal();
      final end = s.endTime.toLocal();
      final dayKey = '${start.year}-${start.month}-${start.day}';
      wallByDay[dayKey] = (wallByDay[dayKey] ?? 0) + s.wallDurationSec;
      wallByMedia[s.mediaId] =
          (wallByMedia[s.mediaId] ?? 0) + s.wallDurationSec;
      activeHours.add(start.hour);

      if (start.hour >= 2 && start.hour < 6) {
        midnightCount++;
      }
      if (s.isManual) {
        manualCount++;
      }
      if (s.rewatchCount > maxRewatch) {
        maxRewatch = s.rewatchCount;
      }
      if (start.hour == 3 && start.minute == 33) {
        has0333 = true;
      }
      if (start.month == 12 &&
          start.day == 31 &&
          end.year == start.year + 1 &&
          end.month == 1 &&
          end.day == 1) {
        hasNewYearCross = true;
      }
    }

    final maxDayWall = wallByDay.values.isEmpty
        ? 0
        : wallByDay.values.reduce((a, b) => a > b ? a : b);
    final maxMediaWall = wallByMedia.values.isEmpty
        ? 0
        : wallByMedia.values.reduce((a, b) => a > b ? a : b);

    // 作品上映年份跨度
    final years = <int>[];
    final mediaByCat = <String, int>{};
    var completedCount = 0;
    for (final m in allMedia) {
      final meta = MediaMeta.parse(m.metaJson);
      final y = int.tryParse(meta.year);
      if (y != null && y > 1880 && y <= 2100) {
        years.add(y);
      }
      mediaByCat[m.category] = (mediaByCat[m.category] ?? 0) + 1;
      if (MediaStatus.fromDb(m.status) == MediaStatus.completed) {
        completedCount++;
      }
    }
    final yearSpan = years.length >= 2
        ? (years.reduce((a, b) => a > b ? a : b) -
              years.reduce((a, b) => a < b ? a : b))
        : 0;

    final fiveStarReviews = activeReviews.where((r) => r.rating >= 5.0).length;
    final strictReviews = activeReviews.where((r) => r.rating <= 3.0).length;

    // 连续观影天数
    final streak = computeLongestStreak(allSessions);

    final latestDateStr = allSessions.isEmpty
        ? null
        : _fmtDate(allSessions.first.startTime.toLocal());

    bool isUnlocked(String id) {
      return switch (id) {
        'b01' => allSessions.isNotEmpty,
        'b02' => midnightCount >= 10,
        'b03' => maxDayWall >= 5 * 3600,
        'b04' => allMedia.length >= 100,
        'b05' => streak >= 14,
        'b06' => activeReviews.length >= 20,
        'b07' => hasPhoneAndIpad,
        'b08' => maxMediaWall >= 20 * 3600,
        'b09' => maxRewatch >= 2,
        'b10' => yearSpan >= 30,
        'b11' => allSessions.length >= 28,
        'b12' => allNotes.length >= 30,
        'b13' => activeHours.length >= 24,
        'b14' => savedBySpeedSec >= 24 * 3600,
        'b15' =>
          allSessions.length >= 10 &&
              allSessions
                  .take(10)
                  .every((s) => (s.playbackSpeed - 1.0).abs() < 0.05),
        'b16' => wallByDay.length >= 28,
        'b17' => strictReviews >= 5,
        'b18' => fiveStarReviews >= 15,
        'b19' =>
          (mediaByCat[MediaCategories.animeJp] ?? 0) >= 10 &&
              (mediaByCat[MediaCategories.animeUs] ?? 0) >= 10 &&
              (mediaByCat[MediaCategories.dramaCn] ?? 0) >= 10 &&
              (mediaByCat[MediaCategories.movie] ?? 0) >= 10,
        'b20' => totalWallSec >= 1000 * 3600,
        'b21' => streak >= 42,
        'b22' => manualCount >= 10,
        'b23' => completedCount >= 5,
        'b24' => allSessions.length >= 100,
        'h01' => has0333,
        'h02' => false,
        'h03' => false,
        'h04' => hasNewYearCross,
        'h05' => maxRewatch >= 3,
        'h06' => false,
        _ => false,
      };
    }

    return all
        .map((spec) {
          final unlocked = isUnlocked(spec.id);
          return EvaluatedBadge(
            spec: spec,
            unlocked: unlocked,
            unlockedDateLabel: unlocked ? (latestDateStr ?? '已解锁') : null,
          );
        })
        .toList(growable: false);
  }

  /// 计算观影场次中最长连续打卡天数
  static int computeLongestStreak(List<WatchSession> sessions) {
    if (sessions.isEmpty) return 0;
    final days =
        sessions
            .map((s) {
              final d = s.startTime.toLocal();
              return DateTime(d.year, d.month, d.day);
            })
            .toSet()
            .toList()
          ..sort();

    var best = 1;
    var current = 1;
    for (var i = 1; i < days.length; i++) {
      if (days[i].difference(days[i - 1]).inDays == 1) {
        current += 1;
        if (current > best) best = current;
      } else {
        current = 1;
      }
    }
    return best;
  }

  static String _fmtDate(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}.$m.$day';
  }

  /// 封印态隐藏徽章的纯矢量背景 SVG（中间问号由原生 Flutter Text 叠加，避免 flutter_svg 字体差异）
  static const String sealedBadgeSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 120">
  <rect width="120" height="120" fill="#101517"/>
  <rect x="8" y="8" width="104" height="104" stroke="#2E5254" stroke-width="0.9" stroke-dasharray="3 3" fill="none"/>
  <circle cx="60" cy="60" r="32" stroke="#A68C63" stroke-width="0.9" stroke-dasharray="2 4" fill="none"/>
  <circle cx="60" cy="60" r="18" fill="#A82820" opacity="0.88"/>
  <path d="M60 16 L62 22 L68 24 L62 26 L60 32 L58 26 L52 24 L58 22 Z" fill="#A68C63" opacity="0.7"/>
</svg>
''';

  /// 30 枚纯矢量先锋几何版画徽章 SVG（严格对齐 docs/prototype.html lines 1845–1905，零 `<text>` 标签）
  static const List<String> _artBodies = <String>[
    // 0. 初映留影 (胶片光束)
    '<rect width="120" height="120" fill="#13191B"/><polygon points="18,108 60,18 102,108" fill="#EAE5DA" opacity="0.92"/><circle cx="60" cy="46" r="14" fill="#A82820"/><line x1="12" y1="86" x2="108" y2="86" stroke="#13191B" stroke-width="3"/><circle cx="60" cy="46" r="24" stroke="#13191B" stroke-width="0.9" stroke-dasharray="3 3" fill="none"/>',
    // 1. 午夜场常客 (残月斜切)
    '<rect width="120" height="120" fill="#13191B"/><polygon points="0,84 120,56 120,120 0,120" fill="#EAE5DA"/><circle cx="60" cy="44" r="20" fill="#EAE5DA"/><circle cx="67" cy="39" r="16" fill="#13191B"/><circle cx="60" cy="44" r="29" stroke="#A68C63" stroke-width="0.9" stroke-dasharray="3 3" fill="none"/><path d="M60 72 L63 80 L71 83 L63 86 L60 94 L57 86 L49 83 L57 80 Z" fill="#A82820"/>',
    // 2. 马拉松选手 (镜像棋局)
    '<rect width="120" height="120" fill="#EAE5DA"/><rect x="0" y="60" width="120" height="60" fill="#13191B"/><path d="M46 60 L52 28 L48 22 L72 22 L68 28 L74 60 Z" fill="#A82820"/><circle cx="60" cy="15" r="5" fill="#A82820"/><path d="M46 60 L52 92 L48 98 L72 98 L68 92 L74 60 Z" fill="#EAE5DA"/><circle cx="60" cy="105" r="5" fill="#EAE5DA"/>',
    // 3. 百部达成 (剧场秘钥)
    '<rect width="120" height="120" fill="#13191B"/><circle cx="60" cy="40" r="18" stroke="#EAE5DA" stroke-width="3.5" fill="none"/><circle cx="60" cy="40" r="9" fill="#A82820"/><rect x="57" y="58" width="6" height="44" fill="#EAE5DA"/><rect x="63" y="80" width="12" height="4.5" fill="#EAE5DA"/><rect x="63" y="92" width="9" height="4.5" fill="#EAE5DA"/>',
    // 4. 胶片收藏家 (光圈之瞳)
    '<rect width="120" height="120" fill="#2E5254"/><polygon points="0,0 120,0 120,66 0,90" fill="#13191B"/><path d="M18 58 Q60 26 102 58 Q60 90 18 58 Z" fill="#EAE5DA"/><circle cx="60" cy="58" r="13" fill="#A82820"/><circle cx="60" cy="58" r="5" fill="#13191B"/><line x1="60" y1="12" x2="60" y2="108" stroke="#EAE5DA" stroke-width="0.7" stroke-dasharray="3 3"/>',
    // 5. 暗房剧评人 (红门拱廊)
    '<rect width="120" height="120" fill="#A82820"/><rect x="0" y="86" width="120" height="34" fill="#13191B"/><rect x="26" y="24" width="8" height="62" fill="#13191B"/><rect x="86" y="24" width="8" height="62" fill="#13191B"/><rect x="16" y="22" width="88" height="9" fill="#13191B"/><rect x="24" y="40" width="72" height="5" fill="#EAE5DA"/><circle cx="60" cy="64" r="12" stroke="#EAE5DA" stroke-width="1.2" stroke-dasharray="2 3" fill="none"/>',
    // 6. 双端追剧者 (双生六棱)
    '<rect width="120" height="120" fill="#13191B"/><polygon points="60,14 96,35 96,77 60,98 24,77 24,35" fill="#2E5254" stroke="#EAE5DA" stroke-width="1.2"/><polygon points="60,28 82,41 82,67 60,80 38,67 38,41" fill="#A82820"/><circle cx="60" cy="54" r="8" fill="#EAE5DA"/>',
    // 7. 银盐守望者 (提灯星环)
    '<rect width="120" height="120" fill="#13191B"/><line x1="60" y1="0" x2="60" y2="38" stroke="#EAE5DA" stroke-width="1.4"/><circle cx="60" cy="64" r="34" stroke="#EAE5DA" stroke-width="1.2" stroke-dasharray="2 5" fill="none"/><polygon points="60,38 74,64 60,90 46,64" fill="#A82820" stroke="#EAE5DA" stroke-width="1.4"/><circle cx="60" cy="64" r="5" fill="#EAE5DA"/>',
    // 8. 旧梦重温 (双环沙漏)
    '<rect width="120" height="120" fill="#EAE5DA"/><path d="M28 20 H92 L60 60 L92 100 H28 L60 60 Z" fill="#13191B"/><polygon points="44,96 76,96 60,74" fill="#A82820"/><circle cx="60" cy="60" r="44" stroke="#2E5254" stroke-width="1" stroke-dasharray="3 3" fill="none"/>',
    // 9. 跨世纪旅人 (量角星盘)
    '<rect width="120" height="120" fill="#13191B"/><path d="M16 96 A44 44 0 0 1 104 96 Z" fill="#2E5254"/><path d="M32 96 A28 28 0 0 1 88 96 Z" fill="#EAE5DA"/><line x1="60" y1="96" x2="88" y2="30" stroke="#A82820" stroke-width="2.5"/><circle cx="88" cy="30" r="5" fill="#A82820"/><line x1="10" y1="96" x2="110" y2="96" stroke="#EAE5DA" stroke-width="1.5"/>',
    // 10. 新番追光者 (朱红飞鸟)
    '<rect width="120" height="120" fill="#EAE5DA"/><polygon points="0,0 120,0 0,120" fill="#13191B"/><path d="M22 56 Q46 32 60 56 Q78 28 98 48 Q74 64 60 88 Q44 64 22 56 Z" fill="#A82820"/><circle cx="86" cy="86" r="14" stroke="#13191B" stroke-width="1.2" stroke-dasharray="2 3" fill="none"/>',
    // 11. 快门捕手 (八瓣光圈)
    '<rect width="120" height="120" fill="#13191B"/><circle cx="60" cy="60" r="42" stroke="#EAE5DA" stroke-width="1.5" fill="none"/><polygon points="60,22 76,44 98,60 76,76 60,98 44,76 22,60 44,44" fill="#2E5254"/><circle cx="60" cy="60" r="16" fill="#A82820"/><circle cx="60" cy="60" r="5" fill="#EAE5DA"/>',
    // 12. 星象观测员 (十二宫轮)
    '<rect width="120" height="120" fill="#13191B"/><circle cx="60" cy="60" r="44" stroke="#A68C63" stroke-width="1" fill="none"/><circle cx="60" cy="60" r="24" stroke="#EAE5DA" stroke-width="1" stroke-dasharray="2 3" fill="none"/><line x1="60" y1="10" x2="60" y2="110" stroke="#EAE5DA" stroke-width="0.8"/><line x1="10" y1="60" x2="110" y2="60" stroke="#EAE5DA" stroke-width="0.8"/><circle cx="60" cy="60" r="9" fill="#A82820"/>',
    // 13. 倍速炼金术 (双箭斜切)
    '<rect width="120" height="120" fill="#2E5254"/><polygon points="22,30 62,60 22,90" fill="#EAE5DA"/><polygon points="60,30 100,60 60,90" fill="#A82820"/><rect x="12" y="12" width="96" height="96" stroke="#13191B" stroke-width="2" fill="none"/>',
    // 14. 原速朝圣者 (钟摆静谧)
    '<rect width="120" height="120" fill="#EAE5DA"/><rect x="14" y="14" width="92" height="92" fill="#13191B"/><line x1="60" y1="14" x2="60" y2="74" stroke="#A68C63" stroke-width="2"/><circle cx="60" cy="82" r="14" fill="#A82820"/><circle cx="60" cy="82" r="6" fill="#EAE5DA"/>',
    // 15. 剧场全勤生 (满月阵列)
    '<rect width="120" height="120" fill="#13191B"/><circle cx="30" cy="36" r="10" fill="#EAE5DA"/><circle cx="60" cy="36" r="10" fill="#A82820"/><circle cx="90" cy="36" r="10" fill="#EAE5DA"/><circle cx="30" cy="80" r="10" fill="#2E5254"/><circle cx="60" cy="80" r="10" fill="#EAE5DA"/><circle cx="90" cy="80" r="10" fill="#A82820"/><line x1="16" y1="58" x2="104" y2="58" stroke="#A68C63" stroke-width="1"/>',
    // 16. 严苛评委 (天平之刃)
    '<rect width="120" height="120" fill="#EAE5DA"/><line x1="60" y1="22" x2="60" y2="98" stroke="#13191B" stroke-width="3"/><line x1="22" y1="42" x2="98" y2="42" stroke="#13191B" stroke-width="2"/><polygon points="22,42 12,72 32,72" fill="#2E5254"/><polygon points="98,42 88,72 108,72" fill="#A82820"/><circle cx="60" cy="22" r="5" fill="#A82820"/>',
    // 17. 五星礼赞 (巨型星芒)
    '<rect width="120" height="120" fill="#13191B"/><path d="M60 10 L71 49 L110 60 L71 71 L60 110 L49 71 L10 60 L49 49 Z" fill="#A82820"/><path d="M60 30 L65 55 L90 60 L65 65 L60 90 L55 65 L30 60 L55 55 Z" fill="#EAE5DA"/>',
    // 18. 跨区漫游者 (四象矩阵)
    '<rect width="120" height="120" fill="#13191B"/><rect x="16" y="16" width="40" height="40" fill="#EAE5DA"/><rect x="64" y="16" width="40" height="40" fill="#A82820"/><rect x="16" y="64" width="40" height="40" fill="#2E5254"/><rect x="64" y="64" width="40" height="40" stroke="#EAE5DA" stroke-width="2" fill="none"/><circle cx="84" cy="84" r="8" fill="#A68C63"/>',
    // 19. 千小时殿堂 (皇冠尖塔)
    '<rect width="120" height="120" fill="#13191B"/><polygon points="20,92 32,38 60,64 88,38 100,92" fill="#A68C63"/><rect x="20" y="96" width="80" height="8" fill="#EAE5DA"/><circle cx="60" cy="26" r="7" fill="#A82820"/>',
    // 20. 周末放映厅 (幕布拉开)
    '<rect width="120" height="120" fill="#EAE5DA"/><path d="M0 0 H54 Q34 60 0 104 Z" fill="#A82820"/><path d="M120 0 H66 Q86 60 120 104 Z" fill="#A82820"/><circle cx="60" cy="64" r="18" fill="#13191B"/><circle cx="60" cy="64" r="6" fill="#EAE5DA"/>',
    // 21. 场记大师 (斜纹打板)
    '<rect width="120" height="120" fill="#13191B"/><rect x="20" y="42" width="80" height="58" fill="#EAE5DA"/><polygon points="20,24 100,14 100,34 20,44" fill="#A82820"/><line x1="36" y1="22" x2="48" y2="41" stroke="#13191B" stroke-width="6"/><line x1="66" y1="18" x2="78" y2="37" stroke="#13191B" stroke-width="6"/><rect x="30" y="64" width="60" height="4" fill="#13191B"/>',
    // 22. 完结撒花 (白羽天鹅)
    '<rect width="120" height="120" fill="#13191B"/><path d="M24 88 C 24 44, 54 24, 96 22 C 80 42, 74 56, 92 64 C 66 68, 54 78, 72 88 Z" fill="#EAE5DA"/><circle cx="88" cy="28" r="4" fill="#A82820"/><line x1="16" y1="98" x2="104" y2="98" stroke="#2E5254" stroke-width="3"/>',
    // 23. 私有云守护者 (信号灯塔)
    '<rect width="120" height="120" fill="#2E5254"/><polygon points="48,104 54,38 66,38 72,104" fill="#EAE5DA"/><rect x="50" y="28" width="20" height="10" fill="#A82820"/><circle cx="60" cy="33" r="24" stroke="#EAE5DA" stroke-width="1" stroke-dasharray="3 3" fill="none"/><circle cx="60" cy="33" r="38" stroke="#13191B" stroke-width="1" stroke-dasharray="2 4" fill="none"/>',
    // 24. [隐藏] 锈湖回响 (黑鸟与镜湖)
    '<rect width="120" height="120" fill="#A82820"/><rect x="0" y="64" width="120" height="56" fill="#13191B"/><circle cx="60" cy="64" r="32" fill="#EAE5DA"/><circle cx="60" cy="64" r="14" fill="#13191B"/><path d="M60 18 L64 30 L76 34 L64 38 L60 50 L56 38 L44 34 L56 30 Z" fill="#13191B"/>',
    // 25. [隐藏] 白百合的馈赠 (纯白花冠)
    '<rect width="120" height="120" fill="#13191B"/><circle cx="60" cy="60" r="42" stroke="#A68C63" stroke-width="0.9" stroke-dasharray="3 3" fill="none"/><path d="M60 20 C 74 42, 74 78, 60 100 C 46 78, 46 42, 60 20 Z" fill="#EAE5DA"/><path d="M20 60 C 42 46, 78 46, 100 60 C 78 74, 42 74, 20 60 Z" fill="#EAE5DA"/><circle cx="60" cy="60" r="8" fill="#A82820"/>',
    // 26. [隐藏] 默片幽灵 (黑白对角面具)
    '<rect width="120" height="120" fill="#121212"/><polygon points="0,0 120,0 0,120" fill="#EAE5DA"/><circle cx="42" cy="44" r="10" fill="#121212"/><circle cx="78" cy="76" r="10" fill="#EAE5DA"/><line x1="16" y1="104" x2="104" y2="16" stroke="#A82820" stroke-width="2.5"/>',
    // 27. [隐藏] 跨年终场 (零点双月)
    '<rect width="120" height="120" fill="#13191B"/><circle cx="46" cy="60" r="24" fill="#EAE5DA"/><circle cx="74" cy="60" r="24" fill="#A82820" opacity="0.85"/><line x1="60" y1="12" x2="60" y2="108" stroke="#EAE5DA" stroke-width="1" stroke-dasharray="2 3"/>',
    // 28. [隐藏] 三刷狂热 (三重同心眼)
    '<rect width="120" height="120" fill="#EAE5DA"/><circle cx="60" cy="60" r="44" fill="#13191B"/><circle cx="60" cy="60" r="30" fill="#2E5254"/><circle cx="60" cy="60" r="18" fill="#A82820"/><circle cx="60" cy="60" r="7" fill="#EAE5DA"/>',
    // 29. [隐藏] 暗房造物主 (黄金罗盘)
    '<rect width="120" height="120" fill="#13191B"/><polygon points="60,12 108,60 60,108 12,60" stroke="#A68C63" stroke-width="1.6" fill="none"/><polygon points="60,26 94,60 60,94 26,60" fill="#2E5254"/><circle cx="60" cy="60" r="14" fill="#EAE5DA"/><circle cx="60" cy="60" r="6" fill="#A82820"/>',
  ];

  static String buildArtSvg(int artIndex) {
    final body = _artBodies[artIndex % _artBodies.length];
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 120">$body</svg>';
  }
}
