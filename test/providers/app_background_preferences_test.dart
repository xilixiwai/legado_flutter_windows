import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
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
  }) : super.withData({});

  final String blockedKey;
  final int blockedWriteCount;
  final Set<int> failedWrites;
  final Set<int> throwingWrites;
  final List<_DelayedWrite> writes = [];
  final List<(int, Completer<void>)> _writeWaiters = [];

  Future<void> waitForWrites(int count) async {
    if (writes.length >= count) return;
    final waiter = Completer<void>();
    _writeWaiters.add((count, waiter));
    await waiter.future.timeout(const Duration(seconds: 2));
    return waitForWrites(count);
  }

  void releaseWrite(int index) {
    final write = writes[index];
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
      if (writes.length >= count && !waiter.isCompleted) {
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

  test('主题与应用背景只写自己的键，不改写正文和其他偏好', () async {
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
    after.remove('app_visual_profile');
    after.remove('app_background_preferences_v1');
    expect(after, before);
    expect(provider.globalConfig, same(readerBefore));
    expect(provider.isNightMode, isTrue);
    expect(provider.globalConfig.backgroundImagePath, 'reader-paper.png');
    expect(provider.globalConfig.backgroundColor, const Color(0xFFF6ECD5));
    expect(provider.globalConfig.fontSize, 23);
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
