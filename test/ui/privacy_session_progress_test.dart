import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/main.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/utils/path_utils.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';

class TestPrivacyMode extends PrivacyModeProvider {
  bool private = false;
  @override
  bool get isPrivateMode => private;
  void change(bool value) {
    private = value;
    notifyListeners();
  }

  @override
  void lock() => change(false);
}

void main() {
  late Directory directory;
  late String oldWorkingDirectory;
  late TestPrivacyMode privacy;
  late TempProgressManager public;
  late TempProgressManager private;
  late AppDatabase publicDb;
  late bool failPrivateOpen;
  final shown = <TempProgressManager>[];

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    TempProgressManager.resetAllForTesting();
    directory = await Directory.systemTemp.createTemp('a1-root-');
    oldWorkingDirectory = Directory.current.path;
    Directory.current = directory;
    PathUtils.init();
    privacy = TestPrivacyMode();
    public = TempProgressManager();
    private = TempProgressManager(isPrivate: true);
    publicDb = AppDatabase.forTesting(NativeDatabase.memory());
    failPrivateOpen = false;
    shown.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), (
          call,
        ) async {
          if (call.method == 'getLanguages' || call.method == 'getVoices') {
            return [];
          }
          return 1;
        });
  });

  tearDown(() async {
    SourceCookieStore.reset();
    TempProgressManager.resetAllForTesting();
    privacy.dispose();
    PathUtils.usePrivateStorage(false);
    Directory.current = oldWorkingDirectory;
    PathUtils.init();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), null);
    await directory.delete(recursive: true);
  });

  Future<void> tick(WidgetTester tester, [int count = 5]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
    }
    await tester.pump();
  }

  Future<void> waitFor(WidgetTester tester, bool Function() ready) async {
    for (var i = 0; i < 100 && !ready(); i++) {
      await tick(tester, 1);
    }
    expect(ready(), isTrue, reason: '等待明确的加载/切换结果，避免依赖固定帧数');
  }

  Future<void> start(WidgetTester tester, {bool waitForReady = true}) async {
    await tester.pumpWidget(
      PrivacySessionRoot(
        privacyMode: privacy,
        startupWatch: Stopwatch()..start(),
        databaseFactoryForTesting: (isPrivate) => isPrivate
            ? AppDatabase.forTesting(
                LazyDatabase(() async {
                  if (failPrivateOpen) {
                    throw StateError('injected database open failure');
                  }
                  return NativeDatabase.memory();
                }),
              )
            : publicDb,
        progressFactoryForTesting: (isPrivate) => isPrivate ? private : public,
        dataScopeBuilderForTesting: (db, progress) {
          shown.add(progress);
          return MaterialApp(
            home: Text(progress.isPrivate ? 'PRIVATE READY' : 'PUBLIC READY'),
          );
        },
      ),
    );
    await tick(tester);
    if (waitForReady) {
      await waitFor(
        tester,
        () => find.text('PUBLIC READY').evaluate().isNotEmpty,
      );
    }
  }

  Future<void> stop(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tick(tester);
  }

  testWidgets('启动加载完成前不展示数据页面', (tester) async {
    final release = Completer<void>();
    public.beforeLoadForTesting = () => release.future;
    await start(tester, waitForReady: false);
    expect(shown, isEmpty);
    release.complete();
    await waitFor(
      tester,
      () => find.text('PUBLIC READY').evaluate().isNotEmpty,
    );
    expect(find.text('PUBLIC READY'), findsOneWidget);
    await stop(tester);
  });

  testWidgets('公共私密双向切换只在目标加载完成后提交路径与页面', (tester) async {
    await start(tester);
    await tester.runAsync(() => public.saveProgress('public', 3, 4));
    final release = Completer<void>();
    private.beforeLoadForTesting = () => release.future;
    privacy.change(true);
    await tick(tester);
    expect(PathUtils.isUsingPrivateStorage, isFalse);
    expect(find.text('PRIVATE READY'), findsNothing);
    release.complete();
    await waitFor(tester, () => PathUtils.isUsingPrivateStorage);
    expect(PathUtils.isUsingPrivateStorage, isTrue);
    expect(find.text('PRIVATE READY'), findsOneWidget);
    await tester.runAsync(() => private.saveProgress('private', 8, 9));
    privacy.change(false);
    await waitFor(tester, () => !PathUtils.isUsingPrivateStorage);
    expect(PathUtils.isUsingPrivateStorage, isFalse);
    expect(find.text('PUBLIC READY'), findsOneWidget);
    expect(public.getChapterIndex('public'), 3);
    expect(private.hasProgress('public'), isFalse);
    await stop(tester);
  });

  testWidgets('连续切换使晚完成的旧加载不能覆盖最终公共作用域', (tester) async {
    await start(tester);
    final release = Completer<void>();
    private.beforeLoadForTesting = () => release.future;
    privacy.change(true);
    await tick(tester);
    privacy.change(false);
    await tick(tester);
    release.complete();
    await tick(tester);
    expect(PathUtils.isUsingPrivateStorage, isFalse);
    expect(identical(shown.last, public), isTrue);
    expect(shown.any((scope) => identical(scope, private)), isFalse);
    await stop(tester);
  });

  testWidgets('公共私密公共私密连续请求最终与最新请求一致', (tester) async {
    await start(tester);
    final release = Completer<void>();
    private.beforeLoadForTesting = () => release.future;
    privacy.change(true);
    await tick(tester);
    privacy.change(false);
    privacy.change(true);
    await tick(tester);
    release.complete();
    await waitFor(tester, () => PathUtils.isUsingPrivateStorage);
    expect(PathUtils.isUsingPrivateStorage, isTrue);
    expect(identical(shown.last, private), isTrue);
    await stop(tester);
  });

  testWidgets('目录准备尚未完成就取消切换时保持公共作用域', (tester) async {
    await start(tester);
    final publicCookies = SourceCookieStore.activate(owner: publicDb)
      ..save('scope.example.test', 'session=public', persist: false);
    privacy.change(true);
    // The first directory await must already have revoked the old owner.
    expect(publicCookies.isActive, isFalse);
    expect(
      SourceCookieStore.cookieForUrl('https://scope.example.test'),
      isNull,
    );
    // 两次通知之间没有帧或 await，覆盖首次异步目录准备之前的窗口。
    privacy.change(false);
    await tick(tester, 25);
    expect(privacy.isPrivateMode, isFalse);
    expect(PathUtils.isUsingPrivateStorage, isFalse);
    expect(find.text('PUBLIC READY'), findsOneWidget);
    expect(shown.any((scope) => identical(scope, private)), isFalse);
    final resumedCookies = SourceCookieStore.activate(owner: publicDb);
    publicCookies.save('scope.example.test', 'session=late');
    expect(resumedCookies.cookieForUrl('https://scope.example.test'), isNull);
    await stop(tester);
    expect(resumedCookies.isActive, isFalse);
  });

  testWidgets('旧写入阻塞时切换等待，失败保留内存并回退公共页面', (tester) async {
    await start(tester);
    await tester.runAsync(() => public.saveProgress('unsaved', 6, 7));
    final release = Completer<void>();
    public.beforePersistForTesting = () async {
      await release.future;
      throw const FileSystemException('injected write failure');
    };
    privacy.change(true);
    await tick(tester);
    expect(find.text('PRIVATE READY'), findsNothing);
    release.complete();
    await tick(tester);
    expect(find.text('PUBLIC READY'), findsOneWidget);
    expect(privacy.isPrivateMode, isFalse);
    expect(public.getChapterIndex('unsaved'), 6);
    expect(public.diagnosticState['dirty'], isTrue);
    public.beforePersistForTesting = null;
    await tester.runAsync(() => public.persistNow());
    await stop(tester);
  });

  testWidgets('目标数据库打开失败不提交作用域且旧未保存进度仍在', (tester) async {
    await start(tester);
    await tester.runAsync(() => public.saveProgress('unsaved', 5, 6));
    failPrivateOpen = true;
    privacy.change(true);
    await waitFor(tester, () => !privacy.isPrivateMode);
    expect(find.text('PUBLIC READY'), findsOneWidget);
    expect(PathUtils.isUsingPrivateStorage, isFalse);
    expect(privacy.isPrivateMode, isFalse);
    expect(public.getChapterIndex('unsaved'), 5);
    expect(
      File('${directory.path}/data/temp_progress.json').readAsStringSync(),
      contains('unsaved'),
    );
    await stop(tester);
  });

  testWidgets('数据库已打开但目标进度加载失败时原文件不变且可重试', (tester) async {
    await start(tester);
    final file = File('${directory.path}/data/temp_progress_private.json');
    await tester.runAsync(() async {
      await file.parent.create(recursive: true);
      await file.writeAsString('{broken');
    });
    privacy.change(true);
    await waitFor(tester, () => !privacy.isPrivateMode);
    expect(find.text('PUBLIC READY'), findsOneWidget);
    expect(PathUtils.isUsingPrivateStorage, isFalse);
    expect(file.readAsStringSync(), '{broken');
    await tester.runAsync(
      () => file.writeAsString('{"restored":{"chapterIndex":8}}'),
    );
    privacy.change(true);
    await waitFor(tester, () => PathUtils.isUsingPrivateStorage);
    expect(find.text('PRIVATE READY'), findsOneWidget);
    expect(private.getChapterIndex('restored'), 8);
    await stop(tester);
  });

  testWidgets('退出私密作用域保存失败时隐藏旧私密页面，重试后退出', (tester) async {
    await start(tester);
    privacy.change(true);
    await waitFor(tester, () => PathUtils.isUsingPrivateStorage);
    await tester.runAsync(() => private.saveProgress('unsaved-private', 8, 2));
    private.beforePersistForTesting = () async =>
        throw const FileSystemException('injected write failure');
    privacy.change(false);
    await tick(tester);
    expect(find.text('PRIVATE READY'), findsNothing);
    expect(find.text('PUBLIC READY'), findsNothing);
    expect(find.text('重试'), findsOneWidget);
    expect(private.getChapterIndex('unsaved-private'), 8);
    private.beforePersistForTesting = null;
    await tester.tap(find.text('重试'));
    await waitFor(tester, () => !PathUtils.isUsingPrivateStorage);
    expect(find.text('PUBLIC READY'), findsOneWidget);
    expect(PathUtils.isUsingPrivateStorage, isFalse);
    await stop(tester);
  });
}
