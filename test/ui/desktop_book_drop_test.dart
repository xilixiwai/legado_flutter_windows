import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/ui/bookshelf/desktop_book_drop.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('legado/book_drop');
  const codec = StandardMethodCodec();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory dir;
  late AppDatabase database;
  late BookshelfProvider provider;
  late TempProgressManager progress;
  late List<String> messages;
  late List<bool> enabled;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('book-drop-');
    database = AppDatabase.forTesting(NativeDatabase.memory());
    progress = TempProgressManager.forTesting('${dir.path}/progress.json');
    await progress.ensureLoaded();
    provider = BookshelfProvider(database, tempProgress: progress);
    messages = [];
    enabled = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'setEnabled');
      enabled.add(call.arguments as bool);
      return null;
    });
  });

  tearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    provider.dispose();
    progress.resetForTesting();
    await database.close();
    await dir.delete(recursive: true);
  });

  Future<void> open(
    WidgetTester tester, {
    Future<(int, int)> Function(List<File>)? importer,
    Key? key,
  }) => tester.pumpWidget(
    DesktopBookDrop(
      key: key,
      importFiles: importer ?? provider.batchImportFiles,
      isImporting: () => provider.isImporting,
      onMessage: messages.add,
      child: const MaterialApp(home: Scaffold(body: Text('书架'))),
    ),
  );

  Future<void> drop(WidgetTester tester, Object paths) async {
    await tester.runAsync(() async {
      final done = Completer<void>();
      await messenger.handlePlatformMessage(
        channel.name,
        codec.encodeMethodCall(MethodCall('filesDropped', paths)),
        (reply) {
          if (reply != null) codec.decodeEnvelope(reply);
          done.complete();
        },
      );
      await done.future;
    });
    await tester.pump();
  }

  Future<File> file(String name, [String content = '第一章\n正文']) async {
    final value = File('${dir.path}/$name');
    value.writeAsStringSync(content);
    return value;
  }

  Future<List<Book>> savedBooks(WidgetTester tester) async =>
      (await tester.runAsync(() => database.select(database.books).get()))!;

  group('Windows file drop', () {
    testWidgets('单文件拖入走现有元数据和书架刷新流程', (tester) async {
      final book = await file('书名-作者.txt');
      await open(tester);
      await drop(tester, [book.path]);
      final saved = (await savedBooks(tester)).single;
      expect(saved.name, '书名');
      expect(saved.author, '作者');
      expect(saved.bookUrl, 'local://${book.path}');
      expect(saved.lastCheckTime, greaterThan(0));
      expect(provider.books.single.name, '书名');
      expect(messages.single, contains('已处理 1 本'));
    });

    testWidgets('多文件混合 TXT EPUB，大写扩展名沿用导入规则', (tester) async {
      final books = [await file('甲.TXT'), await file('乙.EPUB')];
      await open(tester);
      await drop(tester, books.map((f) => f.path).toList());
      expect(await savedBooks(tester), hasLength(2));
      expect(messages.single, contains('已处理 2 本'));
    });

    testWidgets('不支持格式和文件夹有明确反馈且不阻止有效文件', (tester) async {
      final txt = await file('甲.txt');
      final pdf = await file('不支持.pdf');
      await open(tester);
      await drop(tester, [pdf.path, dir.path, txt.path]);
      expect(await savedBooks(tester), hasLength(1));
      expect(messages.single, contains('1 个文件格式不支持，仅支持 TXT、EPUB'));
      expect(messages.single, contains('已忽略 1 个文件夹'));
    });

    testWidgets('手动入库后重复拖入及同批重复保持整条书籍数据', (tester) async {
      final txt = await file('已读.txt');
      await tester.runAsync(() => provider.importFromFile(txt));
      await tester.runAsync(
        () => database
            .update(database.books)
            .write(
              const BooksCompanion(
                durChapterIndex: Value(17),
                durChapterPos: Value(139),
                customCoverUrl: Value('原封面'),
                group: Value(4),
              ),
            ),
      );
      final before = ((await savedBooks(tester)).single).toJson();
      await open(tester);
      await drop(tester, [txt.path, txt.path]);
      expect(((await savedBooks(tester)).single).toJson(), before);
      expect(messages.single, contains('已在书架的文件保留原数据'));
      await tester.runAsync(() => provider.batchImportFiles([txt]));
      expect(((await savedBooks(tester)).single).toJson(), before);
    });

    testWidgets('空文件和缺失文件失败，原数据保留且其他文件继续导入', (tester) async {
      final old = await file('原书.txt');
      await tester.runAsync(() => provider.importFromFile(old));
      final before = ((await savedBooks(tester)).single).toJson();
      final empty = await file('空文件.epub', '');
      final good = await file('新书.txt');
      await open(tester);
      await drop(tester, [empty.path, '${dir.path}/missing.txt', good.path]);
      final rows = await savedBooks(tester);
      expect(rows, hasLength(2));
      expect(
        rows.firstWhere((b) => b.bookUrl == 'local://${old.path}').toJson(),
        before,
      );
      expect(messages.single, contains('2 个文件导入失败'));
      expect(messages.single, contains('已处理 1 本'));
    });

    testWidgets('异常提示可理解并可再次拖入', (tester) async {
      final txt = await file('甲.txt');
      var calls = 0;
      await open(
        tester,
        importer: (files) async {
          if (++calls == 1) throw const FileSystemException('read failure');
          return provider.batchImportFiles(files);
        },
      );
      await drop(tester, [txt.path]);
      expect(messages.single, contains('导入失败'));
      await drop(tester, [txt.path]);
      expect(await savedBooks(tester), hasLength(1));
    });

    testWidgets('并发拖入提示稍候，移除监听后不继续接收', (tester) async {
      final txt = await file('甲.txt');
      final pending = Completer<(int, int)>();
      var calls = 0;
      await open(
        tester,
        importer: (_) {
          calls++;
          return pending.future;
        },
      );
      // Keep the first platform reply pending while delivering a second drop.
      unawaited(
        messenger.handlePlatformMessage(
          channel.name,
          codec.encodeMethodCall(MethodCall('filesDropped', [txt.path])),
          (_) {},
        ),
      );
      for (var i = 0; i < 20 && calls == 0; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      expect(calls, 1);
      await drop(tester, [txt.path]);
      expect(messages.single, contains('请完成后再次拖入'));
      await tester.pumpWidget(const SizedBox());
      pending.complete((1, 0));
      await tester.pump();
      await drop(tester, [txt.path]);
      expect(calls, 1);
      expect(messages, hasLength(1));
      expect(enabled, [true, false]);
    });

    testWidgets('空列表和错误平台参数不入库', (tester) async {
      await open(tester);
      await drop(tester, []);
      await drop(tester, [1]);
      expect(messages, isEmpty);
      expect(await savedBooks(tester), isEmpty);
    });

    testWidgets('同帧替换资料库页面后旧监听释放不覆盖新监听', (tester) async {
      final txt = await file('甲.txt');
      await open(tester, key: const ValueKey('old'));
      await open(tester, key: const ValueKey('new'));
      await drop(tester, [txt.path]);
      expect(await savedBooks(tester), hasLength(1));
      expect(enabled, [true, true]);
      await tester.pumpWidget(const SizedBox());
      expect(enabled, [true, true, false]);
    });
  }, skip: !Platform.isWindows);
}
