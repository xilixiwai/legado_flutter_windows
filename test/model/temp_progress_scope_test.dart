import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/entities/book.dart' as entity;
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/utils/path_utils.dart';
import 'package:legado_windows/utils/window_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late TempProgressManager public;
  late TempProgressManager private;
  late File publicFile;
  late File privateFile;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TempProgressManager.resetAllForTesting();
    dir = await Directory.systemTemp.createTemp('a1-scopes-');
    publicFile = File('${dir.path}/temp_progress.json');
    privateFile = File('${dir.path}/temp_progress_private.json');
    public = TempProgressManager.forTesting(publicFile.path);
    private = TempProgressManager.forTesting(privateFile.path, isPrivate: true);
  });
  tearDown(() async {
    TempProgressManager.resetAllForTesting();
    PathUtils.usePrivateStorage(false);
    await dir.delete(recursive: true);
  });

  Future<void> seed(File file, String book, int chapter) => file.writeAsString(
    jsonEncode({
      book: {'chapterIndex': chapter, 'chapterPos': 7, 'chapterTitle': '标题'},
    }),
  );
  Map<String, dynamic> read(File file) =>
      jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;

  for (final toPrivate in [true, false]) {
    test('${toPrivate ? '公共→私密' : '私密→公共'} 保留两边数据及重启恢复', () async {
      await seed(publicFile, 'public-book', 1);
      await seed(privateFile, 'private-book', 8);
      final old = toPrivate ? public : private;
      final next = toPrivate ? private : public;
      final oldBook = toPrivate ? 'public-book' : 'private-book';
      await old.ensureLoaded();
      await old.saveProgress(oldBook, 9, 23);
      PathUtils.usePrivateStorage(toPrivate);
      await old.persistNow();
      await next.ensureLoaded();
      expect(next.hasProgress(oldBook), isFalse);
      public.resetForTesting();
      private.resetForTesting();
      await public.ensureLoaded();
      await private.ensureLoaded();
      expect(public.hasProgress('private-book'), isFalse);
      expect(private.hasProgress('public-book'), isFalse);
      expect(old.getChapterIndex(oldBook), 9);
      expect(old.getChapterPos(oldBook), 23);
    });

    test('${toPrivate ? '公共' : '私密'}空内存不能删除目标进度文件', () async {
      final old = toPrivate ? public : private;
      final targetFile = toPrivate ? privateFile : publicFile;
      await seed(targetFile, 'existing', 4);
      final before = await targetFile.readAsBytes();
      await old.ensureLoaded();
      PathUtils.usePrivateStorage(toPrivate);
      await old.persistNow();
      await (toPrivate ? private : public).ensureLoaded();
      expect(await targetFile.readAsBytes(), before);
    });
  }

  test('保存进行中切换全局路径仍写固定旧文件', () async {
    await seed(privateFile, 'private-book', 8);
    await public.saveProgress('public-book', 1, 2);
    final started = Completer<void>();
    final release = Completer<void>();
    public.beforePersistForTesting = () async {
      started.complete();
      await release.future;
    };
    final writing = public.persistNow();
    await started.future;
    PathUtils.usePrivateStorage(true);
    await private.ensureLoaded();
    release.complete();
    await writing;
    expect(read(publicFile).keys, ['public-book']);
    expect(read(privateFile).keys, ['private-book']);
  });

  test('同一写入期间新增进度及并发 flush 均保存最新快照', () async {
    await public.saveProgress('book', 1, 0);
    final started = Completer<void>();
    final release = Completer<void>();
    public.beforePersistForTesting = () async {
      public.beforePersistForTesting = null;
      started.complete();
      await release.future;
    };
    final first = public.persistNow();
    await started.future;
    await public.saveProgress('book', 2, 3);
    final second = public.persistNow();
    release.complete();
    await Future.wait([first, second]);
    expect(read(publicFile)['book']['chapterIndex'], 2);
    expect(public.diagnosticState['dirty'], isFalse);
  });

  test('旧书架 Provider 的迟到保存仍属于旧作用域', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final provider = BookshelfProvider(db, tempProgress: public);
    await provider.loadBooks();
    await provider.loadGroups();
    await public.ensureLoaded();
    await seed(privateFile, 'same-url', 8);
    await private.ensureLoaded();
    PathUtils.usePrivateStorage(true);
    provider.updateBookProgressSync('same-url', 3, 11, '旧页面');
    await TempProgressManager.persistAll();
    expect(read(publicFile)['same-url']['chapterIndex'], 3);
    expect(read(privateFile)['same-url']['chapterIndex'], 8);
    await Future<void>.delayed(Duration.zero);
    provider.dispose();
    await db.close();
  });

  test('并发读取等待同一次加载，不提前返回空状态', () async {
    await seed(publicFile, 'disk', 4);
    final release = Completer<void>();
    var loads = 0;
    public.beforeLoadForTesting = () async {
      loads++;
      await release.future;
    };
    var secondDone = false;
    final first = public.ensureLoaded();
    final second = public.ensureLoaded().then((_) => secondDone = true);
    await Future<void>.delayed(Duration.zero);
    expect(secondDone, isFalse);
    release.complete();
    await Future.wait([first, second]);
    expect(loads, 1);
    expect(public.getChapterIndex('disk'), 4);
  });

  test('加载进行中的保存不会被磁盘快照覆盖', () async {
    await seed(publicFile, 'book', 1);
    final release = Completer<void>();
    public.beforeLoadForTesting = () => release.future;
    final load = public.ensureLoaded();
    final save = public.saveProgress('book', 5, 7);
    release.complete();
    await Future.wait([load, save]);
    await public.persistNow();
    expect(read(publicFile)['book']['chapterIndex'], 5);
  });

  test('保存失败保留旧文件与 dirty 内存，重试后成功', () async {
    await seed(publicFile, 'book', 1);
    await public.ensureLoaded();
    await public.saveProgress('book', 6, 9);
    final before = await publicFile.readAsBytes();
    public.beforePersistForTesting = () async =>
        throw const FileSystemException('injected');
    await expectLater(public.persistNow(), throwsA(isA<FileSystemException>()));
    expect(await publicFile.readAsBytes(), before);
    expect(public.getChapterIndex('book'), 6);
    expect(public.diagnosticState['dirty'], isTrue);
    public.beforePersistForTesting = null;
    await public.persistNow();
    expect(read(publicFile)['book']['chapterIndex'], 6);
  });

  test('临时文件写入失败不截断既有文件', () async {
    await seed(publicFile, 'book', 1);
    await public.ensureLoaded();
    await public.saveProgress('book', 2, 0);
    await Directory('${publicFile.path}.tmp').create();
    await expectLater(public.persistNow(), throwsA(isA<FileSystemException>()));
    expect(read(publicFile)['book']['chapterIndex'], 1);
    expect(public.getChapterIndex('book'), 2);
    await Directory('${publicFile.path}.tmp').delete();
    await public.persistNow();
    expect(read(publicFile)['book']['chapterIndex'], 2);
  });

  test('目标加载失败不丢失旧进度且原文件可重试', () async {
    await public.saveProgress('old', 5, 0);
    await privateFile.writeAsString('{broken');
    await expectLater(private.ensureLoaded(), throwsFormatException);
    await TempProgressManager.persistAll();
    expect(read(publicFile)['old']['chapterIndex'], 5);
    expect(await privateFile.readAsString(), '{broken');
    await seed(privateFile, 'new', 8);
    await private.ensureLoaded();
    expect(private.getChapterIndex('new'), 8);
  });

  test('入架迁移只清除原作用域，正式进度保持一致', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final dao = BookDao(db);
    await dao.insertOrUpdateEntity(
      entity.Book(bookUrl: 'same-url', name: 'synthetic'),
    );
    await public.saveProgress('same-url', 4, 10, '第四章');
    await private.saveProgress('same-url', 8, 11);
    final progress = public.getProgress('same-url')!;
    // 与详情页同样的 DAO 更新→clear 顺序，切换不改变实例归属。
    PathUtils.usePrivateStorage(true);
    await dao.updateBookProgress(
      'same-url',
      progress['chapterIndex'] as int,
      progress['chapterPos'] as int,
      progress['chapterTitle'] as String?,
    );
    await public.clear('same-url');
    await TempProgressManager.persistAll();
    final saved = await dao.getBookByUrl('same-url');
    expect(saved!.durChapterIndex, 4);
    expect(saved.durChapterPos, 10);
    expect(publicFile.existsSync(), isFalse);
    expect(read(privateFile)['same-url']['chapterIndex'], 8);
    await db.close();
  });

  test('关闭守卫在原预算内保存两个作用域后销毁窗口', () async {
    await public.saveProgress('public', 2, 3);
    await private.saveProgress('private', 7, 8);
    final destroyed = Completer<void>();
    const channel = MethodChannel('window_manager');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'destroy') destroyed.complete();
      return null;
    });
    try {
      WindowUtils.createCloseGuardForTesting().onWindowClose();
      await destroyed.future.timeout(const Duration(seconds: 4));
      expect(read(publicFile)['public']['chapterIndex'], 2);
      expect(read(privateFile)['private']['chapterIndex'], 7);
    } finally {
      messenger.setMockMethodCallHandler(channel, null);
    }
  });

  test('旧页面迟到的防抖保存也写旧文件', () async {
    await public.ensureLoaded();
    await private.ensureLoaded();
    PathUtils.usePrivateStorage(true);
    await public.saveProgress('late', 5, 6);
    await Future<void>.delayed(const Duration(milliseconds: 1150));
    expect(read(publicFile)['late']['chapterIndex'], 5);
    expect(privateFile.existsSync(), isFalse);
  });
}
