import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart'
    hide Book, ReplaceRule;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/replace_rule.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/model/progress_write_queue.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/providers/book_detail_provider.dart';
import 'package:legado_windows/providers/bookmark_provider.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/chapter_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/providers/reading_stats_provider.dart';
import 'package:legado_windows/providers/replace_rule_provider.dart';
import 'package:legado_windows/providers/tts_provider.dart';
import 'package:legado_windows/ui/book_info/book_info_page.dart';
import 'package:legado_windows/ui/reader/read_page.dart';
import 'package:legado_windows/ui/reader/read_view.dart';
import 'package:legado_windows/ui/reader/reader_drawer.dart';
import 'package:legado_windows/utils/path_utils.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../fixtures/gb18030_fixture.dart';
import '../helpers/reader_lifecycle.dart';

// Expected counts come from the fixture's visible words, never the production
// counter, marker stripper or pagination text. Keep the existing UTF-16 unit.
const _epubBody = '小题正文粗体斜体链接上标OLDabc123𠀀图前图后[[/LEGADO_EPUB_LINK]]<未知>';
const _txtBody = '正文OLDabc123𠀀[[LEGADO_EPUB_BLOCK|left]]字面';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late String previousRoot;
  late bool previousPrivate;
  late AppDatabase db;
  late LocalBookReaderService reader;
  late TempProgressManager progress;
  late ReplaceRuleProvider rules;
  late Book book;
  BookshelfProvider? shelf;
  var databaseClosed = false;

  setUp(() async {
    expect(ProgressWriteQueue.pendingCount, 0);
    ProgressWriteQueue.resetForTesting();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      (call) async =>
          call.method == 'getLanguages' || call.method == 'getVoices'
          ? <dynamic>[]
          : 1,
    );
    SharedPreferences.setMockInitialValues({
      'config_font_size': 20.0,
      'config_enable_indent': false,
      'config_enable_justify': false,
      'config_flip_style': 0,
    });
    previousRoot = PathUtils.projectRoot;
    previousPrivate = PathUtils.isUsingPrivateStorage;
    root = await Directory.systemTemp.createTemp('visible-count-251-');
    PathUtils.init(projectRoot: root.path);
    PathUtils.usePrivateStorage(false);
    await Directory(PathUtils.cacheDir).create(recursive: true);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    databaseClosed = false;
    reader = LocalBookReaderService(db);
    progress = TempProgressManager.forTesting(
      p.join(root.path, 'progress.json'),
    );
    await progress.ensureLoaded();
    rules = ReplaceRuleProvider(db);
    await rules.loadRules();
  });

  tearDown(() async {
    progress.resetForTesting();
    reader.releaseEpubSession();
    expect(ProgressWriteQueue.pendingCount, 0);
    shelf?.dispose();
    shelf = null;
    rules.dispose();
    if (!databaseClosed) {
      await db.close().timeout(const Duration(seconds: 5));
    }
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      null,
    );
    PathUtils.init(projectRoot: previousRoot);
    PathUtils.usePrivateStorage(previousPrivate);
    expect(p.isWithin(Directory.systemTemp.path, root.path), isTrue);
    for (final file in root.listSync(recursive: true).whereType<File>()) {
      await file.delete();
    }
    await root.delete(recursive: true);
  });

  Future<void> fixture({
    required bool epub,
    bool gb18030 = false,
    bool charsetProbe = false,
  }) async {
    if (epub) {
      final archive = Archive()
        ..addFile(
          ArchiveFile.string('META-INF/container.xml', '''
<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles>
<rootfile full-path="content.opf" media-type="application/oebps-package+xml"/>
</rootfiles></container>'''),
        )
        ..addFile(
          ArchiveFile.string('content.opf', '''
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
<metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>可见字数</dc:title></metadata>
<manifest><item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
<item id="a" href="a.xhtml" media-type="application/xhtml+xml"/>
<item id="b" href="b.xhtml" media-type="application/xhtml+xml"/>
<item id="img" href="pixel.png" media-type="image/png"/></manifest>
<spine><itemref idref="a"/><itemref idref="b"/></spine></package>'''),
        )
        ..addFile(
          ArchiveFile.string('nav.xhtml', '''
<html xmlns:epub="http://www.idpf.org/2007/ops"><body><nav epub:type="toc"><ol>
<li><a href="a.xhtml">第一章</a></li><li><a href="b.xhtml">第二章</a></li>
</ol></nav></body></html>'''),
        )
        ..addFile(
          ArchiveFile(
            'pixel.png',
            0,
            base64Decode(
              'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4z8DwHwAFAAH/iZk9HQAAAABJRU5ErkJggg==',
            ),
          ),
        );
      for (final name in ['a', 'b']) {
        archive.addFile(
          ArchiveFile.string(
            '$name.xhtml',
            '''
<html><body><h2>小题</h2><p id="anchor" style="text-align:center">
正文<strong>粗体</strong><i>斜体</i><a href="b.xhtml#anchor">链接</a><sup>上标</sup>
OLD abc123𠀀</p><p>图前<img src="pixel.png" width="1" height="1"/>图后</p>
<img src="pixel.png" width="1" height="1"/><p>[[/LEGADO_EPUB_LINK]]&lt;未知&gt;</p></body></html>''',
          ),
        );
      }
      final file = await File(
        p.join(root.path, 'visible.epub'),
      ).writeAsBytes(ZipEncoder().encode(archive));
      final parsed = await EpubParser().parse(file);
      book = parsed.book;
      await reader.saveChaptersToDb(book.bookUrl, [
        for (final c in parsed.chapters)
          ChapterInfo(
            title: c.title,
            startByte: c.startIndex,
            endByte: c.endIndex,
          ),
      ]);
      final content = await reader.readChapterContent(
        book,
        (await reader.getChaptersFromDb(book)).last,
      );
      expect(content, contains('[[LEGADO_EPUB_BLOCK|'));
      expect(content, contains('[[LEGADO_EPUB_LINK|'));
      expect(content, contains('[[LEGADO_EPUB_IMAGE|'));
      expect(content, contains('[[LEGADO_EPUB_INLINE_IMAGE|'));
    } else {
      final body = gb18030
          ? '正文¥𠀀'
          : charsetProbe
          ? 'ABé'
          : _txtBody;
      final titles = charsetProbe ? ['Chapter 1', 'Chapter 2'] : ['第一章', '第二章'];
      // Keep both ASCII headings beyond the scanner's 300-byte merge gap.
      // Whitespace does not change the independent UTF-8/Latin1 counts.
      final padding = charsetProbe ? '\n${List.filled(320, ' ').join()}' : '';
      final parts = [
        '${titles[0]}\n$body$padding\n',
        '${titles[1]}\n$body$padding\n',
      ];
      final bytes = parts
          .map(gb18030 ? gb18030FixtureBytes : utf8.encode)
          .toList();
      final file = await File(
        p.join(root.path, 'visible.txt'),
      ).writeAsBytes(bytes.expand((b) => b).toList());
      book = Book(
        bookUrl: 'local://${file.path}',
        origin: 'local',
        name: '可见字数TXT',
        charset: gb18030 ? 'GB18030' : 'UTF-8',
      );
      await reader.saveChaptersToDb(book.bookUrl, [
        ChapterInfo(title: titles[0], startByte: 0, endByte: bytes[0].length),
        ChapterInfo(
          title: titles[1],
          startByte: bytes[0].length,
          endByte: bytes[0].length + bytes[1].length,
        ),
      ]);
    }
    await BookDao(db).insertOrUpdateEntity(book);
  }

  ReadView view(WidgetTester tester) => tester.widget(find.byType(ReadView));
  ReaderDrawer drawer(WidgetTester tester) =>
      tester.widget(find.byType(ReaderDrawer));

  Future<void> drain(WidgetTester tester, bool Function() ready) async {
    for (var i = 0; i < 400 && !ready(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(ready(), isTrue);
  }

  Future<void> drive(WidgetTester tester, Future<void> operation) async {
    var done = false;
    Object? failure;
    final observed = operation.then<void>(
      (_) => done = true,
      onError: (Object e, StackTrace s) {
        failure = e;
        done = true;
      },
    );
    await drain(tester, () => done);
    await observed;
    if (failure != null) throw failure!;
  }

  Future<void> close(WidgetTester tester) async {
    try {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 500));
      await drive(tester, ProgressWriteQueue.flush());
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await drive(tester, progress.persistNow());
      await flushReaderTestSession(tester, db);
    } finally {
      shelf?.dispose();
      shelf = null;
      await tester.pump(Duration.zero);
    }
  }

  Future<void> open(WidgetTester tester) async {
    shelf = (await tester.runAsync(() async {
      final value = BookshelfProvider(db, tempProgress: progress);
      shelf = value;
      await value.loadBooks();
      return value;
    }))!;
    final config = ReadConfigProvider();
    await tester.runAsync(config.load);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: db),
          ChangeNotifierProvider<BookshelfProvider>.value(value: shelf!),
          ChangeNotifierProvider<ReplaceRuleProvider>.value(value: rules),
          ChangeNotifierProvider(create: (_) => BookmarkProvider(db)),
          ChangeNotifierProvider(create: (_) => ReadingStatsProvider(db)),
          ChangeNotifierProvider(create: (_) => config),
          ChangeNotifierProvider(create: (_) => TtsProvider(db)),
        ],
        child: MaterialApp(home: ReadPage(book: book, useIsolate: false)),
      ),
    );
    await drain(tester, () => find.byType(ReadView).evaluate().isNotEmpty);
    view(tester).onSearch!('');
    await tester.pump();
    await drain(
      tester,
      () =>
          find.byType(ReaderDrawer).evaluate().isNotEmpty &&
          drawer(tester).chapterWordCounts.length == 2,
    );
    await tester.pump(const Duration(milliseconds: 500));
    // Observe an actual persisted write, not only a shared in-memory map.
    await tester.runAsync(() async {
      for (var i = 0; i < 100; i++) {
        if (await CacheDao(db).getCacheByKey('wordcount_${book.bookUrl}_1') !=
            null) {
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      fail('后台字数没有落库');
    });
  }

  Future<void> prepare(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(() async {
      if (databaseClosed) return;
      try {
        // This also unmounts details pages with a create-owned shelf.
        await close(tester);
      } finally {
        await closeReaderTestDatabase(tester, db);
        databaseClosed = true;
      }
    });
  }

  Future<void> openDetail(WidgetTester tester) => tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<AppDatabase>.value(value: db),
        ChangeNotifierProvider(create: (_) => BookshelfProvider(db)),
        ChangeNotifierProvider(create: (_) => BookDetailProvider(db)),
        ChangeNotifierProvider(create: (_) => ChapterProvider(db)),
      ],
      child: MaterialApp(home: BookInfoPage(bookUrl: book.bookUrl)),
    ),
  );

  for (final epub in [true, false]) {
    testWidgets('${epub ? 'EPUB' : 'TXT'}预载、读章、重开统一当前可见正文，拒绝旧数字', (
      tester,
    ) async {
      await prepare(tester);
      await tester.runAsync(() => fixture(epub: epub));
      await tester.runAsync(
        () => rules.addRule(
          const ReplaceRule(name: '正文字数规则', pattern: 'OLD', replacement: '净'),
        ),
      );
      await tester.runAsync(
        () => CacheDao(db).saveCache('wordcount_${book.bookUrl}_1', '99999', 0),
      );
      final expected = (epub ? _epubBody : _txtBody)
          .replaceAll('OLD', '净')
          .length;
      await open(tester);
      if (epub) {
        expect(view(tester).page.pageText, contains('<未知>'));
        expect(view(tester).page.pageText, contains('[[/LEGADO_EPUB_LINK]]'));
      }
      expect(
        drawer(tester).chapterWordCounts,
        {0: expected, 1: expected},
        reason: '已读/未读均应去标题、应用替换，EPUB元数据不计数，TXT字面保留',
      );
      drawer(tester).onChapterTap(1);
      await tester.pump();
      await drain(
        tester,
        () =>
            find.byType(ReadView).evaluate().isNotEmpty &&
            view(tester).page.chapterIndex == 1,
      );
      view(tester).onSearch!('');
      await tester.pump();
      expect(drawer(tester).chapterWordCounts[1], expected);
      await close(tester);
      final cached = (await tester.runAsync(
        () => CacheDao(db).getCacheByKey('wordcount_${book.bookUrl}_1'),
      ))!;
      expect(cached.value, endsWith('|$expected'));
      await open(tester);
      expect(drawer(tester).chapterWordCounts, {0: expected, 1: expected});
      expect(tester.takeException(), isNull);
      await close(tester);
    });
  }

  testWidgets('替换规则刷新后重新统计未打开章，重开与详情使用相同缓存身份', (tester) async {
    await prepare(tester);
    await tester.runAsync(() => fixture(epub: true));
    await open(tester);
    expect(drawer(tester).chapterWordCounts[1], _epubBody.length);
    final before = (await tester.runAsync(
      () => CacheDao(db).getCacheByKey('wordcount_${book.bookUrl}_1'),
    ))!.value;
    await tester.runAsync(
      () => rules.addRule(
        const ReplaceRule(name: '刷新字数', pattern: 'OLD', replacement: '新正文增加'),
      ),
    );
    await drive(
      tester,
      Future<void>.sync(() async {
        await view(tester).onReplaceRulesChanged!();
      }),
    );
    if (find.byType(ReaderDrawer).evaluate().isEmpty) {
      view(tester).onSearch!('');
      await tester.pump();
    }
    var expected = _epubBody.replaceAll('OLD', '新正文增加').length;
    await drain(tester, () => drawer(tester).chapterWordCounts[1] == expected);
    await close(tester);
    final after = (await tester.runAsync(
      () => CacheDao(db).getCacheByKey('wordcount_${book.bookUrl}_1'),
    ))!.value;
    expect(after, isNot(before));
    await open(tester);
    expect(drawer(tester).chapterWordCounts, {0: expected, 1: expected});
    await close(tester);

    // No reader refresh callback here: reopening must reject the previous
    // rule identity even when the same rule id is edited outside the reader.
    await tester.runAsync(
      () => rules.updateRule(
        rules.rules.single.copyWith(replacement: '新内容123增加'),
      ),
    );
    expected = _epubBody.replaceAll('OLD', '新内容123增加').length;
    await open(tester);
    expect(drawer(tester).chapterWordCounts, {0: expected, 1: expected});
    await close(tester);

    await openDetail(tester);
    await drain(
      tester,
      () => find.text('${expected * 2}字').evaluate().isNotEmpty,
    );
    expect(find.text('约${expected * 2}字'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });

  testWidgets('详情拒绝全覆盖的旧数字字数，不标为准确统计', (tester) async {
    await prepare(tester);
    await tester.runAsync(() => fixture(epub: true));
    await tester.runAsync(
      () => CacheDao(db).saveCaches({
        for (var i = 0; i < 2; i++) 'wordcount_${book.bookUrl}_$i': '999',
      }),
    );
    await openDetail(tester);
    await drain(tester, () => find.text('文件大小').evaluate().isNotEmpty);
    expect(
      find.text('1998字'),
      findsNothing,
      reason: '旧算法数字即使覆盖所有章，也不能宣称为新口径准确字数',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });

  testWidgets('252之前的完整scope暖缓存也须重算未打开章，保留其他缓存', (tester) async {
    await prepare(tester);
    await tester.runAsync(() => fixture(epub: false));
    // This is the exact 251/252 identity, independent of the new implementation.
    final oldScope = sha256
        .convert(utf8.encode(jsonEncode([book.name, book.origin])))
        .toString();
    await tester.runAsync(
      () => CacheDao(db).saveCaches({
        for (var i = 0; i < 2; i++)
          'wordcount_${book.bookUrl}_$i': 'visible-v1|$oldScope|99999',
        'wordcount_other-book_0': 'visible-v1||777',
        'other-cache': 'keep',
      }),
    );
    await open(tester);
    expect(drawer(tester).chapterWordCounts[1], _txtBody.length);
    await close(tester);
    await tester.runAsync(() async {
      expect(
        await CacheDao(db).getCacheValue('wordcount_other-book_0'),
        'visible-v1||777',
      );
      expect(await CacheDao(db).getCacheValue('other-cache'), 'keep');
    });
  });

  testWidgets('同路径等长TXT正文修改后，重开详情与未读章拒绝旧准确字数', (tester) async {
    await prepare(tester);
    await tester.runAsync(() => fixture(epub: false));
    await open(tester);
    expect(drawer(tester).chapterWordCounts[1], _txtBody.length);
    await close(tester);
    await tester.runAsync(() async {
      final file = File(book.bookUrl.substring('local://'.length));
      final before = await file.stat();
      final bytes = await file.readAsBytes();
      final changed = utf8.encode(utf8.decode(bytes).replaceAll('OLD', '   '));
      expect(changed.length, bytes.length);
      await file.writeAsBytes(changed, flush: true);
      await file.setLastModified(
        before.modified.add(const Duration(seconds: 2)),
      );
    });
    await openDetail(tester);
    await drain(tester, () => find.text('文件大小').evaluate().isNotEmpty);
    expect(
      find.text('${_txtBody.length * 2}字'),
      findsNothing,
      reason: '变化后不能继续把旧全覆盖缓存标成准确字数',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
    await open(tester);
    expect(drawer(tester).chapterWordCounts, {
      0: _txtBody.length - 3,
      1: _txtBody.length - 3,
    });
    await close(tester);
    await openDetail(tester);
    await drain(
      tester,
      () => find.text('${(_txtBody.length - 3) * 2}字').evaluate().isNotEmpty,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });

  testWidgets('保存编码改变后，暖缓存未读章按新编码重算并供详情使用', (tester) async {
    await prepare(tester);
    await tester.runAsync(() => fixture(epub: false, charsetProbe: true));
    await open(tester);
    expect(drawer(tester).chapterWordCounts[1], 3);
    await close(tester);
    await tester.runAsync(() async {
      book = book.copyWith(charset: 'Latin1');
      await BookDao(db).updateBookCharset(book.bookUrl, 'Latin1');
    });
    await open(tester);
    // AB + UTF-8 C3 A9 decode as four Latin1 units; headings remain ASCII.
    const expected = 4;
    expect(drawer(tester).chapterWordCounts[1], expected);
    await close(tester);
    await openDetail(tester);
    await drain(
      tester,
      () => find.text('${expected * 2}字').evaluate().isNotEmpty,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
  });

  testWidgets('GB18030旧decoder暖缓存按当前正文重算且不重扫已有目录', (tester) async {
    await prepare(tester);
    await tester.runAsync(() => fixture(epub: false, gb18030: true));
    final oldScope = sha256
        .convert(utf8.encode(jsonEncode([book.name, book.origin])))
        .toString();
    final before = await tester.runAsync(() => reader.getChaptersFromDb(book));
    await tester.runAsync(
      () => CacheDao(db).saveCaches({
        for (var i = 0; i < 2; i++)
          'wordcount_${book.bookUrl}_$i': 'visible-v1|$oldScope|6',
      }),
    );
    await open(tester);
    expect(drawer(tester).chapterWordCounts, {0: 5, 1: 5});
    await close(tester);
    final after = (await tester.runAsync(
      () => reader.getChaptersFromDb(book),
    ))!;
    expect(
      after.map((c) => (c.title, c.startByte, c.endByte)),
      before!.map((c) => (c.title, c.startByte, c.endByte)),
    );
    await open(tester);
    expect(drawer(tester).chapterWordCounts, {0: 5, 1: 5});
    await close(tester);
  });

  testWidgets('实际编码选择自动检测后不沿用widget原编码持久化字数', (tester) async {
    await prepare(tester);
    await tester.runAsync(() => fixture(epub: false, charsetProbe: true));
    await open(tester);
    drawer(tester).onClose();
    await tester.pump();
    view(tester).onToggleMenu!();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    tester
        .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.more_vert))
        .onPressed!();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    tester.widget<ListTile>(find.widgetWithText(ListTile, '编码选择')).onTap!();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final action = tester
        .widget<ListTile>(find.widgetWithText(ListTile, '自动检测'))
        .onTap!;
    await drive(
      tester,
      Future<void>.sync(() async {
        await Function.apply(action, const []);
      }),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await drain(tester, () => find.byType(ReadView).evaluate().isNotEmpty);
    view(tester).onSearch!('');
    await tester.pump();
    await drain(
      tester,
      () =>
          find.byType(ReaderDrawer).evaluate().isNotEmpty &&
          drawer(tester).chapterWordCounts.length == 2,
    );
    expect(drawer(tester).chapterWordCounts, {0: 3, 1: 3});
    await close(tester);
    await tester.runAsync(() async {
      expect((await BookDao(db).getBookByUrl(book.bookUrl))!.charset, '');
      final caches = await CacheDao(db).getAllCaches();
      expect(
        caches.where((c) => c.key.startsWith('wordcount_${book.bookUrl}_')),
        isEmpty,
      );
    });
  });
}
