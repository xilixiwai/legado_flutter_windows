import 'package:flutter/material.dart';

/// 隔离 Liquid 书架样板的几何；不改变正式主题和阅读器的任何令牌。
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

/// 应用常量集中管理
///
/// 所有硬编码值统一在此定义，避免重复和不一致。
/// 使用方式：`AppSpacing.lg`、`ReaderDefaults.fontSize` 等。

// ═══════════════════════════════════════════
//  业务标识
// ═══════════════════════════════════════════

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
  static const double backgroundImageMaxReadableOpacity = 0.72;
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
