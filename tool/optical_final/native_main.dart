// Development-only loopback book source. No real source or user data is used.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/dao/book_source_dao.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/providers/book_source_provider.dart';
import 'package:legado_windows/providers/search_provider.dart';
import 'package:legado_windows/providers/book_detail_provider.dart';
import 'package:legado_windows/providers/chapter_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/model/text_search_service.dart';
import 'package:legado_windows/ui/reader/reader_drawer.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/main.dart' as production;
import '../optical_business/native_main.dart' as business;

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final root = Directory.current.absolute.path;
  if (!File('$root/.liquid-integration-sandbox').existsSync()) {
    throw StateError('Launch with tool/optical_final/run_development.ps1.');
  }
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 43987);
  const base = 'http://127.0.0.1:43987';
  Map<String, dynamic> book(int i) => {
    'name': '山海之间 · 光汐验收第${i + 1}卷',
    'author': '一位名字很长的作者 · 山海行旅记录者',
    'bookUrl': '$base/book/$i',
    'coverUrl': '$base/cover',
    'intro': List.filled(16, '从平静的水面出发，沿着山间的小径走向远方。').join(),
    'kind': '文学 / 自然',
    'wordCount': '125万字',
    'lastChapter': '第240章 水岸微光',
    'tocUrl': '$base/toc',
  };
  final chapters = List.generate(
    240,
    (i) => {
      'title': i % 30 == 0 ? '卷 · 山海与远方' : '第$i章 水岸与群山之间的漫长旅程',
      'url': '$base/chapter/$i',
      'volume': i % 30 == 0,
    },
  );
  server.listen((request) async {
    final path = request.uri.path;
    if (path == '/cover') {
      request.response.headers.contentType = ContentType('image', 'jpeg');
      await request.response.addStream(
        File('$root/fixtures/cover-01.jpg').openRead(),
      );
    } else {
      request.response.headers.contentType = ContentType.json;
      Object payload;
      if (path == '/search') {
        payload = {'books': List.generate(12, book)};
      } else if (path == '/toc') {
        payload = {'chapters': chapters};
      } else if (path.startsWith('/chapter/')) {
        payload = {
          'title': '水岸微光',
          'content': List.filled(
            60,
            '清晨的微光映在水岸，远山在薄雾中渐渐清晰。这是隔离验收样本，所有进度仅保存到开发沙箱。',
          ).join(String.fromCharCode(10)),
        };
      } else if (path.startsWith('/book/')) {
        payload = book(int.tryParse(request.uri.pathSegments.last) ?? 0);
      } else {
        request.response.statusCode = 404;
        payload = {'error': 'fixture route missing'};
      }
      request.response.write(jsonEncode(payload));
    }
    await request.response.close();
  });
  await Directory('$root/data').create(recursive: true);
  final db = AppDatabase.forTesting(
    NativeDatabase(File('$root/data/legado.db')),
  );
  try {
    await BookSourceDao(db).insertOrReplaceBookSource(
      BookSourcesCompanion.insert(
        bookSourceUrl: base,
        bookSourceName: '光汐最终验收 · 本机合成书源',
        searchUrl: const Value('$base/search?key={{key}}'),
        exploreUrl: Value(
          jsonEncode([
            {'title': '隔离验收书目', 'url': '$base/search'},
          ]),
        ),
        ruleSearch: Value(
          jsonEncode({
            'bookList': r'$.books[*]',
            'name': r'$.name',
            'author': r'$.author',
            'bookUrl': r'$.bookUrl',
            'coverUrl': r'$.coverUrl',
            'intro': r'$.intro',
            'kind': r'$.kind',
            'wordCount': r'$.wordCount',
            'lastChapter': r'$.lastChapter',
          }),
        ),
        ruleBookInfo: Value(
          jsonEncode({
            'name': r'$.name',
            'author': r'$.author',
            'coverUrl': r'$.coverUrl',
            'intro': r'$.intro',
            'kind': r'$.kind',
            'wordCount': r'$.wordCount',
            'lastChapter': r'$.lastChapter',
            'tocUrl': r'$.tocUrl',
          }),
        ),
        ruleToc: Value(
          jsonEncode({
            'chapterList': r'$.chapters[*]',
            'chapterName': r'$.title',
            'chapterUrl': r'$.url',
            'isVolume': r'$.volume',
          }),
        ),
        ruleContent: Value(
          jsonEncode({'content': r'$.content', 'title': r'$.title'}),
        ),
      ),
    );
    await BookDao(db).insertOrUpdateEntity(
      Book(
        bookUrl: '$base/book/0',
        tocUrl: '$base/toc',
        origin: base,
        originName: '光汐最终验收 · 本机合成书源',
        name: book(0)['name'],
        author: book(0)['author'],
        coverUrl: '$base/cover',
        order: -1,
      ),
    );
    if (args.contains('--verify-fixture')) {
      final sources = BookSourceProvider(db);
      final search = SearchProvider(db);
      final detail = BookDetailProvider(db);
      final toc = ChapterProvider(db);
      try {
        await sources.loadSources();
        final source = sources.sources.firstWhere(
          (s) => s.bookSourceUrl == base,
        );
        await search.search(sources: [source], keyword: '山海');
        if (search.searchResults.length != 12) {
          throw StateError(
            'Expected 12 loopback results: ${search.errorMessage}',
          );
        }
        await detail.loadBookInfo(
          searchBook: search.searchResults.first,
          source: source,
        );
        if (detail.book == null || detail.errorMessage != null) {
          throw StateError('Loopback detail failed: ${detail.errorMessage}');
        }
        await toc.loadChapters(book: detail.book!, source: source);
        if (toc.rawChapters.length != 240) {
          throw StateError('Expected 240 loopback chapters');
        }
        final output = File('$root/evidence/native-fixture.json');
        await output.parent.create(recursive: true);
        await output.writeAsString(
          jsonEncode({
            'results': search.searchResults.length,
            'detail': detail.book!.name,
            'chapters': toc.rawChapters.length,
            'source': source.bookSourceUrl,
            'passed': true,
          }),
        );
      } finally {
        sources.dispose();
        search.dispose();
        detail.dispose();
        toc.dispose();
      }
    }
  } finally {
    await db.close();
  }
  if (args.contains('--verify-fixture')) {
    await server.close(force: true);
    exit(0);
  }
  await business.main(args);
  if (args.contains('--verify-drawer')) {
    try {
      await _verifyDrawer(root).timeout(const Duration(seconds: 45));
      exit(0);
    } catch (error) {
      await File(
        '$root/evidence/native-drawer-error.txt',
      ).writeAsString(error.toString());
      exit(1);
    }
  }
}

Future<void> _verifyDrawer(String root) async {
  Element? main;
  void locate(Element e) {
    if (e.widget is production.MainPage) {
      main = e;
      return;
    }
    e.visitChildren(locate);
  }

  for (var i = 0; i < 80 && main == null; i++) {
    WidgetsBinding.instance.rootElement?.visitChildren(locate);
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  if (main == null) {
    throw StateError('Production MainPage did not mount.');
  }
  final config = main!.read<ReadConfigProvider>();
  await config.setAppVisualProfile(AppVisualProfile.optical);
  const hit = SearchHit(
    chapterIndex: 3,
    chapterTitle: '第三章 水岸微光',
    startOffset: 2,
    endOffset: 4,
    matchedText: '水岸',
    contextPreview: '清晨水岸映着群山。',
  );
  for (final dark in [false, true]) {
    await config.setAppDarkMode(dark);
    BuildContext? target;
    final route = MaterialPageRoute<void>(
      builder: (context) {
        target = context;
        return Scaffold(
          body: Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: 420,
              child: ReaderDrawer(
                chapters: List.generate(
                  12,
                  (i) => BookChapter(
                    url: 'fixture/$i',
                    baseUrl: 'http://127.0.0.1:43987',
                    bookUrl: 'fixture',
                    index: i,
                    title: '第$i章 水岸微光',
                  ),
                ),
                currentChapterIndex: 3,
                bookmarks: const [],
                onClose: () {},
                onChapterTap: (_) {},
                onBookmarkTap: (_) {},
                onBookmarkDelete: (_) {},
                initialTab: 2,
                initialSearchKeyword: '水岸',
                initialSearchResults: const [hit],
              ),
            ),
          ),
        );
      },
    );
    Navigator.of(main!).push(route);
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
    final current = target;
    if (current == null || !current.mounted) {
      throw StateError('Native route did not mount.');
    }
    RenderObject? render = current.findRenderObject();
    while (render != null && render is! RenderRepaintBoundary) {
      render = render.parent;
    }
    if (render is! RenderRepaintBoundary) {
      throw StateError('No native route boundary.');
    }
    final raster = await render.toImage(
      pixelRatio: View.of(current).devicePixelRatio,
    );
    final bytes = (await raster.toByteData(
      format: ui.ImageByteFormat.png,
    ))!.buffer.asUint8List();
    final mode = dark ? 'dark' : 'light';
    await File(
      '$root/evidence/optical-$mode-reader-search-native.png',
    ).writeAsBytes(bytes);
    raster.dispose();
    if (current.mounted) {
      Navigator.of(current).pop();
    }
    await Future<void>.delayed(const Duration(milliseconds: 600));
  }
  await File('$root/evidence/native-drawer.json').writeAsString(
    jsonEncode({
      'passed': true,
      'renderer': 'Flutter Windows Release production ReaderDrawer',
      'desktopInputVerified': false,
    }),
  );
}
