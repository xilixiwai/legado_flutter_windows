// Frozen comparison adapters. Generated from the pre-existing GLM 1.0.96
// renderer and the existing, uncommitted DeepSeek waterline study. These are
// reference surfaces only; no production theme is replaced. See provenance.json.
// Keep unused original constructor branches intact for auditability. The study
// always supplies Liquid tokens, but the frozen source retains its null fallback.
// ignore_for_file: unused_element, unused_element_parameter, unnecessary_null_comparison, dead_code, unnecessary_nullable_for_final_variable_declarations, library_private_types_in_public_api
import 'package:flutter/material.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/ui/theme/app_icons.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';

const kLegacyCardRadius = 10.0;
const kLegacyControlRadius = 8.0;

class _FrozenBook {
  const _FrozenBook(this.book, this.cover);
  final Book book;
  final Widget cover;
}

AppLayoutTokens _deepLayout(BuildContext context) =>
    AppTheme.layoutOf(context).copyWith(bookCardRadius: 14, controlRadius: 10);

_DeepTokens _deepTokens(bool dark) {
  final primary = dark ? const Color(0xFF62C9DE) : const Color(0xFF0B6E8F);
  return _DeepTokens(
    cardFill: dark
        ? const Color(0xFF143644).withValues(alpha: .62)
        : Colors.white.withValues(alpha: .52),
    cardFillCool: dark ? const Color(0xFF0A2531) : const Color(0xFFCFE6F0),
    cardHoverFill: dark
        ? const Color(0xFF1A4250).withValues(alpha: .70)
        : Colors.white.withValues(alpha: .68),
    cardSelectedTint: (dark ? const Color(0xFF62C9DE) : primary).withValues(
      alpha: dark ? .18 : .14,
    ),
    cardSheen: Colors.white.withValues(alpha: dark ? .10 : .18),
    cardRim: Colors.white.withValues(alpha: dark ? .34 : .92),
    cardRimHover: Colors.white.withValues(alpha: dark ? .48 : 1),
    cardRimSelected: Colors.white.withValues(alpha: dark ? .52 : .95),
    cardRimFade: Colors.white.withValues(alpha: dark ? .04 : .10),
    cardWaterLine: (dark ? Colors.black : const Color(0xFF0E3A4C)).withValues(
      alpha: dark ? .45 : .30,
    ),
    cardShadows: [
      BoxShadow(
        color: (dark ? Colors.black : const Color(0xFF0B3346)).withValues(
          alpha: dark ? .38 : .16,
        ),
        blurRadius: 4,
        offset: const Offset(0, 1),
      ),
      BoxShadow(
        color: (dark ? Colors.black : const Color(0xFF0E4A60)).withValues(
          alpha: dark ? .40 : .18,
        ),
        blurRadius: dark ? 18 : 16,
        offset: Offset(0, dark ? 9 : 8),
      ),
    ],
    cardShadowsHover: [
      BoxShadow(
        color: (dark ? Colors.black : const Color(0xFF0B3346)).withValues(
          alpha: dark ? .38 : .16,
        ),
        blurRadius: 5,
        offset: const Offset(0, 1),
      ),
      BoxShadow(
        color: (dark ? Colors.black : const Color(0xFF0E4A60)).withValues(
          alpha: dark ? .44 : .22,
        ),
        blurRadius: dark ? 24 : 22,
        offset: Offset(0, dark ? 12 : 11),
      ),
    ],
    cardShadowSelected: [
      BoxShadow(
        color: primary.withValues(alpha: dark ? .26 : .28),
        blurRadius: 16,
        offset: const Offset(0, 3),
      ),
      BoxShadow(
        color: (dark ? Colors.black : const Color(0xFF0B3346)).withValues(
          alpha: dark ? .40 : .18,
        ),
        blurRadius: 4,
        offset: const Offset(0, 1),
      ),
    ],
    // 折射带刻意做得很透（照片在牌顶 12px 内透出来），牌身再迅速收拢，
    // 兼顾「玻璃」与文字稳定；牌面不用纯白，偏冷才像玻璃。
    // 溶解带顶端刻意接近全透（5%/10%）：只要顶端有一点可辨的色差，视线就会
    // 把它读成一条分界线；这里让照片先「还在」，再在 20px 内被玻璃收走。
    plaqueTop: dark
        ? const Color(0xFF061820).withValues(alpha: .10)
        : Colors.white.withValues(alpha: .05),
    plaqueBody: dark
        ? const Color(0xFF10303D).withValues(alpha: .84)
        : const Color(0xFFF7FCFE).withValues(alpha: .76),
    plaqueBottom: dark
        ? const Color(0xFF0B2431).withValues(alpha: .90)
        : const Color(0xFFE6F3F9).withValues(alpha: .84),
    plaqueLip: dark
        ? const Color(0xFFA9DCEA).withValues(alpha: .26)
        : Colors.white.withValues(alpha: .60),
    plaqueShadow: (dark ? Colors.black : const Color(0xFF06232F)).withValues(
      alpha: dark ? .40 : .22,
    ),
    plaqueTitle: dark ? const Color(0xFFE6F2F7) : const Color(0xFF0D2029),
    // 次级文字按「最坏合成」反推：牌面 76% 压在最暗封面上会掉成中灰，
    // 这时次级文字必须再压深 3 个色阶才够 4.6:1 —— 通透度优先，靠调字色兜底。
    plaqueMuted: dark ? const Color(0xFFAFC4CF) : const Color(0xFF35505E),
    searchWellFill: dark
        ? const Color(0xFF041018).withValues(alpha: .62)
        : const Color(0xFF5E8496).withValues(alpha: .26),
    searchWellFillBottom: dark
        ? const Color(0xFF14394A).withValues(alpha: .38)
        : Colors.white.withValues(alpha: .42),
    searchWellLip: dark
        ? const Color(0xFF7FD4E6).withValues(alpha: .28)
        : Colors.white.withValues(alpha: .92),
    // 井口上壁的阴影必须够重，凹陷才立得起来；浅色下取 34%。
    searchWellInnerShadow: (dark ? Colors.black : const Color(0xFF06232F))
        .withValues(alpha: dark ? .46 : .34),
    searchHint: dark ? const Color(0xFF8AA5B3) : const Color(0xFF3E5A67),
    searchIcon: dark ? const Color(0xFF6ED3E6) : const Color(0xFF0A6C8C),
    chipIdleFill: dark
        ? const Color(0xFF0D2836).withValues(alpha: .55)
        : Colors.white.withValues(alpha: .40),
    chipIdleBorder: dark
        ? const Color(0xFF4E7E92).withValues(alpha: .40)
        : Colors.white.withValues(alpha: .70),
    chipIdleText: dark ? const Color(0xFFA8C2CE) : const Color(0xFF33505E),
    chipSelectedFill: (dark ? const Color(0xFF62C9DE) : primary).withValues(
      alpha: dark ? .16 : .16,
    ),
    chipSelectedBorder: (dark ? const Color(0xFF62C9DE) : primary).withValues(
      alpha: dark ? .50 : .55,
    ),
    chipSelectedText: dark ? const Color(0xFFB7E7F2) : const Color(0xFF0A4E66),
    chipShadow: (dark ? Colors.black : const Color(0xFF0B3346)).withValues(
      alpha: dark ? .30 : .14,
    ),
    barFill: dark
        ? const Color(0xFF071923).withValues(alpha: .62)
        : Colors.white.withValues(alpha: .34),
    barTopEdge: dark
        ? const Color(0xFF9FD6E0).withValues(alpha: .22)
        : Colors.white.withValues(alpha: .55),
    barIndicatorFill: primary.withValues(alpha: dark ? .16 : .14),
    barIndicatorBorder: primary.withValues(alpha: dark ? .42 : .40),
  );
}

class _DeepTokens extends ThemeExtension<_DeepTokens> {
  const _DeepTokens({
    required this.cardFill,
    required this.cardFillCool,
    required this.cardHoverFill,
    required this.cardSelectedTint,
    required this.cardSheen,
    required this.cardRim,
    required this.cardRimHover,
    required this.cardRimSelected,
    required this.cardRimFade,
    required this.cardWaterLine,
    required this.cardShadows,
    required this.cardShadowsHover,
    required this.cardShadowSelected,
    required this.plaqueTop,
    required this.plaqueBody,
    required this.plaqueBottom,
    required this.plaqueLip,
    required this.plaqueShadow,
    required this.plaqueTitle,
    required this.plaqueMuted,
    required this.searchWellFill,
    required this.searchWellFillBottom,
    required this.searchWellLip,
    required this.searchWellInnerShadow,
    required this.searchHint,
    required this.searchIcon,
    required this.chipIdleFill,
    required this.chipIdleBorder,
    required this.chipIdleText,
    required this.chipSelectedFill,
    required this.chipSelectedBorder,
    required this.chipSelectedText,
    required this.chipShadow,
    required this.barFill,
    required this.barTopEdge,
    required this.barIndicatorFill,
    required this.barIndicatorBorder,
  });

  // ── 书卡：薄玻璃罩 ──────────────────────────────────────────
  /// 玻璃底色（封面加载前 / 文字区透出的底）。
  final Color cardFill;

  /// 底部偏冷的玻璃色：竖向渐变的下端，表达玻璃厚度带来的吸色。
  final Color cardFillCool;
  final Color cardHoverFill;
  final Color cardSelectedTint;

  /// 顶部窄受光（约 14px 内收敛），是「玻璃罩在封面之上」的唯一提示，
  /// 刻意不压暗封面本体。
  final Color cardSheen;

  /// 受光棱：左上接近白，沿对角线衰减到 [cardRimFade]。
  final Color cardRim;
  final Color cardRimHover;
  final Color cardRimSelected;
  final Color cardRimFade;

  /// 下缘水线：底部积出的暗边。
  final Color cardWaterLine;

  final List<BoxShadow> cardShadows;
  final List<BoxShadow> cardShadowsHover;
  final List<BoxShadow> cardShadowSelected;

  // ── 书卡信息牌：厚玻璃牌，压在封面下缘 ──────────────────────
  /// 顶缘半透明（透出封面，形成折射感的过渡带）。
  final Color plaqueTop;
  final Color plaqueBody;
  final Color plaqueBottom;

  /// 顶缘 1px 受光唇。
  final Color plaqueLip;

  /// 向上投在封面上的柔影——信息牌是「压」在照片上的一层。
  final Color plaqueShadow;
  final Color plaqueTitle;
  final Color plaqueMuted;

  // ── 搜索：内凹水井 ──────────────────────────────────────────
  /// 上暗下亮的反向渐变：凹陷受光更少。
  final Color searchWellFill;
  final Color searchWellFillBottom;
  final Color searchWellLip;
  final Color searchWellInnerShadow;
  final Color searchHint;
  final Color searchIcon;

  // ── 筛选：薄玻璃药丸 ────────────────────────────────────────
  final Color chipIdleFill;
  final Color chipIdleBorder;
  final Color chipIdleText;
  final Color chipSelectedFill;
  final Color chipSelectedBorder;
  final Color chipSelectedText;
  final Color chipShadow;

  // ── 导航：半透明玻璃柱 ──────────────────────────────────────
  final Color barFill;
  final Color barTopEdge;
  final Color barIndicatorFill;
  final Color barIndicatorBorder;

  @override
  _DeepTokens copyWith({
    Color? cardFill,
    Color? cardFillCool,
    Color? cardHoverFill,
    Color? cardSelectedTint,
    Color? cardSheen,
    Color? cardRim,
    Color? cardRimHover,
    Color? cardRimSelected,
    Color? cardRimFade,
    Color? cardWaterLine,
    List<BoxShadow>? cardShadows,
    List<BoxShadow>? cardShadowsHover,
    List<BoxShadow>? cardShadowSelected,
    Color? plaqueTop,
    Color? plaqueBody,
    Color? plaqueBottom,
    Color? plaqueLip,
    Color? plaqueShadow,
    Color? plaqueTitle,
    Color? plaqueMuted,
    Color? searchWellFill,
    Color? searchWellFillBottom,
    Color? searchWellLip,
    Color? searchWellInnerShadow,
    Color? searchHint,
    Color? searchIcon,
    Color? chipIdleFill,
    Color? chipIdleBorder,
    Color? chipIdleText,
    Color? chipSelectedFill,
    Color? chipSelectedBorder,
    Color? chipSelectedText,
    Color? chipShadow,
    Color? barFill,
    Color? barTopEdge,
    Color? barIndicatorFill,
    Color? barIndicatorBorder,
  }) {
    return _DeepTokens(
      cardFill: cardFill ?? this.cardFill,
      cardFillCool: cardFillCool ?? this.cardFillCool,
      cardHoverFill: cardHoverFill ?? this.cardHoverFill,
      cardSelectedTint: cardSelectedTint ?? this.cardSelectedTint,
      cardSheen: cardSheen ?? this.cardSheen,
      cardRim: cardRim ?? this.cardRim,
      cardRimHover: cardRimHover ?? this.cardRimHover,
      cardRimSelected: cardRimSelected ?? this.cardRimSelected,
      cardRimFade: cardRimFade ?? this.cardRimFade,
      cardWaterLine: cardWaterLine ?? this.cardWaterLine,
      cardShadows: cardShadows ?? this.cardShadows,
      cardShadowsHover: cardShadowsHover ?? this.cardShadowsHover,
      cardShadowSelected: cardShadowSelected ?? this.cardShadowSelected,
      plaqueTop: plaqueTop ?? this.plaqueTop,
      plaqueBody: plaqueBody ?? this.plaqueBody,
      plaqueBottom: plaqueBottom ?? this.plaqueBottom,
      plaqueLip: plaqueLip ?? this.plaqueLip,
      plaqueShadow: plaqueShadow ?? this.plaqueShadow,
      plaqueTitle: plaqueTitle ?? this.plaqueTitle,
      plaqueMuted: plaqueMuted ?? this.plaqueMuted,
      searchWellFill: searchWellFill ?? this.searchWellFill,
      searchWellFillBottom: searchWellFillBottom ?? this.searchWellFillBottom,
      searchWellLip: searchWellLip ?? this.searchWellLip,
      searchWellInnerShadow:
          searchWellInnerShadow ?? this.searchWellInnerShadow,
      searchHint: searchHint ?? this.searchHint,
      searchIcon: searchIcon ?? this.searchIcon,
      chipIdleFill: chipIdleFill ?? this.chipIdleFill,
      chipIdleBorder: chipIdleBorder ?? this.chipIdleBorder,
      chipIdleText: chipIdleText ?? this.chipIdleText,
      chipSelectedFill: chipSelectedFill ?? this.chipSelectedFill,
      chipSelectedBorder: chipSelectedBorder ?? this.chipSelectedBorder,
      chipSelectedText: chipSelectedText ?? this.chipSelectedText,
      chipShadow: chipShadow ?? this.chipShadow,
      barFill: barFill ?? this.barFill,
      barTopEdge: barTopEdge ?? this.barTopEdge,
      barIndicatorFill: barIndicatorFill ?? this.barIndicatorFill,
      barIndicatorBorder: barIndicatorBorder ?? this.barIndicatorBorder,
    );
  }

  @override
  _DeepTokens lerp(covariant _DeepTokens? other, double t) {
    if (other == null) return this;
    Color cl(Color a, Color b) => Color.lerp(a, b, t)!;
    return _DeepTokens(
      cardFill: cl(cardFill, other.cardFill),
      cardFillCool: cl(cardFillCool, other.cardFillCool),
      cardHoverFill: cl(cardHoverFill, other.cardHoverFill),
      cardSelectedTint: cl(cardSelectedTint, other.cardSelectedTint),
      cardSheen: cl(cardSheen, other.cardSheen),
      cardRim: cl(cardRim, other.cardRim),
      cardRimHover: cl(cardRimHover, other.cardRimHover),
      cardRimSelected: cl(cardRimSelected, other.cardRimSelected),
      cardRimFade: cl(cardRimFade, other.cardRimFade),
      cardWaterLine: cl(cardWaterLine, other.cardWaterLine),
      cardShadows: t < 0.5 ? cardShadows : other.cardShadows,
      cardShadowsHover: t < 0.5 ? cardShadowsHover : other.cardShadowsHover,
      cardShadowSelected: t < 0.5
          ? cardShadowSelected
          : other.cardShadowSelected,
      plaqueTop: cl(plaqueTop, other.plaqueTop),
      plaqueBody: cl(plaqueBody, other.plaqueBody),
      plaqueBottom: cl(plaqueBottom, other.plaqueBottom),
      plaqueLip: cl(plaqueLip, other.plaqueLip),
      plaqueShadow: cl(plaqueShadow, other.plaqueShadow),
      plaqueTitle: cl(plaqueTitle, other.plaqueTitle),
      plaqueMuted: cl(plaqueMuted, other.plaqueMuted),
      searchWellFill: cl(searchWellFill, other.searchWellFill),
      searchWellFillBottom: cl(
        searchWellFillBottom,
        other.searchWellFillBottom,
      ),
      searchWellLip: cl(searchWellLip, other.searchWellLip),
      searchWellInnerShadow: cl(
        searchWellInnerShadow,
        other.searchWellInnerShadow,
      ),
      searchHint: cl(searchHint, other.searchHint),
      searchIcon: cl(searchIcon, other.searchIcon),
      chipIdleFill: cl(chipIdleFill, other.chipIdleFill),
      chipIdleBorder: cl(chipIdleBorder, other.chipIdleBorder),
      chipIdleText: cl(chipIdleText, other.chipIdleText),
      chipSelectedFill: cl(chipSelectedFill, other.chipSelectedFill),
      chipSelectedBorder: cl(chipSelectedBorder, other.chipSelectedBorder),
      chipSelectedText: cl(chipSelectedText, other.chipSelectedText),
      chipShadow: cl(chipShadow, other.chipShadow),
      barFill: cl(barFill, other.barFill),
      barTopEdge: cl(barTopEdge, other.barTopEdge),
      barIndicatorFill: cl(barIndicatorFill, other.barIndicatorFill),
      barIndicatorBorder: cl(barIndicatorBorder, other.barIndicatorBorder),
    );
  }
}

/// Liquid 静态水光背景（「水线」）。
///
/// 设计意图：玻璃是「有东西可透」才成立的材质，所以背景必须先给出可被感知的
/// 空间结构——上部环境光、可辨识的水面雾带、斜向折光条、右下冷色光池、
/// 下缘深水层与四角轻微压暗。书卡与工具栏的透光关系全部建立在这层结构上。
///
/// 全部为一次性静态绘制：无 BackdropFilter、无动画、无位图资源。
/// 六个图层按固定顺序叠加，浅色/深色各自一套完整参数。
class _DeepBackdropPainter extends CustomPainter {
  const _DeepBackdropPainter(this.brightness);

  final Brightness brightness;

  @override
  void paint(Canvas canvas, Size size) {
    final dark = brightness == Brightness.dark;
    final w = size.width;
    final h = size.height;

    // ① 竖向亮度架构：整窗约 30%（浅）/ 20%（深）的明度落差，
    //    保证不同行的书卡叠在不同亮度上——这是透光可被看见的前提。
    final base = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        // 顶部略收、约 1/4 处最亮（水面所在），再向底部深水递减：
        // 峰值不在窗口最上缘，才有「水下抬头看见水面」的读法。
        stops: const [0, .24, .60, 1],
        colors: dark
            ? const [
                Color(0xFF071820),
                Color(0xFF123444),
                Color(0xFF0A2230),
                Color(0xFF030B11),
              ]
            : const [
                Color(0xFFE1EEF4),
                Color(0xFFEDF7FB),
                Color(0xFFCFE4EE),
                Color(0xFFA2C4D4),
              ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, base);

    /// 柔和光斑：径向渐变，边缘自然归零，没有硬边。
    void glow(
      double cx,
      double cy,
      double rx,
      double ry,
      Color color, {
      double angle = 0,
    }) {
      canvas.save();
      canvas.translate(cx * w, cy * h);
      if (angle != 0) canvas.rotate(angle);
      canvas.scale(1, ry / rx);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
          stops: const [0, 1],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: rx * w));
      canvas.drawCircle(Offset.zero, rx * w, paint);
      canvas.restore();
    }

    // ② 上部环境光（天光）：左上大片冷白，是场景的唯一主光源。
    glow(.16, -.10, .74, .52, Colors.white.withValues(alpha: dark ? .05 : .52));

    // ③ 水面雾带：横贯标题行与筛选行，两条不同厚度，
    //    让工具栏区域的玻璃有明确的「水面」可依。
    glow(
      .48,
      .235,
      1.06,
      .050,
      Colors.white.withValues(alpha: dark ? .055 : .22),
    );
    glow(
      .58,
      .285,
      1.02,
      .028,
      (dark ? const Color(0xFF62C9DE) : Colors.white).withValues(
        alpha: dark ? .070 : .12,
      ),
    );

    // ④ 斜向折光条：两条平行软光带穿过书卡区，使卡与卡之间的缝隙
    //    呈现方向性的亮度起伏（水下折光的静态近似）。
    glow(
      .40,
      .42,
      .52,
      .085,
      Colors.white.withValues(alpha: dark ? .048 : .13),
      angle: -.34,
    );
    glow(
      .72,
      .64,
      .46,
      .062,
      (dark ? const Color(0xFF8FE0EE) : Colors.white).withValues(
        alpha: dark ? .055 : .09,
      ),
      angle: -.34,
    );

    // ⑤ 冷色光池与深水层：右下角的池底反光 + 下缘深水，
    //    让「水」有底，卡片于是浮在它上面而不是贴在纸面上。
    glow(
      .92,
      .88,
      .58,
      .40,
      (dark ? const Color(0xFF0F4E60) : const Color(0xFF2F7E9B)).withValues(
        alpha: dark ? .34 : .20,
      ),
    );
    final depth = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          (dark ? Colors.black : const Color(0xFF3E7C93)).withValues(alpha: 0),
          (dark ? Colors.black : const Color(0xFF3E7C93)).withValues(
            alpha: dark ? .22 : .13,
          ),
        ],
      ).createShader(Rect.fromLTWH(0, h * .74, w, h * .26));
    canvas.drawRect(Rect.fromLTWH(0, h * .74, w, h * .26), depth);

    // ⑥ 四角压暗：收束视线，增强「光在中间、水在四周」的容积感。
    final vignette = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -.12),
        radius: 1.02,
        colors: [
          Colors.transparent,
          Colors.transparent,
          (dark ? Colors.black : const Color(0xFF143C4E)).withValues(
            alpha: dark ? .30 : .085,
          ),
        ],
        stops: const [0, .62, 1],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, vignette);

    // ⑦ 水面亮线：只在窗口上缘，一条极淡的、随宽度变化的横向反光，
    //    暗示「头上有水面」。用三次叠加做出非均匀的强弱节奏，不像分隔线。
    final surfaceY = h * .012;
    for (final (cx, halfW, alpha) in [
      (.22, .20, dark ? .10 : .50),
      (.54, .17, dark ? .06 : .30),
      (.80, .13, dark ? .04 : .18),
    ]) {
      canvas.drawRect(
        Rect.fromLTWH((cx - halfW) * w, surfaceY, halfW * 2 * w, .9),
        Paint()
          ..shader =
              LinearGradient(
                colors: [
                  Colors.white.withValues(alpha: 0),
                  Colors.white.withValues(alpha: alpha),
                  Colors.white.withValues(alpha: 0),
                ],
              ).createShader(
                Rect.fromLTWH((cx - halfW) * w, surfaceY, halfW * 2 * w, .9),
              ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DeepBackdropPainter old) =>
      old.brightness != brightness;
}

/// 玻璃棱边绘制：一条「受光棱」+ 一条「下缘水线」。
///
/// 真实玻璃的边框不是等值描边——光从左上方来，围合一圈的棱边在不同位置
/// 亮度完全不同：左上最亮、右侧渐暗、底部积着一道深色水线。这里用**沿边的
/// 渐变色描边**实现：受光棱取左上→右下的对角渐变，水线取上→下的竖向渐变。
/// 两者叠加后，同一个圆角矩形在四个方向呈现四种明暗，这是平面描边做不到的。
///
/// 全部为静态绘制，不使用任何模糊滤镜，也不影响其下内容的清晰度。
class _DeepGlassRimPainter extends CustomPainter {
  const _DeepGlassRimPainter({
    required this.radius,
    required this.lightEdge,
    required this.lightEdgeFade,
    required this.waterLine,
    this.lightWidth = 1.3,
    this.waterWidth = 1.2,
  });

  /// 外轮廓圆角，必须与承载它的裁剪圆角一致。
  final BorderRadius radius;

  /// 受光棱起止色：左上接近白，右下只剩极低透明度。
  final Color lightEdge;
  final Color lightEdgeFade;

  /// 下缘水线色（自 55% 高度起渐显）。
  final Color waterLine;

  final double lightWidth;
  final double waterWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = Path()..addRRect(radius.toRRect(rect));

    // 受光棱：光源在左上，沿对角线衰减。
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = lightWidth
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [lightEdge, lightEdgeFade],
          stops: const [0, 1],
        ).createShader(rect),
    );

    // 下缘水线：上→下渐显，让底部自然「积」出一道暗边。
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = waterWidth
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            waterLine.withValues(alpha: 0),
            waterLine.withValues(alpha: 0),
            waterLine,
          ],
          stops: const [0, .55, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _DeepGlassRimPainter old) =>
      old.radius != radius ||
      old.lightEdge != lightEdge ||
      old.lightEdgeFade != lightEdgeFade ||
      old.waterLine != waterLine ||
      old.lightWidth != lightWidth ||
      old.waterWidth != waterWidth;
}

/// 水井井口：与玻璃棱边**刚好相反**的描边。
///
/// 凸起面的棱边是「上亮下暗」；凹陷面反过来——上缘落在自己投下的阴影里（暗），
/// 下缘则被光斜射到（亮）。同一个圆角矩形只把这两条渐变的极性倒转，就能让
/// 眼睛判定它是「凹进去的水面」而不是「凸起来的药丸」。这是唯一可信的线索，
/// 比加深填充色有效得多。
class _DeepWellRimPainter extends CustomPainter {
  const _DeepWellRimPainter({
    required this.radius,
    required this.shadeEdge,
    required this.lightEdge,
    this.width = 1.2,
  });

  final BorderRadius radius;

  /// 上缘阴影色。
  final Color shadeEdge;

  /// 下缘受光色。
  final Color lightEdge;

  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = Path()..addRRect(radius.toRRect(rect));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, .30, .70, 1],
          colors: [
            shadeEdge,
            shadeEdge.withValues(alpha: 0),
            lightEdge.withValues(alpha: 0),
            lightEdge,
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _DeepWellRimPainter old) =>
      old.radius != radius ||
      old.shadeEdge != shadeEdge ||
      old.lightEdge != lightEdge ||
      old.width != width;
}

/// 书卡玻璃壳：玻璃面（下）+ 内容 + 顶部窄受光 + 棱边（上）。
///
/// 结构上刻意把「材质」与「内容」分开：内容（封面、书名、信息牌）由
/// [child] 提供并保持完全清晰，材质只负责透光、受光与厚度。
class _DeepGlassSurface extends StatelessWidget {
  const _DeepGlassSurface({
    super.key,
    required this.child,
    required this.radius,
    required this.tokens,
    this.fill,
    this.hovered = false,
    this.selected = false,
  });

  final Widget child;
  final BorderRadius radius;
  final _DeepTokens tokens;

  /// 玻璃底色；为空时取令牌默认值。封面加载前与无封面时才可见。
  final Color? fill;
  final bool hovered;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final base = fill ?? (hovered ? tokens.cardHoverFill : tokens.cardFill);
    return Stack(
      children: [
        // 玻璃面：竖向渐变让底部偏冷（光程更长、吸收更多暖光），
        // 这是「厚度」最便宜也最有效的表达。
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, .58, 1],
                colors: [
                  base,
                  base,
                  Color.lerp(base, tokens.cardFillCool, .62)!,
                ],
              ),
            ),
          ),
        ),
        Positioned.fill(child: child),
        // 选中：主题色薄洗色，只标记状态，不遮封面细节。
        if (selected)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  color: tokens.cardSelectedTint,
                ),
              ),
            ),
          ),
        // 顶部窄受光：只有 14px，向上收敛，不压暗封面本体。
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 14,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(radius.topLeft.y),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    hovered
                        ? tokens.cardSheen.withValues(
                            alpha: (tokens.cardSheen.a * 1.4).clamp(0, 1),
                          )
                        : tokens.cardSheen,
                    tokens.cardSheen.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
        // 棱边最后画，压在封面之上——一圈「玻璃厚度」。
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _DeepGlassRimPainter(
                radius: radius,
                lightEdge: selected
                    ? tokens.cardRimSelected
                    : (hovered ? tokens.cardRimHover : tokens.cardRim),
                lightEdgeFade: tokens.cardRimFade,
                waterLine: tokens.cardWaterLine,
              ),
            ),
          ),
        ),
        if (selected)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(
                    color: Theme.of(context).colorScheme.primary,
                    width: 2,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 只管理卡片的视觉状态，点击、右键、多选仍由书架原有回调处理。
/// Liquid 外观下把内容交给 [_DeepGlassSurface] 渲染玻璃材质；其他外观保持原平面。
class _DeepBookCardSurface extends StatefulWidget {
  const _DeepBookCardSurface({
    super.key,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
    required this.onSecondaryTap,
    required this.child,
  });
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onSecondaryTap;
  final Widget child;

  @override
  State<_DeepBookCardSurface> createState() => _DeepBookCardSurfaceState();
}

class _DeepBookCardSurfaceState extends State<_DeepBookCardSurface> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final _DeepTokens? liquid = _deepTokens(
      theme.brightness == Brightness.dark,
    );
    if (liquid == null) {
      return _buildFlat(theme);
    }
    return _buildGlass(theme, liquid);
  }

  /// 静水书房 B 等不透明平面外观，与 Liquid 引入前逐像素一致。
  Widget _buildFlat(ThemeData theme) {
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(_deepLayout(context).bookCardRadius);
    return Semantics(
      selected: widget.selected,
      child: Padding(
        padding: theme.cardTheme.margin ?? const EdgeInsets.all(4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              if (_focused) ...[
                BoxShadow(color: colors.primary, spreadRadius: 4),
                BoxShadow(
                  color: theme.scaffoldBackgroundColor,
                  spreadRadius: 2,
                ),
              ] else if (_hovered)
                BoxShadow(
                  color: Colors.black.withValues(alpha: .08),
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                ),
            ],
          ),
          child: Material(
            color: widget.selected
                ? colors.secondaryContainer
                : _hovered
                // ThemeData.hoverColor 已是 M3 半透明状态层；平面卡整卡
                // 悬停仍需不透明填充，故用 AppTheme 的显式常量。
                ? theme.brightness == Brightness.dark
                      ? AppTheme.flatCardHoverDark
                      : AppTheme.flatCardHoverLight
                : colors.surface,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              onLongPress: widget.onLongPress,
              onSecondaryTap: widget.onSecondaryTap,
              onHover: (value) => setState(() => _hovered = value),
              onFocusChange: (value) => setState(() => _focused = value),
              borderRadius: radius,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(
                    color: widget.selected
                        ? colors.primary
                        : colors.outlineVariant,
                    width: widget.selected ? 2 : 1,
                  ),
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Liquid 玻璃卡：阴影（接触影 + 冷色投影）→ 玻璃壳（受光棱、顶部窄受光、
  /// 下缘水线）→ 内容。悬停只抬阴影与受光强度，不缩放、不位移，
  /// 避免网格跳行；封面与文字由 child 提供，材质层不压暗、不模糊它们。
  Widget _buildGlass(ThemeData theme, _DeepTokens liquid) {
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(_deepLayout(context).bookCardRadius);
    return Semantics(
      selected: widget.selected,
      child: Padding(
        padding: theme.cardTheme.margin ?? const EdgeInsets.all(4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              if (_focused) ...[
                BoxShadow(color: colors.primary, spreadRadius: 4),
                BoxShadow(
                  color: theme.scaffoldBackgroundColor,
                  spreadRadius: 2,
                ),
              ] else if (widget.selected)
                ...liquid.cardShadowSelected
              else if (_hovered)
                ...liquid.cardShadowsHover
              else
                ...liquid.cardShadows,
            ],
          ),
          child: Material(
            // 玻璃面由 _DeepGlassSurface 绘制，Material 只提供水波与裁剪。
            color: Colors.transparent,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              onLongPress: widget.onLongPress,
              onSecondaryTap: widget.onSecondaryTap,
              onHover: (value) => setState(() => _hovered = value),
              onFocusChange: (value) => setState(() => _focused = value),
              borderRadius: radius,
              // 悬停反馈由玻璃受光与阴影承担，避免默认不透明墨水盖住玻璃面。
              overlayColor: const WidgetStatePropertyAll(Colors.transparent),
              child: _DeepGlassSurface(
                radius: radius,
                tokens: liquid,
                hovered: _hovered,
                selected: widget.selected,
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 书架网格里的单本书卡。
///
/// 材质与结构分离：外层的玻璃壳由 [_DeepBookCardSurface] 提供，这里只排内容。
/// Liquid 外观下内容结构与平面外观**不同**——这是本设计的核心：
///
/// - 平面（静水书房 B）：封面在上、信息区在下，两个上下相接的区块。
/// - Liquid：封面是一张**内缩的清晰照片**，书名信息是一块**厚玻璃牌**，
///   压在照片下缘、透出照片颜色。整卡因此是一个有厚度的物体，而不是
///   「图片 + 一块灰色底板」。
///
/// 两条路径共用 [cover] 与同一套字号/徽标，保证信息密度不变。
class _DeepShelfBookCard extends StatelessWidget {
  const _DeepShelfBookCard({
    super.key,
    required this.book,
    required this.cover,
    required this.selected,
    required this.showSelectionMark,
    required this.isOnline,
    required this.isManga,
    required this.onTap,
    required this.onLongPress,
    required this.onSecondaryTap,
  });

  final Book book;

  /// 封面内容（含加载/失败占位），由调用方按数据源构建，这里只负责裁剪与框边。
  final Widget cover;
  final bool selected;
  final bool showSelectionMark;
  final bool isOnline;
  final bool isManga;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onSecondaryTap;

  static const double _photoInset = 4;
  static const double _photoRadius = 10;

  @override
  Widget build(BuildContext context) {
    final _DeepTokens? liquid = _deepTokens(
      Theme.of(context).brightness == Brightness.dark,
    );
    return _DeepBookCardSurface(
      selected: selected,
      onTap: onTap,
      onLongPress: onLongPress,
      onSecondaryTap: onSecondaryTap,
      child: liquid == null ? _flat(context) : _glass(context, liquid),
    );
  }

  // ── 平面外观：与 Liquid 引入前的结构逐项一致 ──────────────────

  Widget _flat(BuildContext context) {
    final layout = _deepLayout(context);
    final colors = Theme.of(context).colorScheme;
    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(layout.bookCardRadius),
                ),
                child: cover,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(6),
              child: _info(
                context,
                titleColor: null,
                mutedColor: colors.onSurfaceVariant,
                statusColor: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
        ..._overlays(context),
      ],
    );
  }

  // ── Liquid：内缩照片 + 压在照片上的玻璃信息牌 ────────────────

  Widget _glass(BuildContext context, _DeepTokens liquid) {
    final layout = _deepLayout(context);
    return Stack(
      children: [
        // 照片：上/左/右内缩 4px，底部一直延伸到卡片下缘——
        // 信息牌是半透明的，必须让照片仍在它下面延伸，折射带才有东西可透。
        Positioned(
          top: _photoInset,
          left: _photoInset,
          right: _photoInset,
          bottom: 0,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(_photoRadius),
              bottom: Radius.circular(_photoRadius),
            ),
            child: cover,
          ),
        ),
        // 信息玻璃牌：左右与照片同宽内缩 4px —— 牌子的圆角必须落在照片上，
        // 一旦比照片宽，圆角就撞在卡自身的玻璃底上（两者同色调）而消失，
        // 整块牌立刻退化成一条横贯的「灰条」。底边贴齐卡底，由裁剪切出圆角。
        Positioned(
          left: _photoInset,
          right: _photoInset,
          bottom: 0,
          child: _plaque(context, liquid, layout),
        ),
        ..._overlays(context),
      ],
    );
  }

  /// 厚玻璃牌：顶部 20px「溶解带」（照片在这里由 100% 清晰渐变为玻璃，
  /// 所以看不到一条分界线）+ 主体 + 向上投在照片上的柔影。
  ///
  /// 牌的顶缘刻意**不画**高光/描边线：只要有一条 1px 直线，视线就会把它
  /// 认成「封面结束、底板开始」；玻璃之间的过渡应该是厚度变化，不是线。
  Widget _plaque(
    BuildContext context,
    _DeepTokens liquid,
    AppLayoutTokens layout,
  ) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
        boxShadow: [
          BoxShadow(
            color: liquid.plaqueShadow,
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
        child: Stack(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, .55, 1],
                  colors: [
                    liquid.plaqueBody,
                    liquid.plaqueBody,
                    liquid.plaqueBottom,
                  ],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 溶解带：照片在此渐隐进玻璃，替代生硬的横向分界。
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0, .62, 1],
                        colors: [
                          liquid.plaqueTop,
                          Color.lerp(liquid.plaqueTop, liquid.plaqueBody, .55)!,
                          liquid.plaqueBody,
                        ],
                      ),
                    ),
                    child: const SizedBox(height: 20),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 1, 8, 7),
                    child: _info(
                      context,
                      titleColor: liquid.plaqueTitle,
                      mutedColor: liquid.plaqueMuted,
                      statusColor: liquid.plaqueMuted,
                    ),
                  ),
                ],
              ),
            ),
            // 左侧棱边受光：唯一的竖直高光，说明这块牌有厚度、光源在左上。
            Positioned(
              top: 0,
              bottom: 0,
              left: 0,
              width: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, .55],
                    colors: [
                      liquid.plaqueLip,
                      liquid.plaqueLip.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── 共用部分 ──────────────────────────────────────────────

  Widget _info(
    BuildContext context, {
    required Color? titleColor,
    required Color mutedColor,
    required Color statusColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Tooltip(
          message: book.name,
          triggerMode: TooltipTriggerMode.manual,
          child: Text(
            book.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              height: 1.16,
              color: titleColor,
            ),
          ),
        ),
        if (book.author.isNotEmpty)
          Text(
            book.author,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: mutedColor, fontSize: 10.5, height: 1.3),
          ),
        _statusLine(statusColor, 10),
      ],
    );
  }

  Widget _statusLine(Color color, double size) {
    final text = _statusLine2();
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 1),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: size, color: color, height: 1.25),
      ),
    );
  }

  String? _statusLine2() {
    if (isOnline) {
      final latest = book.latestChapterTitle;
      return (latest != null && latest.isNotEmpty) ? latest : null;
    }
    if (book.totalChapterNum > 0) {
      final progress = (book.durChapterIndex / book.totalChapterNum * 100)
          .round();
      return '已读 $progress%';
    }
    return null;
  }

  List<Widget> _overlays(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final layout = _deepLayout(context);
    return [
      if (isOnline && !showSelectionMark)
        Positioned(
          top: 4,
          right: 4,
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: colors.inverseSurface.withValues(alpha: 0.84),
              borderRadius: BorderRadius.circular(layout.controlRadius),
            ),
            child: Icon(
              AppIcons.onlineBook,
              size: 14,
              color: colors.onInverseSurface,
            ),
          ),
        ),
      if (isManga && !showSelectionMark)
        Positioned(
          top: 4,
          right: isOnline ? 28 : 4,
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: colors.tertiaryContainer.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(layout.controlRadius),
            ),
            child: Icon(
              AppIcons.imageBook,
              size: 14,
              color: colors.onTertiaryContainer,
            ),
          ),
        ),
      if (showSelectionMark)
        Positioned(
          top: 4,
          right: 4,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surface,
              shape: BoxShape.circle,
            ),
            child: Icon(
              selected ? AppIcons.selected : AppIcons.unselected,
              size: 22,
              color: selected ? colors.primary : colors.onSurfaceVariant,
            ),
          ),
        ),
    ];
  }
}

/// 书架搜索框。
///
/// Liquid 外观下它不是「一个填了色的输入框」，而是一口**水井**：
/// - 反向竖向渐变（上暗下亮）：凹陷面接收到的光比周围少；
/// - 井口顶内影 + 井底受光的 1px 内唇；
/// - 井口外沿一道 1px 高光——凹陷感有一半来自这条外沿；
/// - 全圆胶囊，与筛选药丸同族。
///
/// 其他外观保持原 Material 输入框，尺寸与位置不变。
class _DeepSearchWell extends StatelessWidget {
  const _DeepSearchWell({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final layout = _deepLayout(context);
    final theme = Theme.of(context);
    final _DeepTokens? liquid = _deepTokens(
      theme.brightness == Brightness.dark,
    );
    final padding = EdgeInsets.symmetric(
      horizontal: layout.pagePadding,
      vertical: 8,
    );
    if (liquid == null) {
      return Padding(
        padding: padding,
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          decoration: InputDecoration(
            hintText: '搜索书架...',
            prefixIcon: const Icon(AppIcons.search),
            suffixIcon: _suffixIcon(),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(layout.controlRadius),
            ),
          ),
          onChanged: onChanged,
        ),
      );
    }

    final focused = focusNode.hasFocus;
    final pill = BorderRadius.circular(24);
    return Padding(
      padding: padding,
      child: DecoratedBox(
        // 外沿高光：井底外沿被光打到的一道亮边（在洞的**下方**，不是上方）。
        decoration: BoxDecoration(
          borderRadius: pill,
          boxShadow: [
            BoxShadow(
              color: liquid.searchWellLip.withValues(alpha: .72),
              blurRadius: 2,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: pill,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, .62, 1],
                  colors: [
                    liquid.searchWellFill,
                    Color.lerp(
                      liquid.searchWellFill,
                      liquid.searchWellFillBottom,
                      .55,
                    )!,
                    liquid.searchWellFillBottom,
                  ],
                ),
              ),
              child: ClipRRect(
                borderRadius: pill,
                child: Stack(
                  children: [
                    TextField(
                      controller: controller,
                      focusNode: focusNode,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface,
                      ),
                      decoration: InputDecoration(
                        hintText: '搜索书架...',
                        hintStyle: theme.textTheme.bodyMedium?.copyWith(
                          color: liquid.searchHint,
                        ),
                        prefixIcon: Icon(
                          AppIcons.search,
                          color: liquid.searchIcon,
                        ),
                        suffixIcon: _suffixIcon(),
                        filled: false,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 13,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                      onChanged: onChanged,
                    ),
                    // 顶内影：井口上壁整段落在自己投下的阴影里。
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: 14,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                liquid.searchWellInnerShadow,
                                liquid.searchWellInnerShadow.withValues(
                                  alpha: 0,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    // 底内唇：井底反上来的光，向上 5px 收敛。
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      height: 5,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [
                                liquid.searchWellLip.withValues(alpha: .85),
                                liquid.searchWellLip.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // 井口：上暗下亮的描边，与书卡「上亮下暗」的棱边极性相反。
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _DeepWellRimPainter(
                    radius: pill,
                    shadeEdge: liquid.searchWellInnerShadow,
                    lightEdge: liquid.searchWellLip,
                  ),
                ),
              ),
            ),
            if (focused)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: pill,
                      border: Border.all(
                        color: theme.colorScheme.primary,
                        width: 1.6,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget? _suffixIcon() {
    if (controller.text.isEmpty) return null;
    return IconButton(
      icon: const Icon(AppIcons.close),
      tooltip: '清空搜索',
      onPressed: onClear,
    );
  }
}

/// 分组筛选药丸。
///
/// Liquid 下是一片**薄玻璃**：半透明底、1px 亮棱、1px 投影；
/// 选中时换成主题色洗色 + 主题色棱，形态为全圆胶囊。
class _DeepGroupChip extends StatelessWidget {
  const _DeepGroupChip({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final _DeepTokens? liquid = _deepTokens(
      theme.brightness == Brightness.dark,
    );
    final layout = _deepLayout(context);
    final colorScheme = theme.colorScheme;
    final textColor = liquid == null
        ? null
        : selected
        ? liquid.chipSelectedText
        : liquid.chipIdleText;
    return ChoiceChip(
      label: Text(label, style: TextStyle(fontSize: 13, color: textColor)),
      selected: selected,
      onSelected: (_) => onSelected(),
      avatar: Icon(
        icon,
        size: 16,
        color: textColor ?? colorScheme.onSurfaceVariant,
      ),
      visualDensity: VisualDensity.compact,
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      backgroundColor: liquid?.chipIdleFill,
      selectedColor: liquid?.chipSelectedFill,
      shadowColor: liquid?.chipShadow,
      elevation: liquid == null ? 0 : 1,
      pressElevation: 0,
      side: liquid == null
          ? null
          : BorderSide(
              color: selected
                  ? liquid.chipSelectedBorder
                  : liquid.chipIdleBorder,
            ),
      shape: liquid == null
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(layout.controlRadius),
            )
          : const StadiumBorder(),
    );
  }
}

List<BoxShadow> _shadows(
  Color a,
  double blurA,
  double dyA,
  Color b,
  double blurB,
  double dyB,
) => [
  BoxShadow(color: a, blurRadius: blurA, offset: Offset(0, dyA)),
  BoxShadow(color: b, blurRadius: blurB, offset: Offset(0, dyB)),
];

class LegacyLiquid {
  LegacyLiquid._();
  static const primaryLight = Color(0xFF0B6E8F);
  static const primaryDark = Color(0xFF62C9DE);

  static Color cardFill(bool d) => d
      ? const Color(0xFF16323E).withValues(alpha: .58)
      : Colors.white.withValues(alpha: .40);
  static Color cardHoverFill(bool d) => d
      ? const Color(0xFF1A4150).withValues(alpha: .66)
      : Colors.white.withValues(alpha: .58);
  static Color selectedTint(bool d) =>
      (d ? primaryDark : primaryLight).withValues(alpha: d ? .20 : .17);
  static Color topHighlight(bool d) =>
      Colors.white.withValues(alpha: d ? .10 : .26);
  static Color topEdgeLine(bool d) => d
      ? const Color(0xFFB9E5F0).withValues(alpha: .32)
      : Colors.white.withValues(alpha: .90);
  static Color cardEdge(bool d) => d
      ? const Color(0xFF43707F).withValues(alpha: .55)
      : const Color(0xFF62879B).withValues(alpha: .45);
  static Color leftEdge(bool d) => d
      ? const Color(0xFF8FC9DB).withValues(alpha: .12)
      : Colors.white.withValues(alpha: .28);
  static Color rightEdge(bool d) => d
      ? Colors.black.withValues(alpha: .22)
      : const Color(0xFF3F6275).withValues(alpha: .18);
  static Color bottomInner(bool d) =>
      Colors.black.withValues(alpha: d ? .30 : .07);

  static List<BoxShadow> cardShadows(bool d) => _shadows(
    Colors.black.withValues(alpha: d ? .30 : .07),
    8,
    2,
    Colors.black.withValues(alpha: d ? .45 : .13),
    22,
    7,
  );
  static List<BoxShadow> cardShadowsHover(bool d) => _shadows(
    Colors.black.withValues(alpha: d ? .30 : .07),
    10,
    3,
    Colors.black.withValues(alpha: d ? .45 : .13),
    26,
    9,
  );

  static Color searchWellFill(bool d) => d
      ? const Color(0xFF07161E).withValues(alpha: .55)
      : const Color(0xFF7FA2B3).withValues(alpha: .16);
  static Color searchWellBorder(bool d) => d
      ? const Color(0xFF2C4E5E).withValues(alpha: .55)
      : const Color(0xFF62879B).withValues(alpha: .35);
  static Color searchWellLip(bool d) => d
      ? primaryDark.withValues(alpha: .16)
      : Colors.white.withValues(alpha: .60);
  static Color searchWellInnerShadow(bool d) =>
      Colors.black.withValues(alpha: d ? .30 : .10);
  static Color searchHint(bool d) =>
      d ? const Color(0xFF7E99A8) : const Color(0xFF3E5866);

  static Color chipIdleFill(bool d) => d
      ? const Color(0xFF12303C).withValues(alpha: .50)
      : Colors.white.withValues(alpha: .30);
  static Color chipIdleBorder(bool d) => d
      ? const Color(0xFF3E6577).withValues(alpha: .50)
      : const Color(0xFF62879B).withValues(alpha: .38);
  static Color chipSelectedFill(bool d) => d
      ? const Color(0xFF17414F).withValues(alpha: .90)
      : Colors.white.withValues(alpha: .82);
  static Color barFill(bool d) => d
      ? const Color(0xFF0F1B22).withValues(alpha: .62)
      : Colors.white.withValues(alpha: .52);
}

/// 1.0.96 静态水光背景（逐层冻结）。
class LegacyBackdropPainter extends CustomPainter {
  const LegacyBackdropPainter(this.brightness);
  final Brightness brightness;

  @override
  void paint(Canvas canvas, Size size) {
    final dark = brightness == Brightness.dark;
    final w = size.width;
    final h = size.height;
    final base = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: dark ? const [0, .5, 1] : const [0, .52, 1],
        colors: dark
            ? const [Color(0xFF0B141A), Color(0xFF0E1D26), Color(0xFF0A141B)]
            : const [Color(0xFFE6F1F5), Color(0xFFD4E5ED), Color(0xFFC2D8E2)],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, base);

    void mist(double cx, double cy, double radius, Color color) {
      final paint = Paint()
        ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
            .createShader(
              Rect.fromCircle(
                center: Offset(cx * w, cy * h),
                radius: radius * w,
              ),
            );
      canvas.drawCircle(Offset(cx * w, cy * h), radius * w, paint);
    }

    void band(double cx, double cy, double rx, double ry, Color color) {
      canvas.save();
      canvas.translate(cx * w, cy * h);
      canvas.scale(1, ry / rx);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: rx * w));
      canvas.drawCircle(Offset.zero, rx * w, paint);
      canvas.restore();
    }

    if (dark) {
      mist(.18, -.08, .58, const Color(0xFF1E4759).withValues(alpha: .45));
      band(.50, .22, .85, .12, const Color(0xFF62C9DE).withValues(alpha: .09));
      mist(.86, .88, .52, const Color(0xFF0F4C5C).withValues(alpha: .30));
      band(.50, 1.00, .85, .20, Colors.black.withValues(alpha: .28));
    } else {
      mist(.16, -.02, .50, Colors.white.withValues(alpha: .32));
      band(.46, .30, .78, .15, Colors.white.withValues(alpha: .16));
      band(.42, .68, .82, .17, Colors.white.withValues(alpha: .10));
      mist(.90, .86, .50, const Color(0xFF4FA9C4).withValues(alpha: .17));
      final depth = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF6E98AC).withValues(alpha: 0),
            const Color(0xFF6E98AC).withValues(alpha: .12),
          ],
        ).createShader(Rect.fromLTWH(0, h * .85, w, h * .15));
      canvas.drawRect(Rect.fromLTWH(0, h * .85, w, h * .15), depth);
    }
  }

  @override
  bool shouldRepaint(covariant LegacyBackdropPainter old) =>
      old.brightness != brightness;
}

/// 1.0.96 书卡内容（封面在上、信息区在下，两块上下相接）。
Widget legacyCardContent(
  BuildContext context, {
  required _FrozenBook sample,
  required double radius,
}) {
  final colors = Theme.of(context).colorScheme;
  final book = sample.book;
  final isOnline = book.bookUrl.startsWith('http');
  final status = isOnline
      ? book.latestChapterTitle
      : (book.totalChapterNum > 0
            ? '已读 ${(book.durChapterIndex / book.totalChapterNum * 100).round()}%'
            : null);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
          child: sample.cover,
        ),
      ),
      Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              book.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            if (book.author.isNotEmpty)
              Text(
                book.author,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
              ),
            if (status != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  status,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

/// 1.0.96 玻璃书卡：半透明面 + 全卡受光膜 + 三向棱边 + 底部内影 + 双层阴影。
class LegacyGlassCard extends StatelessWidget {
  const LegacyGlassCard({
    super.key,
    required this.sample,
    required this.selected,
    required this.hovered,
    this.showSelectionMark = false,
  });

  final _FrozenBook sample;
  final bool selected;
  final bool hovered;
  final bool showSelectionMark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(kLegacyCardRadius);
    final fill = selected
        ? LegacyLiquid.selectedTint(dark)
        : hovered
        ? LegacyLiquid.cardHoverFill(dark)
        : LegacyLiquid.cardFill(dark);
    final book = sample.book;
    final isOnline = book.bookUrl.startsWith('http');
    return Semantics(
      selected: selected,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: hovered
                ? LegacyLiquid.cardShadowsHover(dark)
                : LegacyLiquid.cardShadows(dark),
          ),
          child: Material(
            color: fill,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          stops: const [0, .12],
                          colors: [
                            LegacyLiquid.bottomInner(dark),
                            LegacyLiquid.bottomInner(dark).withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: legacyCardContent(
                    context,
                    sample: sample,
                    radius: kLegacyCardRadius,
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0, .42],
                          colors: [
                            LegacyLiquid.topHighlight(dark),
                            LegacyLiquid.topHighlight(
                              dark,
                            ).withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (!selected) ...[
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Container(
                        height: 1,
                        color: LegacyLiquid.topEdgeLine(dark),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 1,
                    bottom: 1,
                    left: 0,
                    child: IgnorePointer(
                      child: Container(
                        width: 1,
                        color: LegacyLiquid.leftEdge(dark),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 1,
                    bottom: 1,
                    right: 0,
                    child: IgnorePointer(
                      child: Container(
                        width: 1,
                        color: LegacyLiquid.rightEdge(dark),
                      ),
                    ),
                  ),
                ],
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: radius,
                        border: selected
                            ? Border.all(color: colors.primary, width: 2)
                            : Border.all(color: LegacyLiquid.cardEdge(dark)),
                      ),
                    ),
                  ),
                ),
                if (isOnline && !showSelectionMark)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: colors.inverseSurface.withValues(alpha: 0.84),
                        borderRadius: BorderRadius.circular(
                          kLegacyControlRadius,
                        ),
                      ),
                      child: Icon(
                        AppIcons.onlineBook,
                        size: 14,
                        color: colors.onInverseSurface,
                      ),
                    ),
                  ),
                if (showSelectionMark)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.surface,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        selected ? AppIcons.selected : AppIcons.unselected,
                        size: 22,
                        color: selected
                            ? colors.primary
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 1.0.96 搜索框：实色井 + 顶内影 + 底受光唇，圆角 8。
class LegacySearchWell extends StatelessWidget {
  const LegacySearchWell({
    super.key,
    required this.brightness,
    this.focus = false,
  });
  final Brightness brightness;
  final bool focus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = brightness == Brightness.dark;
    final layout = AppTheme.layoutOf(context);
    final radius = BorderRadius.circular(kLegacyControlRadius);
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: layout.pagePadding,
        vertical: 8,
      ),
      child: Stack(
        children: [
          Container(
            height: 44,
            decoration: BoxDecoration(
              color: LegacyLiquid.searchWellFill(dark),
              borderRadius: radius,
              border: Border.all(
                color: focus
                    ? theme.colorScheme.primary
                    : LegacyLiquid.searchWellBorder(dark),
                width: focus ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                const SizedBox(width: 12),
                Icon(
                  AppIcons.search,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Text(
                  '搜索书架...',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: LegacyLiquid.searchHint(dark),
                  ),
                ),
              ],
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: ClipRRect(
                borderRadius: radius,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0, .22],
                      colors: [
                        LegacyLiquid.searchWellInnerShadow(dark),
                        LegacyLiquid.searchWellInnerShadow(
                          dark,
                        ).withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 1,
            left: 1,
            right: 1,
            child: IgnorePointer(
              child: Container(
                height: 1,
                color: LegacyLiquid.searchWellLip(dark),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 1.0.96 筛选药丸：圆角 8、薄玻璃底、选中变白 82%。
Widget legacyChip(
  BuildContext context,
  Brightness brightness,
  String label, {
  required bool selected,
  required IconData icon,
}) {
  final dark = brightness == Brightness.dark;
  final colors = Theme.of(context).colorScheme;
  return Container(
    height: 34,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: selected
          ? LegacyLiquid.chipSelectedFill(dark)
          : LegacyLiquid.chipIdleFill(dark),
      borderRadius: BorderRadius.circular(kLegacyControlRadius),
      border: Border.all(
        color: selected
            ? colors.primary.withValues(alpha: .45)
            : LegacyLiquid.chipIdleBorder(dark),
      ),
    ),
    child: Row(
      children: [
        Icon(
          icon,
          size: 16,
          color: selected
              ? (dark ? const Color(0xFFA9DFEC) : const Color(0xFF0A4E66))
              : colors.onSurfaceVariant,
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: selected
                ? (dark ? const Color(0xFFA9DFEC) : const Color(0xFF0A4E66))
                : colors.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );
}

ThemeData comparisonTheme({required bool dark, required bool deepseek}) {
  final theme = dark
      ? AppTheme.dark(profile: AppVisualProfile.liquid)
      : AppTheme.light(profile: AppVisualProfile.liquid);
  if (!deepseek) return theme;
  final tokens = _deepTokens(dark);
  return theme.copyWith(
    appBarTheme: theme.appBarTheme.copyWith(
      backgroundColor: Colors.transparent,
    ),
    navigationRailTheme: theme.navigationRailTheme.copyWith(
      backgroundColor: tokens.barFill,
      indicatorColor: tokens.barIndicatorFill,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: tokens.barIndicatorBorder),
      ),
    ),
  );
}

Widget comparisonBackdrop({
  required bool dark,
  required bool deepseek,
  required Widget child,
}) {
  return CustomPaint(
    painter: deepseek
        ? _DeepBackdropPainter(dark ? Brightness.dark : Brightness.light)
        : LegacyBackdropPainter(dark ? Brightness.dark : Brightness.light),
    child: child,
  );
}

Widget comparisonCard({
  required BuildContext context,
  required bool dark,
  required bool deepseek,
  required Widget cover,
  required String title,
  required String author,
  required String status,
  required bool selected,
  required VoidCallback onTap,
  bool selectionMode = false,
  bool hovered = false,
  bool isOnline = true,
}) {
  final book = Book(
    bookUrl: isOnline ? 'https://fixture.invalid/book' : 'fixture-local.epub',
    name: title,
    author: author,
    latestChapterTitle: status,
  );
  if (deepseek) {
    return _DeepShelfBookCard(
      book: book,
      cover: cover,
      selected: selected,
      showSelectionMark: selectionMode,
      isOnline: isOnline,
      isManga: false,
      onTap: onTap,
      onLongPress: () {},
      onSecondaryTap: () {},
    );
  }
  return GestureDetector(
    onTap: onTap,
    child: LegacyGlassCard(
      sample: _FrozenBook(book, cover),
      selected: selected,
      hovered: hovered,
      showSelectionMark: selectionMode,
    ),
  );
}

Widget comparisonSearch({
  required bool dark,
  required bool deepseek,
  required TextEditingController controller,
  required FocusNode focusNode,
  required ValueChanged<String> onChanged,
}) {
  if (deepseek) {
    return _DeepSearchWell(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
    );
  }
  return LegacySearchWell(
    brightness: dark ? Brightness.dark : Brightness.light,
    focus: focusNode.hasFocus,
  );
}

Widget comparisonChip({
  required BuildContext context,
  required bool dark,
  required bool deepseek,
  required String label,
  required IconData icon,
  required bool selected,
  required VoidCallback onSelected,
}) {
  if (deepseek) {
    return _DeepGroupChip(
      label: label,
      icon: icon,
      selected: selected,
      onSelected: onSelected,
    );
  }
  return GestureDetector(
    onTap: onSelected,
    child: legacyChip(
      context,
      dark ? Brightness.dark : Brightness.light,
      label,
      selected: selected,
      icon: icon,
    ),
  );
}

enum _FrozenVariant { legacy, v4 }

class _FrozenShellSpec {
  const _FrozenShellSpec({
    required this.variant,
    required this.brightness,
    required this.books,
    this.hoverIndex,
    this.selectedIndex,
    this.selectedIndices = const {},
    this.selectionMode = false,
    this.gridOnly = false,
    this.backdropOnly = false,
  });
  final _FrozenVariant variant;
  final Brightness brightness;
  final List<_FrozenBook> books;
  final int? hoverIndex;
  final int? selectedIndex;
  final Set<int> selectedIndices;
  final bool selectionMode;
  final bool gridOnly;

  /// 只画背景层：用于证明「玻璃有物可透」的是背景的空间结构本身。
  final bool backdropOnly;
}

const _groups = [
  ('更新失败', AppIcons.warning, false),
  ('本地未分组', AppIcons.missingFolder, false),
  ('网络未分组', AppIcons.onlineBook, false),
  ('音视频', AppIcons.audioBook, false),
  ('本地', AppIcons.localBook, false),
  ('全部', AppIcons.library, true),
];

ThemeData _frozenShellTheme(_FrozenVariant variant, Brightness brightness) =>
    comparisonTheme(
      dark: brightness == Brightness.dark,
      deepseek: variant == _FrozenVariant.v4,
    );

final TextEditingController _frozenSearchController = TextEditingController();
final FocusNode _frozenSearchFocusNode = FocusNode();

class _FrozenShelfShell extends StatelessWidget {
  const _FrozenShelfShell({super.key, required this.spec});

  final _FrozenShellSpec spec;

  @override
  Widget build(BuildContext context) {
    final theme = _frozenShellTheme(spec.variant, spec.brightness);
    return MaterialApp(
      theme: theme,
      debugShowCheckedModeBanner: false,
      home: Builder(
        builder: (context) => spec.backdropOnly
            ? _backdrop()
            : (spec.gridOnly ? _grid(context) : _page(context)),
      ),
    );
  }

  Widget _backdrop() {
    return CustomPaint(
      painter: spec.variant == _FrozenVariant.v4
          ? _DeepBackdropPainter(spec.brightness)
          : LegacyBackdropPainter(spec.brightness),
      child: const SizedBox.expand(),
    );
  }

  Widget _page(BuildContext context) {
    final v4 = spec.variant == _FrozenVariant.v4;
    final layout = AppTheme.layoutOf(context);
    return CustomPaint(
      painter: v4
          ? _DeepBackdropPainter(spec.brightness)
          : LegacyBackdropPainter(spec.brightness),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('书架'),
          actions: [
            IconButton(
              onPressed: () {},
              icon: const Icon(AppIcons.add),
              tooltip: '添加书籍',
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NavigationRail(
              selectedIndex: 0,
              extended: true,
              minExtendedWidth: layout.navigationWidth,
              leading: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
                child: SizedBox(
                  width: layout.navigationWidth - 16,
                  height: 48,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      foregroundColor: Theme.of(context).colorScheme.onSurface,
                    ),
                    onPressed: () {},
                    icon: const Icon(AppIcons.menu),
                    label: const Text('主菜单'),
                  ),
                ),
              ),
              onDestinationSelected: (_) {},
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(AppIcons.library),
                  label: Text('书架'),
                ),
                NavigationRailDestination(
                  icon: Icon(AppIcons.discover),
                  label: Text('发现'),
                ),
                NavigationRailDestination(
                  icon: Icon(AppIcons.sources),
                  label: Text('书源'),
                ),
                NavigationRailDestination(
                  icon: Icon(AppIcons.subscriptions),
                  label: Text('订阅'),
                ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: Column(
                children: [
                  if (v4)
                    _DeepSearchWell(
                      controller: _frozenSearchController,
                      focusNode: _frozenSearchFocusNode,
                      onChanged: (_) {},
                    )
                  else
                    LegacySearchWell(brightness: spec.brightness),
                  SizedBox(
                    height: 48,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: EdgeInsets.symmetric(
                        horizontal: layout.pagePadding,
                        vertical: 7,
                      ),
                      itemCount: _groups.length,
                      separatorBuilder: (_, _) =>
                          SizedBox(width: layout.bookGridGap / 2),
                      itemBuilder: (context, i) {
                        final (label, icon, selected) = _groups[i];
                        if (v4) {
                          return _DeepGroupChip(
                            label: label,
                            icon: icon,
                            selected: selected,
                            onSelected: () {},
                          );
                        }
                        return legacyChip(
                          context,
                          spec.brightness,
                          label,
                          selected: selected,
                          icon: icon,
                        );
                      },
                    ),
                  ),
                  Expanded(child: _grid(context)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context, int index) {
    final sample = spec.books[index % spec.books.length];
    final selected =
        spec.selectionMode &&
        (spec.selectedIndex == index || spec.selectedIndices.contains(index));
    if (spec.variant == _FrozenVariant.v4) {
      return _DeepShelfBookCard(
        key: ValueKey('comparison-card-$index'),
        book: sample.book,
        cover: sample.cover,
        selected: selected,
        showSelectionMark: spec.selectionMode,
        isOnline: sample.book.bookUrl.startsWith('http'),
        isManga: false,
        onTap: () {},
        onLongPress: () {},
        onSecondaryTap: () {},
      );
    }
    return LegacyGlassCard(
      key: ValueKey('comparison-card-$index'),
      sample: sample,
      selected: selected,
      hovered: spec.hoverIndex == index,
      showSelectionMark: spec.selectionMode,
    );
  }

  Widget _grid(BuildContext context) {
    final layout = AppTheme.layoutOf(context);
    return Padding(
      padding: EdgeInsets.all(layout.pagePadding),
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 6,
          childAspectRatio: 0.7,
          crossAxisSpacing: layout.bookGridGap,
          mainAxisSpacing: layout.bookGridGap,
        ),
        itemCount: spec.books.length,
        itemBuilder: (context, i) => _card(context, i),
      ),
    );
  }
}

/// One real book record and its decoded cover, shared unchanged by all variants.
class ComparisonBook {
  const ComparisonBook({
    required this.title,
    required this.author,
    required this.status,
    required this.cover,
    this.isOnline = true,
  });
  final String title;
  final String author;
  final String status;
  final Widget cover;
  final bool isOnline;
}

/// Complete earlier shelf shell: original navigation/header/search/groups/grid.
/// The six-column 0.7-aspect grid and theme-sized rail follow the earlier renderer.
/// Its own MaterialApp deliberately isolates the frozen reference theme.
class ComparisonShelf extends StatelessWidget {
  const ComparisonShelf({
    super.key,
    required this.dark,
    required this.deepseek,
    required this.books,
    this.selectionMode = false,
    this.selectedIndex,
    this.selectedIndices = const {},
    this.hoverIndex,
    this.gridOnly = false,
  });
  final bool dark;
  final bool deepseek;
  final List<ComparisonBook> books;
  final bool selectionMode;
  final int? selectedIndex;
  final Set<int> selectedIndices;
  final int? hoverIndex;
  final bool gridOnly;
  @override
  Widget build(BuildContext context) => _FrozenShelfShell(
    spec: _FrozenShellSpec(
      variant: deepseek ? _FrozenVariant.v4 : _FrozenVariant.legacy,
      brightness: dark ? Brightness.dark : Brightness.light,
      books: books
          .map(
            (b) => _FrozenBook(
              Book(
                bookUrl: b.isOnline
                    ? 'https://fixture.invalid/book'
                    : 'fixture-local.epub',
                name: b.title,
                author: b.author,
                latestChapterTitle: b.status,
              ),
              b.cover,
            ),
          )
          .toList(),
      selectionMode: selectionMode,
      selectedIndex: selectedIndex,
      selectedIndices: selectedIndices,
      hoverIndex: hoverIndex,
      gridOnly: gridOnly,
    ),
  );
}
