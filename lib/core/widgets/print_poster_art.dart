import 'dart:io';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/poster_print_filter.dart';

/// 2:3 标准竖版电影海报渲染器（支持真实网络封面或剧场版画矢量海报，内置 5×4 版画滤镜）
class PrintPosterArt extends StatelessWidget {
  const PrintPosterArt({
    super.key,
    required this.title,
    this.subtitle,
    this.posterUrl,
    this.posterKey,
    this.applyPrintFilter = false,
  });

  final String title;
  final String? subtitle;
  final String? posterUrl;
  final String? posterKey;
  final bool applyPrintFilter;

  @override
  Widget build(BuildContext context) {
    Widget content;
    final rawPoster = posterUrl?.trim() ?? '';
    if (rawPoster.startsWith('/') || rawPoster.startsWith('file://')) {
      content = Image.file(
        File(
          rawPoster.startsWith('file://')
              ? Uri.parse(rawPoster).toFilePath()
              : rawPoster,
        ),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _VectorPrintPoster(
          posterKey: posterKey,
          title: title,
          subtitle: subtitle,
        ),
      );
    } else if (rawPoster.isNotEmpty) {
      content = Image.network(
        rawPoster,
        fit: BoxFit.cover,
        // 豆瓣图床校验 Referer/UA，不带就 418 只剩占位版画
        headers: rawPoster.contains('douban')
            ? const <String, String>{
                'User-Agent':
                    'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) '
                    'AppleWebKit/605.1.15 Mobile/15E148',
                'Referer': 'https://m.douban.com/',
              }
            : null,
        errorBuilder: (_, _, _) => _VectorPrintPoster(
          posterKey: posterKey,
          title: title,
          subtitle: subtitle,
        ),
      );
    } else {
      content = _VectorPrintPoster(
        posterKey: posterKey,
        title: title,
        subtitle: subtitle,
      );
    }

    return PosterPrintFiltered(enabled: applyPrintFilter, child: content);
  }
}

class _VectorPrintPoster extends StatelessWidget {
  const _VectorPrintPoster({
    required this.posterKey,
    required this.title,
    this.subtitle,
  });

  final String? posterKey;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final spec = _posterSpecFor(posterKey, title, subtitle);
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        SvgPicture.string(
          '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 180">'
          '${spec.svgBody}'
          '</svg>',
          fit: BoxFit.cover,
        ),
        Positioned(
          left: 6,
          right: 6,
          bottom: 7,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'serif',
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFEAE5DA),
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 1.5),
              Text(
                spec.caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 6.5,
                  letterSpacing: 1.2,
                  color: Color(0xFFA68C63),
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  _PosterVectorSpec _posterSpecFor(
    String? key,
    String title,
    String? subtitle,
  ) {
    final fallbackCaption = (subtitle != null && subtitle.isNotEmpty)
        ? subtitle
        : 'REEL · ARCHIVE';
    return switch (key) {
      'frieren' => const _PosterVectorSpec(
        caption: 'FRIEREN · 2023',
        svgBody:
            '<rect width="120" height="180" fill="#182C2E"/>'
            '<circle cx="60" cy="66" r="34" stroke="#EAE5DA" stroke-width="0.9" stroke-dasharray="3 4" fill="none" opacity="0.6"/>'
            '<circle cx="60" cy="66" r="24" fill="#EAE5DA"/>'
            '<polygon points="0,134 38,104 68,126 100,98 120,120 120,180 0,180" fill="#111618"/>'
            '<line x1="60" y1="90" x2="60" y2="146" stroke="#A82820" stroke-width="2.2"/>'
            '<polygon points="60,114 66,144 54,144" fill="#EAE5DA"/>'
            '<circle cx="60" cy="112" r="4" fill="#A82820"/>',
      ),
      'ghost' => const _PosterVectorSpec(
        caption: 'GHOST IN SHELL',
        svgBody:
            '<rect width="120" height="180" fill="#11191D"/>'
            '<rect x="18" y="22" width="12" height="96" fill="#2E5254" opacity="0.5"/>'
            '<rect x="38" y="14" width="14" height="104" fill="#2E5254" opacity="0.7"/>'
            '<rect x="64" y="26" width="12" height="92" fill="#2E5254" opacity="0.55"/>'
            '<rect x="86" y="18" width="14" height="100" fill="#2E5254" opacity="0.45"/>'
            '<circle cx="60" cy="74" r="26" stroke="#EAE5DA" stroke-width="1.2" fill="#13191B"/>'
            '<circle cx="60" cy="74" r="14" fill="#A82820" opacity="0.88"/>'
            '<line x1="12" y1="74" x2="108" y2="74" stroke="#A82820" stroke-width="1"/>'
            '<line x1="60" y1="26" x2="60" y2="122" stroke="#EAE5DA" stroke-width="0.7" stroke-dasharray="2 3"/>',
      ),
      'arcane' => const _PosterVectorSpec(
        caption: 'ARCANE · 2024',
        svgBody:
            '<rect width="120" height="180" fill="#161418"/>'
            '<polygon points="0,0 120,0 0,145" fill="#A82820" opacity="0.86"/>'
            '<polygon points="120,35 120,180 0,180" fill="#1A2E35"/>'
            '<line x1="0" y1="145" x2="120" y2="35" stroke="#EAE5DA" stroke-width="2"/>'
            '<circle cx="38" cy="52" r="18" stroke="#EAE5DA" stroke-width="1.2" fill="none"/>'
            '<circle cx="82" cy="112" r="18" fill="#EAE5DA"/>'
            '<circle cx="82" cy="112" r="7" fill="#A82820"/>',
      ),
      'season' => const _PosterVectorSpec(
        caption: 'THE LONG SEASON',
        svgBody:
            '<rect width="120" height="180" fill="#EAE5DA"/>'
            '<rect x="0" y="108" width="120" height="72" fill="#13191B"/>'
            '<circle cx="60" cy="64" r="28" fill="#A68C63" opacity="0.88"/>'
            '<line x1="16" y1="108" x2="104" y2="108" stroke="#A82820" stroke-width="3"/>'
            '<path d="M52 108 L56 54 L64 54 L68 108 Z" fill="#13191B"/>'
            '<circle cx="60" cy="44" r="5" fill="#A82820"/>',
      ),
      'actress' => const _PosterVectorSpec(
        caption: 'MILLENNIUM · 2001',
        svgBody:
            '<rect width="120" height="180" fill="#13191B"/>'
            '<circle cx="60" cy="56" r="22" stroke="#EAE5DA" stroke-width="3" fill="none"/>'
            '<circle cx="60" cy="56" r="10" fill="#A82820"/>'
            '<rect x="57" y="78" width="6" height="52" fill="#EAE5DA"/>'
            '<rect x="63" y="102" width="14" height="5" fill="#EAE5DA"/>'
            '<rect x="63" y="114" width="10" height="5" fill="#EAE5DA"/>'
            '<circle cx="60" cy="56" r="38" stroke="#A68C63" stroke-width="0.8" stroke-dasharray="3 4" fill="none"/>',
      ),
      'mononoke' => const _PosterVectorSpec(
        caption: 'MONONOKE · 2007',
        svgBody:
            '<rect width="120" height="180" fill="#A82820"/>'
            '<rect x="0" y="128" width="120" height="52" fill="#13191B"/>'
            '<rect x="26" y="24" width="68" height="86" stroke="#EAE5DA" stroke-width="1.5" fill="#13191B"/>'
            '<polygon points="60,34 84,67 60,100 36,67" fill="#EAE5DA"/>'
            '<circle cx="60" cy="67" r="11" fill="#A82820"/>'
            '<circle cx="60" cy="67" r="4" fill="#13191B"/>',
      ),
      _ => _PosterVectorSpec(
        caption: fallbackCaption,
        svgBody:
            '<rect width="120" height="180" fill="#13191B"/>'
            '<circle cx="60" cy="70" r="36" stroke="#A68C63" stroke-width="0.9" stroke-dasharray="3 4" fill="none"/>'
            '<polygon points="60,36 86,70 60,104 34,70" fill="#2E5254"/>'
            '<circle cx="60" cy="70" r="10" fill="#A82820"/>'
            '<rect x="0" y="132" width="120" height="48" fill="#0E1315"/>',
      ),
    };
  }
}

class _PosterVectorSpec {
  const _PosterVectorSpec({required this.caption, required this.svgBody});

  final String caption;
  final String svgBody;
}
