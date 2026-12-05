import 'package:flutter/material.dart';

abstract final class MoonWindowLayout {
  static const double captionHeight = 52;
  static const double searchHeight = 36;
}

/// Approved application-settings HTML, in logical pixels before text scaling.
abstract final class AppSettingsLayout {
  static const double inset = 36;
  static const double compactInset = 24;
  static const double narrowInset = 14;
  static const double titleHeight = 52;
  static const double titleSize = 30;
  static const double sectionSize = 20;
  static const double labelSize = 18;
  static const double noteSize = 13;
  static const double sectionGap = 18;
  static const double panelRadius = 16;
  static const double headerHeight = 50;
  static const double descriptionHeaderHeight = 70;
  static const double rowHeight = 42;
  static const double appearanceRowHeight = 44;
  static const double controlHeight = 40;
  static const double controlRadius = 8;
  static const double buttonRadius = 11;
  static const double thumbnailWidth = 58;
  static const double thumbnailHeight = 30;
  static const double thumbnailRadius = 6;
  static const double switchWidth = 52;
  static const double switchHeight = 28;
  static const double switchThumb = 20;
}

/// Approved RSS source-list HTML; CSS px = Flutter logical px / DIP.
abstract final class RssSourceListLayout {
  static const double inset = 30;
  static const double narrowInset = 14;
  static const double rowHeight = 78;
  static const double panelRadius = 18;
  static const double dialogRadius = 20;
  static const double dialogWidth = 540;
  static const double fieldRadius = 14;
  static const double buttonHeight = 42;
  static const double iconButtonSize = 44;
  static const double compactWidth = 700;
}

/// RSS article preview dimensions in Flutter logical pixels.
abstract final class RssArticleListLayout {
  static const double toolbarHeight = 70;
  static const double rowHeight = 88;
  static const double rowGap = 8;
  static const double rowRadius = 14;
  static const double panelRadius = 16;
  static const double thumbnailWidth = 116;
  static const double thumbnailHeight = 68;
  static const double actionSize = 42;
  static const double menuRadius = 13;
  static const double confirmationWidth = 474;
  static const double confirmationRadius = 17;
  static const int pageSize = 5;
}

/// Compact reader settings; values are logical pixels before text scaling.
@immutable
class ReaderThemeSettingsLayout {
  const ReaderThemeSettingsLayout(this.width);
  final double width;
  static const double maxWidth = 660;
  static const double maxHeight = 440;
  static const double radius = 24;
  static const double groupRadius = 18;
  static const double presetRadius = 15;
  static const double imageRadius = 14;
  static const double closeSize = 44;
  static const double swatchSize = 30;
  static const double swatchSlot = 36;
  static const double imageWidth = 94;
  static const double imageHeight = 56;
  static const double presetHeight = 48;
  static const double trackHeight = 8;
  static const double thumbSize = 22;
  static const double thumbRing = 5;
  bool get compact => width <= 1000;
  bool get narrow => width <= 680;
  double get inset => 12;
  double get bottom => 12;
  double get heightReserve => 72;
  double get headerHeight => 48;
  double get titleSize => 19;
  double get tabSize => 15;
  double get sectionSize => 15;
  double get presetWidth => 160;
  double get colorGap => 5;
  EdgeInsets get contentPadding => narrow
      ? const EdgeInsets.all(8)
      : compact
      ? const EdgeInsets.fromLTRB(12, 10, 12, 12)
      : const EdgeInsets.fromLTRB(16, 10, 16, 14);
  EdgeInsets get groupPadding => narrow
      ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
      : compact
      ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
      : const EdgeInsets.symmetric(horizontal: 14, vertical: 10);
}

/// Approved book-source-manager preview geometry; CSS px map to Flutter
/// logical px before operating-system display scaling and text scaling.
@immutable
class BookSourceManagerLayout {
  const BookSourceManagerLayout(this.width);

  final double width;

  static const double panelRadius = 16;
  static const double controlRadius = 13;
  static const double searchRadius = 14;
  static const double tableHeaderHeight = 58;
  static const double rowHeight = 62;
  static const double searchHeight = 46;
  static const double buttonHeight = 44;
  static const double footerHeight = 58;

  bool get compact => width <= 1120;
  bool get narrow => width <= 820;
  double get inset => narrow ? 12 : (compact ? 18 : 26);
  double get sectionGap => narrow ? 8 : 12;
  double get titleSize => narrow ? 28 : 34;
  double get subtitleSize => narrow ? 14 : 17;
  double get searchWidth => compact ? 300 : 330;
  double get nameColumnWidth => compact ? 190 : 242;
  double get groupColumnWidth => compact ? 125 : 155;
  double get stateColumnWidth => compact ? 110 : 142;
  double get actionColumnWidth => 112;
}

/// 光汐 V1 样板与正式可选主题共享几何；不改变其他主题和阅读器令牌。
abstract final class LiquidStudyLayout {
  static const double outerInset = 20;
  static const double navigationWidth = 176;
  static const double compactNavigationWidth = 68;
  static const double panelRadius = 24;
  static const double cardRadius = 18;
  static const double coverRadius = 11;
  static const double cardInset = 7;
  static const double cardGap = 16;
  static const double cardAspectRatio = .61;
  static const double informationHeight = 82;
  static const double minCardWidth = 128;
  static const double controlRadius = 14;
  static const double controlHeight = 44;
  static const double sectionControlHeight = 36;
  static const double reviewBarHeight = 38;
}

/// Moon 阅读工具栏的紧凑贴边几何，单位为 Flutter 逻辑像素。
/// 只控制覆盖工具栏，不参与正文视口、分页或阅读配置。
@immutable
class ReaderChromeLayout {
  const ReaderChromeLayout(this.width);

  final double width;
  bool get compact => width <= 1280;
  bool get narrow => width <= 960;
  bool get wrapActions => width < 760;
  double get inset => 0;
  double get verticalInset => 0;
  double get topHeight => compact ? 56 : 60;
  double get bottomHeight => (compact ? 164 : 180) + (wrapActions ? 48 : 0);
  double get fontSize => narrow ? 13 : (compact ? 14 : 15);
  double get titleFontSize => compact ? 14 : 16;
  double get chapterFontSize => compact ? 15 : 16;
  double get progressFontSize => compact ? 14 : 15;
  double get iconSize => compact ? 18 : 20;
  double get gap => narrow ? 6 : 8;
  double get actionGap => narrow ? 6 : 8;
  double get buttonHeight => compact ? 40 : 44;
  double get chapterButtonWidth => narrow ? 110 : (compact ? 136 : 156);
  double get sideWidth => narrow ? 32 : 36;
  double get sideHeight => narrow ? 44 : 48;
  double get progressLabelWidth => compact ? 92 : 104;
  double get totalLabelWidth => compact ? 88 : 100;
  double get bottomPadding => compact ? 10 : 12;
  double get rowGap => 8;

  static const double panelRadius = 24;
  static const double buttonRadius = 8;
  static const double pillRadius = 20;
  static const double menuRadius = 18;
  static const double menuWidth = 316;
  static const double menuFontSize = 18;
  static const double menuRowHeight = 48;
  static const double menuIconSize = 22;
  static const double sideLeft = 0;
  static const double sideCenterFraction = .467;
  static const double switchWidth = 66;
  static const double switchHeight = 36;
  static const double switchThumb = 26;
}

/// Moon 阅读目录覆盖栏的贴边几何，不参与正文布局。
abstract final class ReaderNavigationLayout {
  static const double minWidth = 240;
  static const double maxWidth = 280;
  static const double widthFraction = .22;
  static const double controlHeight = 32;
  static const double tabHeight = 32;
  static const double stackedTabHeight = 56;

  static double widthForViewport(double width) => (width * widthFraction)
      .clamp(minWidth, maxWidth)
      .clamp(0.0, width)
      .toDouble();
}

/// 已确认 reader-tts.html 的几何；仅用于 Moon 页内朗读条。
/// width 使用视口宽度 / 文字缩放，尺寸本身仍为 Flutter 逻辑像素。
@immutable
class ReaderTtsLayout {
  const ReaderTtsLayout(this.width);

  final double width;
  bool get compact => width <= 1280;
  bool get narrow => width <= 960;
  bool get wrapActions => width < 760;
  double get height => wrapActions ? 216 : (compact ? 148 : 164);
  double get horizontalPadding => compact ? 20 : 24;
  double get topPadding => compact ? 14 : 18;
  double get bottomPadding => compact ? 14 : 16;
  double get progressHeight => compact ? 36 : 40;
  double get progressGap => wrapActions ? 14 : (compact ? 16 : 24);
  double get labelWidth =>
      wrapActions ? 0 : (narrow ? 140 : (compact ? 145 : 170));
  double get currentWidth =>
      wrapActions ? 0 : (narrow ? 154 : (compact ? 160 : 180));
  double get rowGap => compact ? 10 : 12;
  double get actionPadding => compact ? 12 : 14;
  double get actionGap => narrow ? 10 : (compact ? 18 : 24);
  double get buttonHeight => narrow ? 50 : (compact ? 52 : 60);
  double get buttonRadius => narrow ? 18 : (compact ? 20 : 22);
  double get buttonPadding => narrow ? 6 : (compact ? 10 : 14);
  double get iconGap => narrow ? 7 : (compact ? 8 : 12);
  double get progressIconGap => compact ? 10 : 14;
  double get fontSize => narrow ? 18 : (compact ? 19 : 22);
  double get iconSize => compact ? 25 : 28;
  double get primaryIconSize => compact ? 30 : 34;

  static const double trackHeight = 8;
  static const double thumbSize = 28;
  static const double thumbBorder = 7;
}

/// 已确认 reader-tts-settings.html；只用于 Moon 朗读设置，不参与正文布局。
@immutable
class ReaderTtsSettingsLayout {
  const ReaderTtsSettingsLayout(this.viewport, this.textScale);
  final Size viewport;
  final double textScale;
  bool get compact => viewport.height <= 850;
  bool get narrow => viewport.width / textScale < 800;
  double get outerHorizontal => narrow ? 16 : 32;
  double get outerVertical => narrow ? 16 : 24;
  double get horizontalPadding => narrow ? 20 : 32;
  double get bodyPadding => narrow || compact ? 16 : 24;
  double get headerHeight => compact ? 72 : 80;
  double get headingSize => narrow ? 24 : (compact ? 26 : 28);
  double get labelSize => narrow ? 18 : (compact ? 20 : 22);
  double get voiceSize => narrow ? 18 : (compact ? 20 : 21);
  double get smallSize => narrow ? 15 : (compact ? 16 : 17);
  double get sliderRowHeight => narrow ? 72 : (compact ? 58 : 68);
  double get sliderLabelWidth => narrow ? 112 : 146;
  double get sliderValueWidth => narrow ? 58 : 66;
  double get sliderGap => narrow ? 12 : 20;
  double get iconGap => narrow ? 8 : 14;
  double get voiceHeight => narrow ? 76 : (compact ? 68 : 76);
  double get voiceListHeight => narrow ? 188 : (compact ? 212 : 238);
  double get modeHeight => compact ? 48 : 52;
  double get engineTopGap => compact ? 10 : 12;
  double get engineTopPadding => compact ? 14 : 18;
  double get engineHeadingGap => compact ? 12 : 14;
  double get modeBottomGap => compact ? 12 : 16;
  static const double maxWidth = 920;
  static const double titleBarHeight = 56;
  static const double radius = 24;
  static const double controlRadius = 12;
  static const double listRadius = 14;
  static const double closeSize = 44;
  static const double sliderHeight = 44;
  static const double thumbSize = 22;
  static const double thumbBorder = 5;
  static const double trackHeight = 8;
  static const double menuHeight = 144;
  static const double menuRowHeight = 44;
  static const double scrollbarGutter = 8;
  static const double alertWidth = 440;
  static const double alertPadding = 28;
  static const double alertRadius = 20;
  static const double alertHeadingSize = 24;
  static const double alertBodySize = 18;
}

/// 应用常量集中管理
///
/// 所有硬编码值统一在此定义，避免重复和不一致。
/// 使用方式：`AppSpacing.lg`、`ReaderDefaults.fontSize` 等。

// ═══════════════════════════════════════════
//  业务标识
// ═══════════════════════════════════════════

/// 阅读统计批准预览的逻辑像素；设备 DPI 由 Flutter 独立处理。
abstract final class MoonStatsLayout {
  static const maxWidth = 1480.0;
  static const compactBreakpoint = 1100.0;
  static const narrowBreakpoint = 680.0;
  static const wideBreakpoint = 1700.0;
  static const panelRadius = 18.0;
  static const headingSize = 32.0;
  static const headingWideSize = 38.0;
  static const headingNarrowSize = 26.0;
  static const metricSize = 25.0;
  static const metricWideSize = 29.0;
  static const metricNarrowSize = 22.0;
  static const metricHeight = 112.0;
  static const metricCompactHeight = 96.0;
  static const metricNarrowHeight = 102.0;
  static const metricWideHeight = 124.0;
  static const chartHeight = 156.0;
  static const chartNarrowHeight = 132.0;
  static const chartWideHeight = 200.0;
  static const menuWidth = 222.0;
  static const dialogWidth = 480.0;
}

class AppConstants {
  AppConstants._();

  /// 本地书籍来源标识（数据库 origin 字段）
  static const String localBookOrigin = 'loc_book';
  static const String localOrigin = 'local';
  static const String localScheme = 'local://';
}

// ═══════════════════════════════════════════
//  UI 设计令牌
// ═══════════════════════════════════════════

/// 间距 / 内边距
class AppSpacing {
  AppSpacing._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 24.0;
  static const double xxl = 32.0;
}

/// 字号
class AppFontSize {
  AppFontSize._();

  static const double micro = 10.0;
  static const double tiny = 11.0;
  static const double small = 12.0;
  static const double bodySmall = 13.0;
  static const double body = 14.0;
  static const double bodyLarge = 15.0;
  static const double title = 16.0;
  static const double titleLarge = 18.0;
  static const double pageTitle = 20.0;
  static const double headline = 24.0;

  /// 阅读器字号滑块范围
  static const double readerMin = 12.0;
  static const double readerMax = 32.0;
}

/// 圆角半径
class AppRadius {
  AppRadius._();

  static const double sm = 4.0;
  static const double control = 6.0;
  static const double md = 8.0;
  static const double lg = 12.0;
  static const double pill = 20.0;
  static const double circle = 24.0;
}

/// 图标尺寸
class AppIconSize {
  AppIconSize._();

  static const double small = 16.0;
  static const double standard = 18.0;
  static const double medium = 20.0;
  static const double large = 64.0;
}

/// 动画时长
class AppDuration {
  AppDuration._();

  static const pageFlip = Duration(milliseconds: 300);
  static const drawer = Duration(milliseconds: 200);
  static const holdSelect = Duration(milliseconds: 150);
  static const uiDelay = Duration(milliseconds: 100);
  static const batchDelay = Duration(milliseconds: 50);
  static const pollInterval = Duration(milliseconds: 30);
  static const searchHighlight = Duration(seconds: 2);
  static const sessionSave = Duration(seconds: 30);
}

// ═══════════════════════════════════════════
//  阅读器配置
// ═══════════════════════════════════════════

/// 阅读器默认值（单一来源，消除 read_config.dart 与 provider 的重复）
class ReaderDefaults {
  ReaderDefaults._();

  static const double fontSize = 18.0;
  static const double lineHeight = 1.8;
  static const double paragraphSpacing = 0.5;
  static const double letterSpacing = 0.0;
  static const double pagePaddingH = 20.0;
  static const double pagePaddingV = 40.0;
  static const double backgroundImageOpacity = 0.58;
  static const double backgroundImageMaxOpacity = 1.0;
  static const int preloadCount = 3;
}

/// 漫画阅读器默认值
class MangaDefaults {
  MangaDefaults._();

  /// 预加载图片数量
  static const int preloadCount = 5;

  /// 自动翻页间隔（秒）
  static const int autoPageInterval = 10;

  /// 图片宽高比（宽/高），用于垂直滚动模式
  static const double imageAspectRatio = 3.0 / 4.0;

  /// 点击区域：左侧比例（点击上一页）
  static const double leftTapArea = 0.3;

  /// 点击区域：右侧比例（点击下一页）
  static const double rightTapArea = 0.7;

  /// 翻页动画时长（毫秒）
  static const int pageAnimationDuration = 300;

  /// 防抖延迟（毫秒）
  static const int debounceDuration = 300;

  /// 图片加载超时（秒）
  static const int imageLoadTimeout = 30;

  /// 预加载超时（秒）
  static const int preloadTimeout = 20;

  /// 垂直滚动微调步长（像素）
  static const double verticalScrollStep = 100.0;

  /// 垂直滚动动画时长（毫秒）
  static const int verticalScrollDuration = 200;
}

/// 阅读器背景色预设
class ReaderColors {
  ReaderColors._();

  static const beige = Color(0xFFF5F5DC);
  static const white = Color(0xFFFFFFFF);
  static const lightGreen = Color(0xFFE8F5E9);
  static const lightBlue = Color(0xFFE3F2FD);
  static const lightOrange = Color(0xFFFFF3E0);
  static const lightPurple = Color(0xFFF3E5F5);
  static const nightBg = Color(0xFF1E1E1E);
  static const nightText = Color(0xFFE0E0E0);
  static const defaultText = Color(0xFF333333);

  /// 预设色 → 中文名映射
  static final Map<Color, String> names = {
    beige: '米黄',
    white: '纯白',
    lightGreen: '浅绿',
    lightBlue: '浅蓝',
    lightOrange: '浅橙',
    lightPurple: '浅紫',
  };

  /// 根据颜色获取中文名，未知颜色返回 null
  static String? getName(Color color) => names[color];
}

// ═══════════════════════════════════════════
//  列表 / 网格
// ═══════════════════════════════════════════

/// 列表项固定高度
class ListItemHeight {
  ListItemHeight._();

  static const double chapter = 56.0;
  static const double searchResult = 72.0;
}

/// 书架/搜索网格配置
class BookshelfGrid {
  BookshelfGrid._();

  static const double aspectRatio = 0.7;
  static const double spacing = 8.0;
  static const double minItemWidth = 120.0;
  static const int minColumns = 3;
  static const int maxColumns = 10;
}
