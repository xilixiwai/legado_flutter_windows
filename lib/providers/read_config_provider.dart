import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_constants.dart';
import '../config/ui_appearance.dart';
import '../ui/reader/page_entities/read_config.dart';
import '../ui/reader/page_entities/page_flip_style.dart';
import '../ui/theme/app_theme.dart';
import '../ui/theme/app_background_config.dart';
import '../utils/logger.dart';

class ReadConfigProvider extends ChangeNotifier {
  static const _keyNightMode = 'night_mode';
  static const _keyAppDarkMode = 'app_dark_mode';
  static const _keyAppVisualProfile = 'app_visual_profile';
  static const _keyAppBackground = 'app_background_preferences_v1';
  static const _keyUiAppearance = 'app_ui_appearance_v1';

  // 外观快照预载。Provider 由首帧 build 创建，而 load() 是异步的：
  // 不预载的话，持久化了非默认外观（如 Liquid）的启动和切库首帧
  // 会先按默认外观渲染一次再跳变。快照只在 main() 里同步预读一次，
  // 构造器取它作为初始值；load() 仍是唯一完整读取入口，二者读取同一份键。
  static bool? _preloadedNightMode;
  static bool? _preloadedAppDarkMode;
  static AppVisualProfile? _preloadedProfile;
  static AppBackgroundConfig? _preloadedBackground;
  static UiAppearance _preloadedUiAppearance = const UiAppearance();
  static AppBackgroundCatalog _preloadedBackgroundCatalog =
      AppBackgroundCatalog.fallback;

  /// 首帧前预读外观相关键；失败时保留空快照，回退默认外观。
  static Future<void> preloadAppearance() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _preloadedUiAppearance = _readUiAppearance(prefs);
      _preloadedNightMode = prefs.getBool(_keyNightMode);
      _preloadedAppDarkMode =
          prefs.getBool(_keyAppDarkMode) ?? _preloadedNightMode;
      _preloadedProfile = parseAppVisualProfile(
        prefs.getString(_keyAppVisualProfile),
      );
      _preloadedBackgroundCatalog = await AppBackgroundCatalog.loadBundled();
      _preloadedBackground = _readAppBackground(
        prefs,
        _preloadedBackgroundCatalog,
      );
    } catch (e) {
      LogHelper.error('[配置] 预载外观快照失败', error: e);
    }
  }

  /// 已预载的外观快照；仅供无 Provider 作用域的等待页复用，null 表示未预载。
  static AppVisualProfile? get preloadedProfile => _preloadedProfile;
  static bool? get preloadedIsAppDarkMode => _preloadedAppDarkMode;
  static UiAppearance get preloadedUiAppearance => _preloadedUiAppearance;

  /// 清空预载快照，仅供测试隔离使用。
  static void clearAppearancePreload() {
    _preloadedNightMode = null;
    _preloadedAppDarkMode = null;
    _preloadedProfile = null;
    _preloadedBackground = null;
    _preloadedUiAppearance = const UiAppearance();
    _preloadedBackgroundCatalog = AppBackgroundCatalog.fallback;
  }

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
  static const _keyBackgroundImageOpacity = 'config_bg_image_opacity';
  static const _keyUseThemeBackground = 'config_use_theme_background';
  static const _keyBackgroundImagePresets = 'config_bg_image_presets';
  static const _keyFlipStyle = 'config_flip_style';
  static const _keyProgressDisplay = 'config_progress_display';
  static const _keyEnableTextStyles = 'config_enable_text_styles';
  static const _keyFontBold = 'config_font_bold';
  static const _keyFontItalic = 'config_font_italic';
  static const _keyPreloadCount = 'config_preload_count';
  static const _keyMangaPageMode = 'config_manga_page_mode';
  static const _keyMangaPreloadCount = 'config_manga_preload_count';
  static const _keyMangaAutoPageInterval = 'config_manga_auto_page_interval';

  bool _isDisposed = false;
  bool _isNightMode = false;
  bool _isAppDarkMode = false;
  AppVisualProfile _appVisualProfile = AppTheme.defaultProfile;
  AppBackgroundCatalog _appBackgroundCatalog = AppBackgroundCatalog.fallback;
  AppBackgroundConfig _appBackground = const AppBackgroundConfig();
  Future<void> _appBackgroundWrite = Future<void>.value();
  Future<void>? _appDarkWrite;
  Future<void>? _readerConfigWrite;
  UiAppearance _uiAppearance = const UiAppearance();
  Future<void> _uiAppearanceWrite = Future<void>.value();

  ReadConfigProvider() {
    // 构造时若有预载快照，先按持久化值呈现，消除启动/切库首帧的主题闪变。
    // load() 完成后仍会以完整读取结果为准。
    if (_preloadedProfile != null) {
      _isNightMode = _preloadedNightMode ?? false;
      _isAppDarkMode = _preloadedAppDarkMode ?? _isNightMode;
      _appVisualProfile = _preloadedProfile!;
    }
    _appBackgroundCatalog = _preloadedBackgroundCatalog;
    _appBackground = _preloadedBackground ?? _appBackgroundCatalog.defaults;
    _uiAppearance = _preloadedUiAppearance;
  }

  bool _useGlobalConfig = true;
  ReadConfig _globalConfig = const ReadConfig();
  List<String> _backgroundImagePresets = [];

  // 漫画阅读器配置
  int _mangaPageMode = 0; // 0=垂直滚动, 1=水平翻页
  int _mangaPreloadCount = MangaDefaults.preloadCount;
  int _mangaAutoPageInterval = MangaDefaults.autoPageInterval;

  bool get isNightMode => _isNightMode;
  bool get isAppDarkMode => _isAppDarkMode;
  AppVisualProfile get appVisualProfile => _appVisualProfile;
  AppBackgroundCatalog get appBackgroundCatalog => _appBackgroundCatalog;
  AppBackgroundConfig get appBackground => _appBackground;
  UiAppearance get uiAppearance => _uiAppearance;
  bool get useGlobalConfig => _useGlobalConfig;
  ReadConfig get globalConfig => _globalConfig;
  List<String> get backgroundImagePresets =>
      List.unmodifiable(_backgroundImagePresets);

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

  List<String> _normalizeImagePresets(List<String>? paths) {
    final result = <String>[];
    for (final path in paths ?? const <String>[]) {
      final trimmed = path.trim();
      if (trimmed.isEmpty || result.contains(trimmed)) continue;
      result.add(trimmed);
    }
    return result;
  }

  bool _mergeBackgroundImagePreset(String? path) {
    final normalizedPath = path == null || path.trim().isEmpty
        ? null
        : path.trim();
    if (normalizedPath == null ||
        _backgroundImagePresets.contains(normalizedPath)) {
      return false;
    }
    _backgroundImagePresets = [..._backgroundImagePresets, normalizedPath];
    return true;
  }

  Future<void> _saveBackgroundImagePresets(SharedPreferences prefs) async {
    await prefs.setStringList(
      _keyBackgroundImagePresets,
      _normalizeImagePresets(_backgroundImagePresets),
    );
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
      // 旧用户保留原外壳显示；只读加载不迁移、也不覆盖已有正文偏好。
      _isAppDarkMode = prefs.getBool(_keyAppDarkMode) ?? _isNightMode;
      _appVisualProfile = _parseAppVisualProfile(
        prefs.getString(_keyAppVisualProfile),
      );
      _appBackgroundCatalog = await AppBackgroundCatalog.loadBundled();
      _appBackground = _readAppBackground(prefs, _appBackgroundCatalog);
      _uiAppearance = _readUiAppearance(prefs);
      _useGlobalConfig = prefs.getBool(_keyUseGlobalConfig) ?? true;
      _backgroundImagePresets = _normalizeImagePresets(
        prefs.getStringList(_keyBackgroundImagePresets),
      );
      _globalConfig = ReadConfig(
        indentSource: ParagraphStyleSource.parse(
          prefs.getString('config_indent_source'),
        ),
        lineHeightSource: ParagraphStyleSource.parse(
          prefs.getString('config_line_height_source'),
        ),
        paragraphSpacingSource: ParagraphStyleSource.parse(
          prefs.getString('config_paragraph_spacing_source'),
        ),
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
        backgroundImageOpacity:
            prefs.getDouble(_keyBackgroundImageOpacity) ??
            ReaderDefaults.backgroundImageOpacity,
        useThemeBackground: prefs.getBool(_keyUseThemeBackground),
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
          (prefs.getInt(_keyMangaPreloadCount) ?? MangaDefaults.preloadCount)
              .clamp(0, 20)
              .toInt();
      _mangaAutoPageInterval =
          prefs.getInt(_keyMangaAutoPageInterval) ??
          MangaDefaults.autoPageInterval;
      LogHelper.info(
        '[配置] 加载全局设置完成，夜间模式: $_isNightMode, '
        '应用外观: ${_appVisualProfile.name}',
      );
      // Provider 由首帧 build 创建，延后通知可避免在构建阶段刷新祖先。
      await Future<void>.delayed(Duration.zero);
      if (!_isDisposed) notifyListeners();
    } catch (e) {
      LogHelper.error('[配置] 加载设置失败', error: e);
    }
  }

  Future<void> _serializeReaderWrite(Future<void> Function() save) {
    final write = _readerConfigWrite?.then((_) => save()) ?? save();
    _readerConfigWrite = write.catchError((Object error, StackTrace stack) {
      LogHelper.error('[配置] 保存阅读设置或应用外观失败', error: error, stackTrace: stack);
    });
    return write;
  }

  Future<void> _save() => _serializeReaderWrite(_saveCurrentConfig);

  Future<void> _saveCurrentConfig() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Freeze the legacy shell fallback before saving a different reader
      // night mode. Share the shell queue so this cannot undo a user choice.
      await _saveAppDarkMode();
      await prefs.setBool(_keyNightMode, _isNightMode);
      await prefs.setBool(_keyUseGlobalConfig, _useGlobalConfig);
      await prefs.setDouble(_keyFontSize, _globalConfig.fontSize);
      await prefs.setDouble(_keyLineHeight, _globalConfig.lineHeight);
      await prefs.setString(
        'config_indent_source',
        _globalConfig.indentSource.name,
      );
      await prefs.setString(
        'config_line_height_source',
        _globalConfig.lineHeightSource.name,
      );
      await prefs.setString(
        'config_paragraph_spacing_source',
        _globalConfig.paragraphSpacingSource.name,
      );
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
      await prefs.setDouble(
        _keyBackgroundImageOpacity,
        _globalConfig.effectiveBackgroundImageOpacity,
      );
      final useThemeBackground = _globalConfig.useThemeBackground;
      if (useThemeBackground != null) {
        await prefs.setBool(_keyUseThemeBackground, useThemeBackground);
      }
      await _saveBackgroundImagePresets(prefs);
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

  AppVisualProfile _parseAppVisualProfile(String? value) {
    return parseAppVisualProfile(value);
  }

  /// 解析持久化的外观名；无法识别（含 null、空值、旧包删除的外观）一律
  /// 回退默认方案「静水书房 B」，不抛错、不写入。
  static AppVisualProfile parseAppVisualProfile(String? value) {
    for (final profile in AppVisualProfile.values) {
      if (profile.name == value) return profile;
    }
    return AppTheme.defaultProfile;
  }

  Future<void> setAppVisualProfile(AppVisualProfile profile) {
    // Capture the picture the user sees when making this selection. Reader
    // cover/opacity remain independent of application fit and dim settings.
    final picture =
        _appBackground.userImagePath ??
        _appBackgroundCatalog.background(_appBackground.backgroundId).asset;
    // Enqueue at the time of the request, including consecutive selections,
    // so a later reader adjustment always follows the theme's initial copy.
    return _serializeReaderWrite(() async {
      if (_appVisualProfile == profile) return;
      final prefs = await SharedPreferences.getInstance();
      final updates = <String, Object>{
        _keyAppVisualProfile: profile.name,
        if (profile == AppVisualProfile.moonHiddenSea) ...{
          _keyBackgroundImagePath: picture,
          _keyBackgroundImageOpacity: 1.0,
          _keyBackgroundColor: 0x00000000,
          _keyUseThemeBackground: true,
        },
      };
      final previous = {for (final key in updates.keys) key: prefs.get(key)};
      final attempted = <String>[];
      Future<void> write(String key, Object? value) async {
        final bool saved;
        if (value == null) {
          saved = await prefs.remove(key);
        } else if (value is String) {
          saved = await prefs.setString(key, value);
        } else if (value is double) {
          saved = await prefs.setDouble(key, value);
        } else if (value is bool) {
          saved = await prefs.setBool(key, value);
        } else {
          saved = await prefs.setInt(key, value as int);
        }
        if (!saved) throw StateError('保存应用外观或阅读背景失败：$key');
      }

      try {
        for (final entry in updates.entries) {
          attempted.add(entry.key);
          await write(entry.key, entry.value);
        }
      } catch (error, stack) {
        Object? rollbackError;
        for (final key in attempted.reversed) {
          try {
            await write(key, previous[key]);
          } catch (failure) {
            rollbackError ??= failure;
          }
        }
        if (rollbackError != null) {
          throw StateError('外观保存失败，恢复原设置也失败：$rollbackError');
        }
        Error.throwWithStackTrace(error, stack);
      }
      if (profile == AppVisualProfile.moonHiddenSea) {
        _globalConfig = _globalConfig.copyWith(
          backgroundImagePath: picture,
          backgroundImageOpacity: 1,
          backgroundColor: const Color(0x00000000),
          useThemeBackground: true,
        );
      }
      _appVisualProfile = profile;
      _preloadedProfile = profile;
      _preloadedAppDarkMode = _isAppDarkMode;
      _preloadedNightMode = _isNightMode;
      if (!_isDisposed) notifyListeners();
    });
  }

  static AppBackgroundConfig _readAppBackground(
    SharedPreferences prefs,
    AppBackgroundCatalog catalog,
  ) {
    try {
      return catalog.readPreference(prefs.getString(_keyAppBackground));
    } catch (_) {
      return catalog.defaults;
    }
  }

  static UiAppearance _readUiAppearance(SharedPreferences prefs) {
    try {
      final raw = prefs.get(_keyUiAppearance);
      final value = jsonDecode(raw is String ? raw : '{}');
      return value is Map<String, dynamic>
          ? UiAppearance.fromJson(value)
          : const UiAppearance();
    } on FormatException {
      return const UiAppearance();
    }
  }

  /// Serialize independent slider updates against the latest saved values.
  Future<void> setUiAppearance({double? panelOpacity, bool reset = false}) {
    final write = _uiAppearanceWrite.then((_) async {
      final next = reset
          ? const UiAppearance()
          : _uiAppearance.copyWith(panelOpacity: panelOpacity);
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(_keyUiAppearance, jsonEncode(next.toJson()))) {
        throw StateError('保存界面透明度失败');
      }
      _uiAppearance = next;
      _preloadedUiAppearance = next;
      if (!_isDisposed) notifyListeners();
    });
    _uiAppearanceWrite = write.catchError((Object error, StackTrace stack) {
      LogHelper.error('[配置] 保存界面透明度失败', error: error, stackTrace: stack);
    });
    return write;
  }

  /// Writes only application decoration. It never rewrites reader/book settings.
  /// Serialize changes so a late disk write cannot replace a newer selection.
  Future<void> setAppBackground(AppBackgroundConfig config) {
    final next = _appBackgroundCatalog.normalize(config);
    final write = _appBackgroundWrite.then((_) async {
      if (next == _appBackground) return;
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setString(
        _keyAppBackground,
        jsonEncode(next.toJson()),
      );
      if (!saved) throw StateError('保存应用背景失败');
      _appBackground = next;
      _preloadedBackground = next;
      _preloadedBackgroundCatalog = _appBackgroundCatalog;
      if (!_isDisposed) notifyListeners();
    });
    _appBackgroundWrite = write.catchError((Object error, StackTrace stack) {
      LogHelper.error('[配置] 保存应用背景失败', error: error, stackTrace: stack);
    });
    return write;
  }

  /// 外壳明暗独立于正文；正文夜间开关仍使用历史 night_mode。
  Future<void> setAppDarkMode(bool value) => _saveAppDarkMode(value);

  Future<void> _saveAppDarkMode([bool? selected]) {
    Future<void> save() async {
      if (selected != null && _isAppDarkMode == selected) return;
      final value = selected ?? _isAppDarkMode;
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setBool(_keyAppDarkMode, value);
      if (!saved) throw StateError('保存应用明暗模式失败');
      _isAppDarkMode = value;
      _preloadedAppDarkMode = value;
      _preloadedProfile = _appVisualProfile;
      _preloadedNightMode = _isNightMode;
      if (selected != null && !_isDisposed) notifyListeners();
    }

    final write = _appDarkWrite?.then((_) => save()) ?? save();
    _appDarkWrite = write.catchError((Object error, StackTrace stack) {
      LogHelper.error('[配置] 保存应用明暗模式失败', error: error, stackTrace: stack);
    });
    return write;
  }

  /// 切换正文夜间模式
  Future<void> toggleNightMode() async {
    _isNightMode = !_isNightMode;
    _globalConfig = _globalConfig.copyWith(showNightModeColors: _isNightMode);
    await _save();
    notifyListeners();
  }

  /// 设置正文夜间模式，不改变应用外壳。
  Future<void> setNightMode(bool value) async {
    if (_isNightMode == value) return;
    _isNightMode = value;
    _globalConfig = _globalConfig.copyWith(showNightModeColors: value);
    await _save();
    notifyListeners();
  }

  /// 更新全局默认配置
  Future<void> updateGlobalConfig(ReadConfig config) {
    final previous = _globalConfig;
    final backgroundEdited =
        config.backgroundColor != previous.backgroundColor ||
        config.backgroundImagePath != previous.backgroundImagePath ||
        config.backgroundImageOpacity != previous.backgroundImageOpacity;
    final useThemeBackground = backgroundEdited
        ? false
        : config.useThemeBackground;
    // Keep the existing synchronous copyWith editing contract. A queued theme
    // may still be saving, so only replay the reader fields actually edited
    // here; a font-only adjustment must not restore a stale background.
    _globalConfig = config.copyWith(
      showNightModeColors: _isNightMode,
      useThemeBackground: useThemeBackground,
    );
    return _serializeReaderWrite(() async {
      _globalConfig = _globalConfig.copyWith(
        useThemeBackground:
            backgroundEdited ||
                useThemeBackground != previous.useThemeBackground
            ? useThemeBackground
            : null,
        backgroundColor: config.backgroundColor != previous.backgroundColor
            ? config.backgroundColor
            : null,
        backgroundImageOpacity:
            config.backgroundImageOpacity != previous.backgroundImageOpacity
            ? config.backgroundImageOpacity
            : null,
        textColor: config.textColor != previous.textColor
            ? config.textColor
            : null,
      );
      if (config.backgroundImagePath != previous.backgroundImagePath) {
        _globalConfig = _globalConfig.copyWith(
          backgroundImagePath: config.backgroundImagePath,
        );
      }
      await _saveCurrentConfig();
      if (!_isDisposed) notifyListeners();
    });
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
  Future<void> setBackgroundImagePath(String? path) {
    final normalizedPath = path == null || path.trim().isEmpty ? null : path;
    _mergeBackgroundImagePreset(normalizedPath);
    _globalConfig = _globalConfig.copyWith(
      backgroundImagePath: normalizedPath,
      useThemeBackground: false,
    );
    return _serializeReaderWrite(() async {
      // This explicit choice includes clearing an already-empty path while a
      // theme selection is pending, so it must replay even when unchanged.
      _globalConfig = _globalConfig.copyWith(
        backgroundImagePath: normalizedPath,
        useThemeBackground: false,
      );
      await _saveCurrentConfig();
      if (!_isDisposed) notifyListeners();
    });
  }

  /// 清除背景图片
  Future<void> clearBackgroundImage() async {
    await setBackgroundImagePath(null);
  }

  Future<void> addBackgroundImagePreset(String path) async {
    if (!_mergeBackgroundImagePreset(path)) return;
    final prefs = await SharedPreferences.getInstance();
    await _saveBackgroundImagePresets(prefs);
    notifyListeners();
  }

  Future<void> removeBackgroundImagePreset(String path) async {
    final normalizedPath = path.trim();
    if (normalizedPath.isEmpty) return;
    final next = _backgroundImagePresets
        .where((preset) => preset != normalizedPath)
        .toList();
    if (next.length == _backgroundImagePresets.length) return;
    _backgroundImagePresets = next;
    final prefs = await SharedPreferences.getInstance();
    await _saveBackgroundImagePresets(prefs);
    notifyListeners();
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
    final nextCount = count.clamp(0, 20).toInt();
    if (_mangaPreloadCount == nextCount) return;
    _mangaPreloadCount = nextCount;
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
        indentSource: ParagraphStyleSource.parse(
          prefs.getString('${p}indentSource'),
        ),
        lineHeightSource: ParagraphStyleSource.parse(
          prefs.getString('${p}lineHeightSource'),
        ),
        paragraphSpacingSource: ParagraphStyleSource.parse(
          prefs.getString('${p}paragraphSpacingSource'),
        ),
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
        backgroundImageOpacity:
            prefs.getDouble('${p}bgImageOpacity') ??
            ReaderDefaults.backgroundImageOpacity,
        useThemeBackground: prefs.getBool('${p}useThemeBackground'),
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
      await prefs.setString('${p}indentSource', config.indentSource.name);
      await prefs.setString(
        '${p}lineHeightSource',
        config.lineHeightSource.name,
      );
      await prefs.setString(
        '${p}paragraphSpacingSource',
        config.paragraphSpacingSource.name,
      );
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
      _mergeBackgroundImagePreset(config.backgroundImagePath);
      await prefs.setDouble(
        '${p}bgImageOpacity',
        config.effectiveBackgroundImageOpacity,
      );
      if (config.useThemeBackground != null) {
        await prefs.setBool(
          '${p}useThemeBackground',
          config.useThemeBackground!,
        );
      }
      await _saveBackgroundImagePresets(prefs);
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

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
