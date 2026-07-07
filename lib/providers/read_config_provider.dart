import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_constants.dart';
import '../ui/reader/page_entities/read_config.dart';
import '../ui/reader/page_view/page_view.dart';
import '../utils/logger.dart';

class ReadConfigProvider extends ChangeNotifier {
  static const _keyNightMode = 'night_mode';
  static const _keyUseGlobalConfig = 'use_global_config';
  static const _keyFontSize = 'config_font_size';
  static const _keyLineHeight = 'config_line_height';
  static const _keyParagraphSpacing = 'config_paragraph_spacing';
  static const _keyLetterSpacing = 'config_letter_spacing';
  static const _keyFontFamily = 'config_font_family';
  static const _keyTextColor = 'config_text_color';
  static const _keyBackgroundColor = 'config_background_color';
  static const _keyJustify = 'config_enable_justify';
  static const _keyIndent = 'config_enable_indent';
  static const _keyPaddingH = 'config_padding_h';
  static const _keyPaddingV = 'config_padding_v';
  static const _keyBackgroundImagePath = 'config_bg_image_path';
  static const _keyFlipStyle = 'config_flip_style';
  static const _keyProgressDisplay = 'config_progress_display';
  static const _keyEnableTextStyles = 'config_enable_text_styles';
  static const _keyFontBold = 'config_font_bold';
  static const _keyFontItalic = 'config_font_italic';
  static const _keyPreloadCount = 'config_preload_count';
  static const _keyMangaPageMode = 'config_manga_page_mode';
  static const _keyMangaPreloadCount = 'config_manga_preload_count';
  static const _keyMangaAutoPageInterval = 'config_manga_auto_page_interval';

  bool _isNightMode = false;
  bool _useGlobalConfig = true;
  ReadConfig _globalConfig = const ReadConfig();

  // 漫画阅读器配置
  int _mangaPageMode = 0; // 0=垂直滚动, 1=水平翻页
  int _mangaPreloadCount = MangaDefaults.preloadCount;
  int _mangaAutoPageInterval = MangaDefaults.autoPageInterval;

  bool get isNightMode => _isNightMode;
  bool get useGlobalConfig => _useGlobalConfig;
  ReadConfig get globalConfig => _globalConfig;

  int _colorToInt(Color color) => color.toARGB32();

  String? _readOptionalString(SharedPreferences prefs, String key) {
    final value = prefs.getString(key);
    if (value == null || value.trim().isEmpty) return null;
    return value;
  }

  Future<void> _writeOptionalString(
    SharedPreferences prefs,
    String key,
    String? value,
  ) async {
    if (value == null || value.trim().isEmpty) {
      await prefs.remove(key);
      return;
    }
    await prefs.setString(key, value);
  }

  /// 漫画翻页模式：0=垂直滚动, 1=水平翻页
  int get mangaPageMode => _mangaPageMode;

  /// 漫画预加载图片数量
  int get mangaPreloadCount => _mangaPreloadCount;

  /// 漫画自动翻页间隔（秒）
  int get mangaAutoPageInterval => _mangaAutoPageInterval;

  /// 加载持久化的设置
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isNightMode = prefs.getBool(_keyNightMode) ?? false;
      _useGlobalConfig = prefs.getBool(_keyUseGlobalConfig) ?? true;
      _globalConfig = ReadConfig(
        fontSize: prefs.getDouble(_keyFontSize) ?? ReaderDefaults.fontSize,
        lineHeight:
            prefs.getDouble(_keyLineHeight) ?? ReaderDefaults.lineHeight,
        paragraphSpacing:
            prefs.getDouble(_keyParagraphSpacing) ??
            ReaderDefaults.paragraphSpacing,
        letterSpacing:
            prefs.getDouble(_keyLetterSpacing) ?? ReaderDefaults.letterSpacing,
        fontFamily: prefs.getString(_keyFontFamily) ?? '',
        textColor: Color(
          prefs.getInt(_keyTextColor) ?? _colorToInt(ReaderColors.defaultText),
        ),
        backgroundColor: Color(
          prefs.getInt(_keyBackgroundColor) ?? _colorToInt(ReaderColors.beige),
        ),
        enableJustify: prefs.getBool(_keyJustify) ?? true,
        enableIndent: prefs.getBool(_keyIndent) ?? true,
        pagePaddingHorizontal:
            prefs.getDouble(_keyPaddingH) ?? ReaderDefaults.pagePaddingH,
        pagePaddingVertical:
            prefs.getDouble(_keyPaddingV) ?? ReaderDefaults.pagePaddingV,
        showNightModeColors: _isNightMode,
        backgroundImagePath: _readOptionalString(
          prefs,
          _keyBackgroundImagePath,
        ),
        flipStyle:
            PageFlipStyle.values[(prefs.getInt(_keyFlipStyle) ?? 0).clamp(
              0,
              PageFlipStyle.values.length - 1,
            )],
        progressDisplay:
            ProgressDisplay.values[(prefs.getInt(_keyProgressDisplay) ?? 0)
                .clamp(0, ProgressDisplay.values.length - 1)],
        enableTextStyles: prefs.getBool(_keyEnableTextStyles) ?? true,
        fontBold: prefs.getBool(_keyFontBold) ?? false,
        fontItalic: prefs.getBool(_keyFontItalic) ?? false,
        preloadCount:
            prefs.getInt(_keyPreloadCount) ?? ReaderDefaults.preloadCount,
      );
      _mangaPageMode = prefs.getInt(_keyMangaPageMode) ?? 0;
      _mangaPreloadCount =
          prefs.getInt(_keyMangaPreloadCount) ?? MangaDefaults.preloadCount;
      _mangaAutoPageInterval =
          prefs.getInt(_keyMangaAutoPageInterval) ??
          MangaDefaults.autoPageInterval;
      LogHelper.info('[配置] 加载全局设置完成，夜间模式: $_isNightMode');
    } catch (e) {
      LogHelper.error('[配置] 加载设置失败', error: e);
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyNightMode, _isNightMode);
      await prefs.setBool(_keyUseGlobalConfig, _useGlobalConfig);
      await prefs.setDouble(_keyFontSize, _globalConfig.fontSize);
      await prefs.setDouble(_keyLineHeight, _globalConfig.lineHeight);
      await prefs.setDouble(
        _keyParagraphSpacing,
        _globalConfig.paragraphSpacing,
      );
      await prefs.setDouble(_keyLetterSpacing, _globalConfig.letterSpacing);
      await prefs.setString(_keyFontFamily, _globalConfig.fontFamily);
      await prefs.setInt(_keyTextColor, _colorToInt(_globalConfig.textColor));
      await prefs.setInt(
        _keyBackgroundColor,
        _colorToInt(_globalConfig.backgroundColor),
      );
      await prefs.setBool(_keyJustify, _globalConfig.enableJustify);
      await prefs.setBool(_keyIndent, _globalConfig.enableIndent);
      await prefs.setDouble(_keyPaddingH, _globalConfig.pagePaddingHorizontal);
      await prefs.setDouble(_keyPaddingV, _globalConfig.pagePaddingVertical);
      await _writeOptionalString(
        prefs,
        _keyBackgroundImagePath,
        _globalConfig.backgroundImagePath,
      );
      await prefs.setInt(_keyFlipStyle, _globalConfig.flipStyle.index);
      await prefs.setInt(
        _keyProgressDisplay,
        _globalConfig.progressDisplay.index,
      );
      await prefs.setBool(_keyEnableTextStyles, _globalConfig.enableTextStyles);
      await prefs.setBool(_keyFontBold, _globalConfig.fontBold);
      await prefs.setBool(_keyFontItalic, _globalConfig.fontItalic);
      await prefs.setInt(_keyPreloadCount, _globalConfig.preloadCount);
      await prefs.setInt(_keyMangaPageMode, _mangaPageMode);
      await prefs.setInt(_keyMangaPreloadCount, _mangaPreloadCount);
      await prefs.setInt(_keyMangaAutoPageInterval, _mangaAutoPageInterval);
    } catch (e) {
      LogHelper.error('[配置] 保存设置失败', error: e);
    }
  }

  /// 切换夜间模式
  Future<void> toggleNightMode() async {
    _isNightMode = !_isNightMode;
    _globalConfig = _globalConfig.copyWith(showNightModeColors: _isNightMode);
    await _save();
    notifyListeners();
  }

  /// 设置夜间模式（供阅读器内部调用，保持一致）
  Future<void> setNightMode(bool value) async {
    if (_isNightMode == value) return;
    _isNightMode = value;
    _globalConfig = _globalConfig.copyWith(showNightModeColors: value);
    await _save();
    notifyListeners();
  }

  /// 更新全局默认配置
  Future<void> updateGlobalConfig(ReadConfig config) async {
    _globalConfig = config.copyWith(showNightModeColors: _isNightMode);
    await _save();
    notifyListeners();
  }

  Future<void> applyGlobalThemePreset(ReadThemePreset preset) async {
    await updateGlobalConfig(preset.applyTo(_globalConfig));
  }

  /// 切换是否使用全局配置
  Future<void> toggleUseGlobalConfig() async {
    _useGlobalConfig = !_useGlobalConfig;
    await _save();
    notifyListeners();
  }

  /// 设置背景图片路径
  Future<void> setBackgroundImagePath(String? path) async {
    final normalizedPath = path == null || path.trim().isEmpty ? null : path;
    _globalConfig = _globalConfig.copyWith(backgroundImagePath: normalizedPath);
    await _save();
    notifyListeners();
  }

  /// 清除背景图片
  Future<void> clearBackgroundImage() async {
    await setBackgroundImagePath(null);
  }

  // === 漫画阅读器配置 ===

  /// 设置漫画翻页模式：0=垂直滚动, 1=水平翻页
  Future<void> setMangaPageMode(int mode) async {
    if (_mangaPageMode == mode) return;
    _mangaPageMode = mode;
    await _save();
    notifyListeners();
  }

  /// 设置漫画预加载图片数量
  Future<void> setMangaPreloadCount(int count) async {
    if (_mangaPreloadCount == count) return;
    _mangaPreloadCount = count;
    await _save();
    notifyListeners();
  }

  /// 设置漫画自动翻页间隔（秒）
  Future<void> setMangaAutoPageInterval(int seconds) async {
    if (_mangaAutoPageInterval == seconds) return;
    _mangaAutoPageInterval = seconds;
    await _save();
    notifyListeners();
  }

  // === 单书配置（全局设置关闭时使用） ===

  /// 获取单书配置的 key 前缀
  String _bookConfigPrefix(String bookUrl) {
    // 将 bookUrl 转为安全的 key 前缀
    final hash = bookUrl.hashCode.toRadixString(36);
    return 'book_cfg_${hash}_';
  }

  /// 加载单书配置，若无则返回默认配置
  Future<ReadConfig> getBookConfig(String bookUrl) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final p = _bookConfigPrefix(bookUrl);
      return ReadConfig(
        fontSize: prefs.getDouble('${p}fontSize') ?? ReaderDefaults.fontSize,
        lineHeight:
            prefs.getDouble('${p}lineHeight') ?? ReaderDefaults.lineHeight,
        paragraphSpacing:
            prefs.getDouble('${p}paraSpacing') ??
            ReaderDefaults.paragraphSpacing,
        letterSpacing:
            prefs.getDouble('${p}letterSpacing') ??
            ReaderDefaults.letterSpacing,
        fontFamily: prefs.getString('${p}fontFamily') ?? '',
        textColor: Color(
          prefs.getInt('${p}textColor') ??
              _colorToInt(ReaderColors.defaultText),
        ),
        backgroundColor: Color(
          prefs.getInt('${p}backgroundColor') ??
              _colorToInt(ReaderColors.beige),
        ),
        enableJustify: prefs.getBool('${p}justify') ?? true,
        enableIndent: prefs.getBool('${p}indent') ?? true,
        pagePaddingHorizontal:
            prefs.getDouble('${p}padH') ?? ReaderDefaults.pagePaddingH,
        pagePaddingVertical:
            prefs.getDouble('${p}padV') ?? ReaderDefaults.pagePaddingV,
        showNightModeColors: _isNightMode,
        backgroundImagePath: _readOptionalString(prefs, '${p}bgImage'),
        flipStyle:
            PageFlipStyle.values[(prefs.getInt('${p}flipStyle') ?? 0).clamp(
              0,
              PageFlipStyle.values.length - 1,
            )],
        progressDisplay:
            ProgressDisplay.values[(prefs.getInt('${p}progressDisplay') ?? 0)
                .clamp(0, ProgressDisplay.values.length - 1)],
        enableTextStyles: prefs.getBool('${p}enableTextStyles') ?? true,
        fontBold: prefs.getBool('${p}fontBold') ?? false,
        fontItalic: prefs.getBool('${p}fontItalic') ?? false,
        preloadCount:
            prefs.getInt('${p}preloadCount') ?? ReaderDefaults.preloadCount,
      );
    } catch (e) {
      LogHelper.error('[配置] 加载单书配置失败', error: e);
      return const ReadConfig();
    }
  }

  /// 保存单书配置
  Future<void> updateBookConfig(String bookUrl, ReadConfig config) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final p = _bookConfigPrefix(bookUrl);
      await prefs.setDouble('${p}fontSize', config.fontSize);
      await prefs.setDouble('${p}lineHeight', config.lineHeight);
      await prefs.setDouble('${p}paraSpacing', config.paragraphSpacing);
      await prefs.setDouble('${p}letterSpacing', config.letterSpacing);
      await prefs.setString('${p}fontFamily', config.fontFamily);
      await prefs.setInt('${p}textColor', _colorToInt(config.textColor));
      await prefs.setInt(
        '${p}backgroundColor',
        _colorToInt(config.backgroundColor),
      );
      await prefs.setBool('${p}justify', config.enableJustify);
      await prefs.setBool('${p}indent', config.enableIndent);
      await prefs.setDouble('${p}padH', config.pagePaddingHorizontal);
      await prefs.setDouble('${p}padV', config.pagePaddingVertical);
      await _writeOptionalString(
        prefs,
        '${p}bgImage',
        config.backgroundImagePath,
      );
      await prefs.setInt('${p}flipStyle', config.flipStyle.index);
      await prefs.setInt('${p}progressDisplay', config.progressDisplay.index);
      await prefs.setBool('${p}enableTextStyles', config.enableTextStyles);
      await prefs.setBool('${p}fontBold', config.fontBold);
      await prefs.setBool('${p}fontItalic', config.fontItalic);
      await prefs.setInt('${p}preloadCount', config.preloadCount);
    } catch (e) {
      LogHelper.error('[配置] 保存单书配置失败', error: e);
    }
  }
}
