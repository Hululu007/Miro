import 'package:material_ui/material_ui.dart';

/// 片名前置版画小图标定义（共 10 枚，与 SPEC.md 及 prototype.html 完全一致）
@immutable
class ReelEmblemSpec {
  const ReelEmblemSpec({
    required this.id,
    required this.name,
    required this.svgBodyBuilder,
  });

  final String id;
  final String name;
  final String Function(String hexColor) svgBodyBuilder;

  String buildSvg(Color color) {
    final hex = _toHexRgb(color);
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20">'
        '${svgBodyBuilder(hex)}'
        '</svg>';
  }

  static String _toHexRgb(Color color) {
    final r = (color.r * 255).round().toRadixString(16).padLeft(2, '0');
    final g = (color.g * 255).round().toRadixString(16).padLeft(2, '0');
    final b = (color.b * 255).round().toRadixString(16).padLeft(2, '0');
    return '#$r$g$b';
  }
}

class ReelEmblems {
  const ReelEmblems._();

  static final List<ReelEmblemSpec> all = <ReelEmblemSpec>[
    ReelEmblemSpec(
      id: 'starburst',
      name: '锋芒星',
      svgBodyBuilder: (c) =>
          '<path d="M10 1 L12.2 7.8 L19 10 L12.2 12.2 L10 19 L7.8 12.2 L1 10 L7.8 7.8 Z" fill="$c"/>',
    ),
    ReelEmblemSpec(
      id: 'lunar',
      name: '弯月环',
      svgBodyBuilder: (c) =>
          '<circle cx="10" cy="10" r="8" stroke="$c" stroke-width="1.2" stroke-dasharray="2 2" fill="none"/>'
          '<path d="M11.5 4.5 A5.5 5.5 0 1 0 11.5 15.5 A4.2 5.5 0 1 1 11.5 4.5 Z" fill="$c"/>',
    ),
    ReelEmblemSpec(
      id: 'lantern',
      name: '提灯星环',
      svgBodyBuilder: (c) =>
          '<circle cx="10" cy="10" r="8" stroke="$c" stroke-width="1.1" stroke-dasharray="1.5 2.5" fill="none"/>'
          '<path d="M10 4 L13.5 10 L10 16 L6.5 10 Z" fill="$c"/>'
          '<line x1="10" y1="1" x2="10" y2="4" stroke="$c" stroke-width="1.3"/>',
    ),
    ReelEmblemSpec(
      id: 'bird',
      name: '朱红飞鸟',
      svgBodyBuilder: (c) =>
          '<path d="M2 9 Q7 4 10 9 Q14 3 18 7 Q13 11 10 16 Q7 11 2 9 Z" fill="$c"/>',
    ),
    ReelEmblemSpec(
      id: 'chess',
      name: '棋局王冠',
      svgBodyBuilder: (c) =>
          '<path d="M4 16 L6 8 L10 11 L14 8 L16 16 Z" fill="$c"/>'
          '<rect x="3" y="16.5" width="14" height="2" fill="$c"/>'
          '<circle cx="10" cy="5" r="1.8" fill="$c"/>',
    ),
    ReelEmblemSpec(
      id: 'eye',
      name: '光圈之瞳',
      svgBodyBuilder: (c) =>
          '<path d="M1.5 10 Q10 3.5 18.5 10 Q10 16.5 1.5 10 Z" stroke="$c" stroke-width="1.5" fill="none"/>'
          '<circle cx="10" cy="10" r="3" fill="$c"/>',
    ),
    ReelEmblemSpec(
      id: 'wing',
      name: '天鹅羽翼',
      svgBodyBuilder: (c) =>
          '<path d="M3 16 C 3 8, 9 4, 17 3 C 14 7, 13 10, 16 11 C 11 12, 9 14, 12 16 Z" fill="$c"/>',
    ),
    ReelEmblemSpec(
      id: 'key',
      name: '剧场秘钥',
      svgBodyBuilder: (c) =>
          '<circle cx="6.5" cy="10" r="3.8" stroke="$c" stroke-width="1.6" fill="none"/>'
          '<line x1="10.3" y1="10" x2="18.5" y2="10" stroke="$c" stroke-width="1.8"/>'
          '<line x1="15" y1="10" x2="15" y2="14" stroke="$c" stroke-width="1.6"/>'
          '<line x1="17.8" y1="10" x2="17.8" y2="13" stroke="$c" stroke-width="1.6"/>',
    ),
    ReelEmblemSpec(
      id: 'hourglass',
      name: '几何沙漏',
      svgBodyBuilder: (c) =>
          '<path d="M4 3 H16 L10 10 L16 17 H4 L10 10 Z" stroke="$c" stroke-width="1.4" fill="none"/>'
          '<polygon points="7,16 13,16 10,12" fill="$c"/>',
    ),
    ReelEmblemSpec(
      id: 'curtain',
      name: '幕布双菱',
      svgBodyBuilder: (c) =>
          '<polygon points="6.5,3 11,10 6.5,17 2,10" fill="$c"/>'
          '<polygon points="13.5,3 18,10 13.5,17 9,10" stroke="$c" stroke-width="1.4" fill="none"/>',
    ),
  ];

  static ReelEmblemSpec byId(String? id) {
    if (id != null) {
      for (final item in all) {
        if (item.id == id) return item;
      }
    }
    return all.first;
  }

  /// 按作品 ID 稳定自动分配徽标，若设置了全局统一徽标则优先使用全局设置
  static ReelEmblemSpec resolveForMedia({
    required String mediaId,
    String? preferredEmblemId,
    String? globalEmblemId,
  }) {
    if (globalEmblemId != null && globalEmblemId.isNotEmpty) {
      return byId(globalEmblemId);
    }
    if (preferredEmblemId != null && preferredEmblemId.isNotEmpty) {
      return byId(preferredEmblemId);
    }
    final index =
        mediaId.codeUnits.fold<int>(0, (acc, c) => acc + c) % all.length;
    return all[index];
  }

  /// 按任意种子字符串稳定分配一枚版画徽标
  static ReelEmblemSpec forSeed(String seed) {
    final index = seed.codeUnits.fold<int>(0, (acc, c) => acc + c) % all.length;
    return all[index];
  }
}
