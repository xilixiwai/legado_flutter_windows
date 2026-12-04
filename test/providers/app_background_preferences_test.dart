import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/theme/app_background_config.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
// The test store is exposed by shared_preferences_platform_interface, which is
// intentionally kept a transitive dependency of the application.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

class _DelayedWrite {
  _DelayedWrite(this.key, this.value, {required this.blocked});

  final String key;
  final Object value;
  final bool blocked;
  final release = Completer<void>();
}

class _DelayedAppearanceStore extends InMemorySharedPreferencesStore {
  _DelayedAppearanceStore({
    required this.blockedKey,
    required this.blockedWriteCount,
    this.failedWrites = const {},
    this.throwingWrites = const {},
    Map<String, Object> data = const {},
  }) : super.withData(data);

  final String blockedKey;
  final int blockedWriteCount;
  final Set<int> failedWrites;
  final Set<int> throwingWrites;
  final List<_DelayedWrite> writes = [];
  final List<(int, Completer<void>)> _writeWaiters = [];

  List<_DelayedWrite> get watchedWrites =>
      writes.where((write) => write.key == blockedKey).toList();

  Future<void> waitForWrites(int count) async {
    if (watchedWrites.length >= count) return;
    final waiter = Completer<void>();
    _writeWaiters.add((count, waiter));
    await waiter.future.timeout(const Duration(seconds: 2));
    return waitForWrites(count);
  }

  void releaseWrite(int index) {
    final write = watchedWrites[index];
    if (write.blocked && !write.release.isCompleted) {
      write.release.complete();
    }
  }

  void releaseAll() {
    for (final write in writes) {
      if (write.blocked && !write.release.isCompleted) {
        write.release.complete();
      }
    }
  }

  void _wakeWriteWaiters() {
    for (final (count, waiter) in _writeWaiters.toList()) {
      if (watchedWrites.length >= count && !waiter.isCompleted) {
        waiter.complete();
        _writeWaiters.remove((count, waiter));
      }
    }
  }

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    final attempt = writes.where((write) => write.key == key).length;
    final blocked = key == blockedKey && attempt < blockedWriteCount;
    final write = _DelayedWrite(key, value, blocked: blocked);
    writes.add(write);
    _wakeWriteWaiters();
    if (blocked) await write.release.future;
    if (key == blockedKey && throwingWrites.contains(attempt)) {
      throw StateError('Injected preference I/O failure');
    }
    if (key == blockedKey && failedWrites.contains(attempt)) return false;
    return super.setValue(valueType, key, value);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ReadConfigProvider.clearAppearancePreload();
  });
  tearDown(ReadConfigProvider.clearAppearancePreload);

  Future<Map<String, Object?>> preferences() async {
    final prefs = await SharedPreferences.getInstance();
    return {for (final key in prefs.getKeys()) key: prefs.get(key)};
  }

  List<Object?> layoutOf(ReadConfig config) => [
    config.indentSource,
    config.lineHeightSource,
    config.paragraphSpacingSource,
    config.fontSize,
    config.lineHeight,
    config.paragraphSpacing,
    config.letterSpacing,
    config.fontFamily,
    config.pagePaddingHorizontal,
    config.pagePaddingVertical,
    config.enableJustify,
    config.enableIndent,
    config.rememberPosition,
    config.showNightModeColors,
    config.flipStyle,
    config.progressDisplay,
    config.enableTextStyles,
    config.fontBold,
    config.fontItalic,
    config.preloadCount,
  ];

  test('切入Moon仅带入内置图及可读配色，不重写排版、单书和其他偏好', () async {
    SharedPreferences.setMockInitialValues({
      'night_mode': true,
      'config_bg_image_path': 'reader-paper.png',
      'config_bg_image_opacity': .12,
      'config_background_color': 0xFFF6ECD5,
      'config_font_size': 23.0,
      'book_cfg_example_fontSize': 27.0,
      'book_cfg_example_bgImage': 'book-paper.png',
      'temporary_progress': '{"chapter":8,"page":4}',
      'user_custom_flag': true,
    });
    final before = await preferences();
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await provider.load();
    final readerBefore = provider.globalConfig;

    await provider.setAppVisualProfile(AppVisualProfile.moonHiddenSea);
    await provider.setAppBackground(
      provider.appBackground.copyWith(
        userImagePath: 'D:/壁纸/自选.jpg',
        fit: AppBackgroundFit.contain,
        dim: .35,
      ),
    );

    final after = await preferences();
    final picture = provider.appBackgroundCatalog.background('moon_lake').asset;
    expect(after.remove('app_visual_profile'), 'moonHiddenSea');
    after.remove('app_background_preferences_v1');
    expect(after.remove('config_bg_image_path'), picture);
    expect(after.remove('config_bg_image_opacity'), 1.0);
    expect(after.remove('config_background_color'), 0);
    expect(after.remove('config_text_color'), before['config_text_color']);
    for (final key in [
      'config_bg_image_path',
      'config_bg_image_opacity',
      'config_background_color',
    ]) {
      before.remove(key);
    }
    expect(after, before);
    expect(layoutOf(provider.globalConfig), layoutOf(readerBefore));
    expect(provider.isNightMode, isTrue);
    expect(provider.globalConfig.showNightModeColors, isTrue);
    expect(provider.globalConfig.backgroundImagePath, picture);
    expect(provider.globalConfig.backgroundColor, Colors.transparent);
    expect(provider.globalConfig.effectiveBackgroundImageOpacity, 1);
    expect(provider.globalConfig.fontSize, 23);
  });

  test('自选图只复制图片身份，重启和同主题、明暗、应用换图不覆盖阅读自定义', () async {
    SharedPreferences.setMockInitialValues({'config_text_color': 0xFF192B42});
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await provider.load();
    await provider.setAppBackground(
      provider.appBackground.copyWith(
        userImagePath: 'E:/图库/选择时的图.png',
        fit: AppBackgroundFit.contain,
        dim: .4,
      ),
    );
    final layout = layoutOf(provider.globalConfig);
    await provider.setAppVisualProfile(AppVisualProfile.moonHiddenSea);
    expect(provider.globalConfig.backgroundImagePath, 'E:/图库/选择时的图.png');
    expect(provider.globalConfig.backgroundColor, Colors.transparent);
    expect(provider.globalConfig.backgroundImageOpacity, 1);
    expect(provider.globalConfig.textColor, const Color(0xFF192B42));
    expect(layoutOf(provider.globalConfig), layout);

    await provider.updateGlobalConfig(
      provider.globalConfig.copyWith(
        backgroundImagePath: 'E:/图库/阅读自定义.png',
        backgroundColor: const Color(0xFFF6ECD5),
        backgroundImageOpacity: .3,
        textColor: const Color(0xFF352A1E),
      ),
    );
    final customized = provider.globalConfig;
    await provider.setAppVisualProfile(AppVisualProfile.moonHiddenSea);
    await provider.setAppDarkMode(true);
    await provider.setAppBackground(
      provider.appBackground.copyWith(userImagePath: 'E:/图库/应用后来换图.png'),
    );
    expect(provider.globalConfig, same(customized));
    final restored = ReadConfigProvider();
    addTearDown(restored.dispose);
    await restored.load();
    expect(restored.globalConfig.backgroundImagePath, 'E:/图库/阅读自定义.png');
    expect(restored.globalConfig.backgroundImageOpacity, .3);
    expect(restored.globalConfig.backgroundColor, const Color(0xFFF6ECD5));
    expect(restored.globalConfig.textColor, const Color(0xFF352A1E));

    await restored.setAppVisualProfile(AppVisualProfile.quietLibrary);
    expect(restored.globalConfig.backgroundImagePath, 'E:/图库/阅读自定义.png');
    await restored.setAppVisualProfile(AppVisualProfile.moonHiddenSea);
    expect(restored.globalConfig.backgroundImagePath, 'E:/图库/应用后来换图.png');
    expect(restored.globalConfig.textColor, const Color(0xFF352A1E));
  });

  test('切入Moon保留单书选择及正文夜间，退出夜间后显示保存背景', () async {
    final bookPrefix = 'book_cfg_${'book-one'.hashCode.toRadixString(36)}_';
    final bookValues = <String, Object>{
      '${bookPrefix}bgImage': 'book-only.png',
      '${bookPrefix}backgroundColor': 0xFFE1F1E1,
      '${bookPrefix}fontSize': 29.0,
    };
    SharedPreferences.setMockInitialValues({
      'use_global_config': false,
      'night_mode': true,
      ...bookValues,
    });
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await provider.load();
    await provider.setAppVisualProfile(AppVisualProfile.moonHiddenSea);
    expect(provider.useGlobalConfig, isFalse);
    expect(provider.isNightMode, isTrue);
    expect(
      provider.globalConfig.effectiveBackgroundColor,
      isNot(Colors.transparent),
    );
    final book = await provider.getBookConfig('book-one');
    expect(book.backgroundImagePath, 'book-only.png');
    expect(book.backgroundColor, const Color(0xFFE1F1E1));
    expect(book.fontSize, 29);
    expect(book.showNightModeColors, isTrue);
    final prefs = await preferences();
    for (final entry in bookValues.entries) {
      expect(prefs[entry.key], entry.value);
    }
    final path = provider.globalConfig.backgroundImagePath;
    await provider.setNightMode(false);
    expect(provider.globalConfig.backgroundImagePath, path);
    expect(provider.globalConfig.effectiveBackgroundColor, Colors.transparent);
  });

  test('自选图片、显示模式和明暗重启恢复且在首帧前可读', () async {
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await provider.load();
    await provider.setAppVisualProfile(AppVisualProfile.moonHiddenSea);
    final chosen = provider.appBackground.copyWith(
      userImagePath: 'E:/图库/山海.png',
      fit: AppBackgroundFit.fill,
      dim: -.2,
    );
    await provider.setAppBackground(chosen);

    ReadConfigProvider.clearAppearancePreload();
    await ReadConfigProvider.preloadAppearance();
    final restored = ReadConfigProvider();
    addTearDown(restored.dispose);
    expect(restored.appVisualProfile, AppVisualProfile.moonHiddenSea);
    expect(restored.appBackground, chosen, reason: '未等load的首帧已有持久化选择');
    await restored.load();
    expect(restored.appBackground, chosen);
  });

  test('外壳明暗只保存独立键，保持legacy正文夜间与全部其他偏好', () async {
    SharedPreferences.setMockInitialValues({
      'night_mode': true,
      'config_bg_image_path': 'reader-paper.png',
      'config_font_size': 24.0,
      'book_cfg_one_fontSize': 28.0,
      'reading_progress': '{"chapter":7,"page":3}',
      'unknown_other_setting': 'keep',
    });
    final before = await preferences();
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await provider.load();
    expect(provider.isAppDarkMode, isTrue, reason: 'legacy night_mode只读回退');
    final reader = provider.globalConfig;

    await provider.setAppDarkMode(false);
    final after = await preferences();
    expect(after.remove('app_dark_mode'), isFalse);
    expect(after, before);
    expect(provider.isNightMode, isTrue);
    expect(provider.globalConfig, same(reader));
    final immediate = ReadConfigProvider();
    addTearDown(immediate.dispose);
    expect(immediate.isAppDarkMode, isFalse, reason: '首帧快照同步独立外壳明暗');
    expect(immediate.isNightMode, isTrue);
    await immediate.load();
    expect(immediate.isAppDarkMode, isFalse);
    expect(immediate.isNightMode, isTrue);
  });

  test('重叠背景写入按请求顺序保存最后选择，移除后恢复内置背景', () async {
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await provider.load();
    final first = provider.appBackground.copyWith(userImagePath: 'first.png');
    final second = provider.appBackground.copyWith(
      userImagePath: 'second.png',
      fit: AppBackgroundFit.contain,
    );
    await Future.wait([
      provider.setAppBackground(first),
      provider.setAppBackground(second),
    ]);
    final restored = ReadConfigProvider();
    addTearDown(restored.dispose);
    await restored.load();
    expect(restored.appBackground, second);

    await restored.setAppBackground(
      restored.appBackground.copyWith(userImagePath: null),
    );
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('app_background_preferences_v1')!);
    expect(saved['userImagePath'], isNull);
    expect(restored.appBackground.backgroundId, 'moon_lake');
    expect(restored.appBackground.fit, AppBackgroundFit.contain);
  });

  for (final key in [
    'config_bg_image_path',
    'config_bg_image_opacity',
    'config_background_color',
  ]) {
    for (final throws in [false, true]) {
      for (final existing in [false, true]) {
        test(
          '带入背景$key ${throws ? '异常' : 'false'}精确恢复${existing ? '原值' : '缺键'}后可重试',
          () async {
            final original = <String, Object>{
              'flutter.unknown_setting': 'keep',
              if (existing) ...{
                'flutter.app_visual_profile':
                    AppVisualProfile.quietLibrary.name,
                'flutter.config_bg_image_path': 'reader-old.png',
                'flutter.config_bg_image_opacity': .2,
                'flutter.config_background_color': 0xFFF6ECD5,
                'flutter.config_text_color': 0xFF352A1E,
              },
            };
            final store = _DelayedAppearanceStore(
              blockedKey: 'flutter.$key',
              blockedWriteCount: 0,
              failedWrites: throws ? {} : {0},
              throwingWrites: throws ? {0} : {},
              data: original,
            );
            SharedPreferencesStorePlatform.instance = store;
            final provider = ReadConfigProvider();
            addTearDown(provider.dispose);
            await provider.load();
            final previous = provider.globalConfig;
            final previousProfile = provider.appVisualProfile;
            final before = await preferences();
            await expectLater(
              provider.setAppVisualProfile(AppVisualProfile.moonHiddenSea),
              throwsStateError,
            );
            expect(provider.globalConfig, same(previous));
            expect(provider.appVisualProfile, previousProfile);
            expect(await preferences(), before, reason: '内存缓存恢复原值及原缺键');
            expect(await store.getAll(), original, reason: '底层存储也精确恢复');
            await provider.setAppVisualProfile(AppVisualProfile.moonHiddenSea);
            final restored = ReadConfigProvider();
            addTearDown(restored.dispose);
            await restored.load();
            expect(restored.appVisualProfile, AppVisualProfile.moonHiddenSea);
            expect(
              restored.globalConfig.backgroundImagePath,
              provider.appBackgroundCatalog.background('moon_lake').asset,
            );
            expect(restored.globalConfig.backgroundImageOpacity, 1);
          },
        );
      }
    }
  }

  test('恢复原偏好也失败时明确报告，不提交新主题到显示状态', () async {
    final store = _DelayedAppearanceStore(
      blockedKey: 'flutter.config_bg_image_opacity',
      blockedWriteCount: 0,
      failedWrites: {0, 1},
      data: {'flutter.config_bg_image_opacity': .2},
    );
    SharedPreferencesStorePlatform.instance = store;
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await provider.load();
    final before = provider.globalConfig;
    await expectLater(
      provider.setAppVisualProfile(AppVisualProfile.moonHiddenSea),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('恢复原设置也失败'),
        ),
      ),
    );
    expect(provider.appVisualProfile, AppTheme.defaultProfile);
    expect(provider.globalConfig, same(before));
  });

  for (final path in ['reader-custom.png', null]) {
    test('连续主题排队后更晚的${path == null ? '清除' : '自选'}阅读背景优先', () async {
      final store = _DelayedAppearanceStore(
        blockedKey: 'flutter.app_visual_profile',
        blockedWriteCount: 1,
        data: {'flutter.config_bg_image_path': ?path},
      );
      SharedPreferencesStorePlatform.instance = store;
      addTearDown(store.releaseAll);
      final provider = ReadConfigProvider();
      addTearDown(provider.dispose);
      await provider.load();
      final first = provider.setAppVisualProfile(AppVisualProfile.liquid);
      await store.waitForWrites(1);
      final moon = provider.setAppVisualProfile(AppVisualProfile.moonHiddenSea);
      final custom = provider.setBackgroundImagePath(path);
      try {
        store.releaseWrite(0);
        await Future.wait([first, moon, custom]);
      } finally {
        store.releaseAll();
      }
      expect(provider.appVisualProfile, AppVisualProfile.moonHiddenSea);
      expect(provider.globalConfig.backgroundImagePath, path);
      final restored = ReadConfigProvider();
      addTearDown(restored.dispose);
      await restored.load();
      expect(restored.globalConfig.backgroundImagePath, path);
    });
  }

  test('Moon保存挂起时连续改字号和行距，不丢修改或恢复旧背景', () async {
    final store = _DelayedAppearanceStore(
      blockedKey: 'flutter.app_visual_profile',
      blockedWriteCount: 1,
    );
    SharedPreferencesStorePlatform.instance = store;
    addTearDown(store.releaseAll);
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await provider.load();
    final moon = provider.setAppVisualProfile(AppVisualProfile.moonHiddenSea);
    await store.waitForWrites(1);
    final font = provider.updateGlobalConfig(
      provider.globalConfig.copyWith(fontSize: 31),
    );
    expect(provider.globalConfig.fontSize, 31, reason: '保留原有即时编辑语义');
    final spacing = provider.updateGlobalConfig(
      provider.globalConfig.copyWith(lineHeight: 1.9),
    );
    try {
      store.releaseWrite(0);
      await Future.wait([moon, font, spacing]);
    } finally {
      store.releaseAll();
    }
    final restored = ReadConfigProvider();
    addTearDown(restored.dispose);
    await restored.load();
    for (final config in [provider.globalConfig, restored.globalConfig]) {
      expect(config.fontSize, 31);
      expect(config.lineHeight, 1.9);
      expect(
        config.backgroundImagePath,
        provider.appBackgroundCatalog.background('moon_lake').asset,
      );
    }
  });

  test('旧正文保存挂起后切Moon，旧磁盘写入不会覆盖新背景', () async {
    final store = _DelayedAppearanceStore(
      blockedKey: 'flutter.config_bg_image_path',
      blockedWriteCount: 1,
      data: {'flutter.config_bg_image_path': 'old-reader.png'},
    );
    SharedPreferencesStorePlatform.instance = store;
    addTearDown(store.releaseAll);
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await provider.load();
    final oldSave = provider.updateGlobalConfig(
      provider.globalConfig.copyWith(fontSize: 25),
    );
    await store.waitForWrites(1);
    final moon = provider.setAppVisualProfile(AppVisualProfile.moonHiddenSea);
    try {
      store.releaseWrite(0);
      await Future.wait([oldSave, moon]);
    } finally {
      store.releaseAll();
    }
    final restored = ReadConfigProvider();
    addTearDown(restored.dispose);
    await restored.load();
    expect(restored.globalConfig.fontSize, 25);
    expect(
      restored.globalConfig.backgroundImagePath,
      provider.appBackgroundCatalog.background('moon_lake').asset,
    );
  });

  test('首次主题保存挂起时返回原主题，最终磁盘与显示都保留最后选择', () async {
    SharedPreferences.setMockInitialValues({});
    const key = 'flutter.app_visual_profile';
    final store = _DelayedAppearanceStore(
      blockedKey: key,
      blockedWriteCount: 2,
    );
    SharedPreferencesStorePlatform.instance = store;
    addTearDown(store.releaseAll);
    await SharedPreferences.getInstance();

    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await provider.load();
    final original = provider.appVisualProfile;
    final firstWrite = provider.setAppVisualProfile(
      AppVisualProfile.moonHiddenSea,
    );
    await store.waitForWrites(1);
    expect(provider.appVisualProfile, original, reason: '写入未成功前不显示已保存');

    final finalWrite = provider.setAppVisualProfile(original);
    try {
      expect(store.writes, hasLength(1), reason: '第二次选择等待第一次写入');
      store.releaseWrite(0);
      await firstWrite;
      await store.waitForWrites(2);
      expect(provider.appVisualProfile, AppVisualProfile.moonHiddenSea);
      store.releaseWrite(1);
      await finalWrite;
      expect(provider.appVisualProfile, original);
    } finally {
      store.releaseAll();
      await firstWrite.catchError((_) {});
      await finalWrite.catchError((_) {});
    }

    final persisted = await store.getAll();
    expect(persisted[key], original.name);
  });

  for (final darkMode in [false, true]) {
    for (final throws in [false, true]) {
      test(
        '${darkMode ? '明暗' : '主题'}保存${throws ? '异常' : '返回false'}后可以重试并重启恢复',
        () async {
          final store = _DelayedAppearanceStore(
            blockedKey: darkMode
                ? 'flutter.app_dark_mode'
                : 'flutter.app_visual_profile',
            blockedWriteCount: 0,
            failedWrites: throws ? {} : {0},
            throwingWrites: throws ? {0} : {},
          );
          SharedPreferencesStorePlatform.instance = store;
          final provider = ReadConfigProvider();
          addTearDown(provider.dispose);
          await provider.load();
          final original = provider.appVisualProfile;
          final originalDark = provider.isAppDarkMode;
          final reader = provider.globalConfig;
          Future<void> save() => darkMode
              ? provider.setAppDarkMode(!originalDark)
              : provider.setAppVisualProfile(AppVisualProfile.moonHiddenSea);

          await expectLater(save(), throwsStateError);
          expect(provider.appVisualProfile, original);
          expect(provider.isAppDarkMode, originalDark);
          expect(provider.globalConfig, same(reader));
          final firstFrame = ReadConfigProvider();
          addTearDown(firstFrame.dispose);
          expect(firstFrame.appVisualProfile, original);
          expect(firstFrame.isAppDarkMode, originalDark);

          await save();
          await ReadConfigProvider.preloadAppearance();
          final restored = ReadConfigProvider();
          addTearDown(restored.dispose);
          await restored.load();
          expect(
            restored.appVisualProfile,
            darkMode ? original : AppVisualProfile.moonHiddenSea,
          );
          expect(
            restored.isAppDarkMode,
            darkMode ? !originalDark : originalDark,
          );
          final persisted = await store.getAll();
          expect(
            persisted[store.blockedKey],
            darkMode ? !originalDark : AppVisualProfile.moonHiddenSea.name,
          );
        },
      );
    }
  }

  test('正文保存和外壳明暗交错时，旧值不会覆盖用户的新选择', () async {
    final store = _DelayedAppearanceStore(
      blockedKey: 'flutter.app_dark_mode',
      blockedWriteCount: 1,
    );
    SharedPreferencesStorePlatform.instance = store;
    addTearDown(store.releaseAll);
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await provider.load();

    final readerWrite = provider.setNightMode(true);
    await store.waitForWrites(1);
    final shellWrite = provider.setAppDarkMode(true);
    try {
      store.releaseWrite(0);
      await Future.wait([readerWrite, shellWrite]);
    } finally {
      store.releaseAll();
    }
    final persisted = await store.getAll();
    expect(persisted['flutter.app_dark_mode'], isTrue);
    expect(persisted['flutter.night_mode'], isTrue);
    expect(provider.isAppDarkMode, isTrue);
    final restored = ReadConfigProvider();
    addTearDown(restored.dispose);
    await restored.load();
    expect(restored.isAppDarkMode, isTrue);
  });

  for (final (label, key, setAppearance) in [
    (
      '主题',
      'flutter.app_visual_profile',
      (ReadConfigProvider provider) =>
          provider.setAppVisualProfile(AppVisualProfile.moonHiddenSea),
    ),
    (
      '明暗模式',
      'flutter.app_dark_mode',
      (ReadConfigProvider provider) => provider.setAppDarkMode(true),
    ),
  ]) {
    test('$label保存挂起时销毁Provider，写入完成不再通知', () async {
      SharedPreferences.setMockInitialValues({});
      final store = _DelayedAppearanceStore(
        blockedKey: key,
        blockedWriteCount: 1,
      );
      SharedPreferencesStorePlatform.instance = store;
      addTearDown(store.releaseAll);
      await SharedPreferences.getInstance();

      final provider = ReadConfigProvider();
      await provider.load();
      final write = setAppearance(provider);
      await store.waitForWrites(1);
      provider.dispose();
      store.releaseWrite(0);
      await expectLater(write, completes);

      final persisted = await store.getAll();
      expect(persisted[key], label == '主题' ? 'moonHiddenSea' : true);
    });
  }

  for (final saved in [null, 'not-json', '[]', '{"dim":"wrong"}']) {
    test('损坏或缺少应用背景配置安全回退：$saved', () async {
      SharedPreferences.setMockInitialValues({
        'app_background_preferences_v1': ?saved,
        'config_bg_image_path': 'keep-reader.png',
      });
      final before = await preferences();
      final provider = ReadConfigProvider();
      addTearDown(provider.dispose);
      await provider.load();
      expect(provider.appBackground, provider.appBackgroundCatalog.defaults);
      expect(provider.globalConfig.backgroundImagePath, 'keep-reader.png');
      expect(await preferences(), before, reason: '只读加载不得迁移或清理任何偏好');
    });
  }

  test('未知背景和超限明暗归一化，不改变正文背景', () async {
    SharedPreferences.setMockInitialValues({
      'app_background_preferences_v1': jsonEncode({
        'backgroundId': 'removed-asset',
        'userImagePath': '  ',
        'fit': 'removed-mode',
        'dim': 99,
      }),
    });
    final provider = ReadConfigProvider();
    addTearDown(provider.dispose);
    await provider.load();
    expect(provider.appBackground.backgroundId, 'moon_lake');
    expect(provider.appBackground.userImagePath, isNull);
    expect(provider.appBackground.fit, AppBackgroundFit.cover);
    expect(provider.appBackground.dim, .7);
    expect(provider.globalConfig.backgroundImagePath, isNull);
  });

  test('正式manifest确实解析目录与默认设置，后续加背景无需改页面', () {
    final catalog = AppBackgroundCatalog.fromJson({
      'backgrounds': [
        {
          'id': 'first',
          'name': '甲',
          'asset': 'assets/themes/example/a.png',
          'width': 1600,
          'height': 900,
        },
        {
          'id': 'second',
          'name': '乙',
          'asset': 'assets/themes/example/b.png',
          'width': 1600,
          'height': 900,
        },
      ],
      'defaultBackground': 'second',
      'defaultFit': 'contain',
      'defaultDim': .25,
    });
    expect(catalog.backgrounds.length, 2);
    expect(catalog.defaults.backgroundId, 'second');
    expect(catalog.defaults.fit, AppBackgroundFit.contain);
    expect(catalog.defaults.dim, .25);
    expect(catalog.background('missing').id, 'second');
  });
}
