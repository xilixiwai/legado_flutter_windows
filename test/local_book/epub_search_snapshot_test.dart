import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/model/text_search_service.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';
import 'package:legado_windows/utils/path_utils.dart';

import 'epub_html_link_compatibility_test.dart' show makeEpub;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late AppDatabase db;
  late LocalBookReaderService reader;
  late Book book;
  late File file;
  late List<ChapterInfo> chapters;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('epub-search-snapshot-');
    final cwd = Directory.current;
    try {
      Directory.current = dir;
      PathUtils.init();
    } finally {
      Directory.current = cwd;
    }
    PathUtils.usePrivateStorage(false);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    reader = LocalBookReaderService(db);
    file = await makeEpub(
      dir,
      extraDocuments: {
        'Text/second.xhtml':
            '<body><h1>第二章</h1>'
            '<p>甲𠮷😀乙，<strong>跨样式</strong>搜索与 CapitalOne 2026。</p>'
            '<p>另一处搜索结果与链接<a href="part0023.xhtml#m1">引用</a>。</p>'
            '</body>',
      },
    );
    final parsed = await EpubParser().parse(file);
    book = parsed.book;
    chapters = parsed.chapters
        .map(
          (c) => ChapterInfo(
            title: c.title,
            startByte: c.startIndex,
            endByte: c.endIndex,
          ),
        )
        .toList();
  });

  tearDown(() async {
    PathUtils.usePrivateStorage(false);
    await db.close();
    await dir.delete(recursive: true);
    PathUtils.init();
  });

  List<Object> fields(SearchHit h) => [
    h.chapterIndex,
    h.chapterTitle,
    h.startOffset,
    h.endOffset,
    h.matchedText,
    h.contextPreview,
    h.occurrenceIndex,
  ];

  test('快照逐章文本及七个命中字段与原读取完全一致', () async {
    final snapshot = (await reader.createEpubSearchSnapshot(book))!;
    for (var i = 0; i < chapters.length; i++) {
      final c = chapters[i];
      final original = await reader.readChapterContent(book, c, silent: true);
      expect(snapshot.readChapter(c), original);
      for (final keyword in [
        '搜索',
        '𠮷😀',
        '跨样式搜索',
        'capitalone',
        '2026',
        '不存在',
      ]) {
        List<List<Object>> search(String content) =>
            TextSearchService.searchInSingleChapter(
              content: displayTextForSearch(content),
              chapterTitle: c.title,
              chapterIndex: i,
              keyword: keyword,
            ).map(fields).toList();
        expect(search(snapshot.readChapter(c)), search(original));
      }
    }
  });

  test('查询内冻结原文，下一次查询重新读取，不保留跨查询旧快照', () async {
    final first = (await reader.createEpubSearchSnapshot(book))!;
    final chapter = chapters.last;
    final original = first.readChapter(chapter);
    final cache = File(PathUtils.getEpubCachePath(book.bookUrl));
    final changed = (await cache.readAsString()).replaceAll('搜索', '查找');
    await cache.writeAsString(changed);
    expect(first.readChapter(chapter), original);
    final second = (await reader.createEpubSearchSnapshot(book))!;
    expect(second.readChapter(chapter), original.replaceAll('搜索', '查找'));
  });

  test('同书不同资料库和不同书籍的快照互不污染', () async {
    final public = (await reader.createEpubSearchSnapshot(book))!;
    final original = public.readChapter(chapters.last);
    PathUtils.usePrivateStorage(true);
    await EpubParser().parse(file);
    final cache = File(PathUtils.getEpubCachePath(book.bookUrl));
    await cache.writeAsString(
      (await cache.readAsString()).replaceAll('搜索', '私密'),
    );
    final private = (await reader.createEpubSearchSnapshot(book))!;
    expect(private.readChapter(chapters.last), original.replaceAll('搜索', '私密'));
    expect(public.readChapter(chapters.last), original);
    final otherDir = await Directory('${dir.path}/other').create();
    final otherFile = await makeEpub(otherDir);
    final other = await EpubParser().parse(otherFile);
    final otherSnapshot = (await reader.createEpubSearchSnapshot(other.book))!;
    expect(
      otherSnapshot.readChapter(
        ChapterInfo(title: '', startByte: 0, endByte: other.fullContent.length),
      ),
      other.fullContent,
    );
    expect(public.readChapter(chapters.last), original);
  });

  test('缓存丢失或源文件改变时仍执行原缓存校验和重建', () async {
    final cache = File(PathUtils.getEpubCachePath(book.bookUrl));
    await cache.delete();
    final restored = (await reader.createEpubSearchSnapshot(book))!;
    expect(restored.readChapter(chapters.first), contains('合成正文'));
    await makeEpub(
      dir,
      extraDocuments: {
        'Text/part0023.xhtml':
            '<body><h1>新章节</h1><p>源文件已经改变，必须重新读取。</p></body>',
      },
    );
    final changed = (await reader.createEpubSearchSnapshot(book))!;
    expect(
      changed.readChapter(
        const ChapterInfo(title: '', startByte: 0, endByte: 100000),
      ),
      contains('源文件已经改变'),
    );
  });

  test('缺文件、损坏 EPUB 和非 EPUB 返回空快照供原路径回退', () async {
    expect(
      await reader.createEpubSearchSnapshot(
        Book(
          bookUrl: 'local://${dir.path}/missing.epub',
          name: '缺文件',
          origin: 'local',
        ),
      ),
      isNull,
    );
    final broken = File('${dir.path}/broken.epub')
      ..writeAsStringSync('invalid');
    expect(
      await reader.createEpubSearchSnapshot(
        Book(bookUrl: 'local://${broken.path}', name: '损坏', origin: 'local'),
      ),
      isNull,
    );
    expect(
      await reader.createEpubSearchSnapshot(
        Book(
          bookUrl: 'local://${dir.path}/sample.txt',
          name: 'TXT',
          origin: 'local',
        ),
      ),
      isNull,
    );
  });

  test('保留原有章节范围边界，不改变 UTF-16 坐标', () async {
    final snapshot = (await reader.createEpubSearchSnapshot(book))!;
    for (final c in [
      const ChapterInfo(title: '', startByte: 0, endByte: 100000),
      const ChapterInfo(title: '', startByte: 100000, endByte: 100010),
      const ChapterInfo(title: '', startByte: 0, endByte: 0),
      const ChapterInfo(title: '', startByte: -1, endByte: 5),
      const ChapterInfo(title: '', startByte: 5, endByte: 2),
    ]) {
      expect(
        snapshot.readChapter(c),
        await reader.readChapterContent(book, c, silent: true),
      );
    }
  });
}
