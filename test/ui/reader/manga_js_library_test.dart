import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/analyzer/source_js_library_loader.dart';
import 'package:legado_windows/data/database/app_database.dart'
    hide Book, BookSource;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/chapter_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/reader/manga_reader_page.dart';
import 'package:legado_windows/utils/source_args_store.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';
import 'package:legado_windows/utils/source_variable_store.dart';

import '../../helpers/reader_lifecycle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  JsRuntime.configureForTesting(enableFetchPolyfill: false);
  final hasJsRuntime = _canRunJsRuntime();
  final png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGNgaPj/HwAEggJ/59habAAAAABJRU5ErkJggg==',
  );

  testWidgets('漫画真实图片入口支持 jsLib helper 并保留无库解码路径', (tester) async {
    // DioHelper retains its host gate across calls. Keep both cases in one
    // FakeAsync clock so a completed gate does not belong to a dead test zone.
    for (final withLibrary in [true, false]) {
      SharedPreferences.setMockInitialValues({});
      SourceJsLibraryLoader.shared.resetForTesting();
      SourceCookieStore.clearPersistence();
      SourceCookieStore.replaceAll({});
      SourceLoginHeaderStore.replaceAll({});
      SourceArgsStore.replaceAll({});
      SourceVariableStore.replaceAll({});

      final database = AppDatabase.forTesting(NativeDatabase.memory());
      final bookshelf = _NoProgressBookshelf(database);
      final config = ReadConfigProvider();
      final http = _RealHttpOverrides();
      ChapterProvider? activeChapters;
      HttpServer? server;
      final requests = <String>[];

      try {
        await HttpOverrides.runWithHttpOverrides(() async {
          server = await tester.runAsync(
            () => HttpServer.bind(InternetAddress.loopbackIPv4, 0),
          );
          final imageUrl = 'http://127.0.0.1:${server!.port}/page.png';
          server!.listen((request) async {
            requests.add(request.uri.path);
            request.response.headers.contentType = ContentType('image', 'png');
            request.response.persistentConnection = false;
            request.response.add(withLibrary ? [1, 2, 3] : png);
            await request.response.close();
          });

          const book = Book(
            bookUrl: 'https://manga-library.test/book',
            origin: 'https://manga-library.test',
            name: 'Manga fixture',
            type: 2,
          );
          final chapters = _FixedChapters(database, [
            BookChapter(
              url: 'https://manga-library.test/chapter',
              baseUrl: 'https://manga-library.test',
              bookUrl: book.bookUrl,
              index: 0,
              title: 'Page fixture',
              imageUrls: [imageUrl],
            ),
          ]);
          activeChapters = chapters;
          final source = BookSource(
            bookSourceUrl: book.origin,
            bookSourceName: 'Manga library',
            jsLib: withLibrary
                ? '''
var libraryInitializations = 1;
function decodeManga(bytes) {
  if (libraryInitializations !== 1 || source.bookSourceName !== 'Manga library'
      || book.name !== 'Manga fixture' || bytes.length !== 3 || bytes[0] !== 1) {
    throw new Error('manga library context missing');
  }
  return ${jsonEncode(png)};
}
'''
                : null,
            ruleContent: jsonEncode({
              'imageDecode': withLibrary
                  ? 'return decodeManga(result);'
                  : 'return result;',
            }),
          );

          await tester.pumpWidget(
            MultiProvider(
              providers: [
                Provider<AppDatabase>.value(value: database),
                ChangeNotifierProvider<BookshelfProvider>.value(
                  value: bookshelf,
                ),
                ChangeNotifierProvider<ChapterProvider>.value(value: chapters),
                ChangeNotifierProvider<ReadConfigProvider>.value(value: config),
              ],
              child: MaterialApp(
                home: MangaReaderPage(book: book, source: source),
              ),
            ),
          );

          final renderedImage = find.byWidgetPredicate(
            (widget) => widget is RawImage && widget.image != null,
          );
          for (var attempt = 0; attempt < 100; attempt++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)),
            );
            await tester.pump(const Duration(milliseconds: 20));
            if (renderedImage.evaluate().isNotEmpty) break;
          }

          expect(requests, ['/page.png']);
          expect(renderedImage, findsOneWidget);
          expect(find.text('图片加载失败'), findsNothing);
          final image = tester.widget<Image>(find.byType(Image));
          expect((image.image as MemoryImage).bytes, png);
          expect(tester.takeException(), isNull);
          if (!withLibrary) {
            expect(JsRuntime.libraryCacheDiagnostics['idle'], 0);
          }

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
        }, http);
      } finally {
        // Dio owns a client local to the production request. Track and close
        // those clients here so native keep-alive timers cannot outlive this
        // test's FakeAsync zone and interfere with the next widget test.
        http.close();
        try {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(Duration.zero);
        } finally {
          activeChapters?.dispose();
          bookshelf.dispose();
          config.dispose();
          try {
            await tester.pump(Duration.zero);
            await tester.runAsync(() async {
              await server?.close(force: true);
            });
          } finally {
            try {
              await closeReaderTestDatabase(tester, database);
            } finally {
              SourceJsLibraryLoader.shared.resetForTesting();
            }
          }
        }
      }
    }
  }, skip: !hasJsRuntime);
}

/// Use only a loopback server rather than flutter_test's synthetic HTTP 400.
class _RealHttpOverrides extends HttpOverrides {
  final _clients = <HttpClient>[];

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context)..idleTimeout = Duration.zero;
    _clients.add(client);
    return client;
  }

  void close() {
    for (final client in _clients) {
      client.close(force: true);
    }
    _clients.clear();
  }
}

class _FixedChapters extends ChapterProvider {
  final List<BookChapter> fixedChapters;

  _FixedChapters(super.database, this.fixedChapters);

  @override
  List<BookChapter> get chapters => fixedChapters;

  @override
  Future<void> loadChapters({
    required Book book,
    BookSource? source,
    bool forceRefresh = false,
  }) async {}
}

/// Reader dispose must not write temporary progress into any filesystem path.
class _NoProgressBookshelf extends BookshelfProvider {
  _NoProgressBookshelf(super.database);

  @override
  Future<void> loadBooks() async {}

  @override
  Future<void> loadGroups() async {}

  @override
  void updateBookProgressSync(
    String bookUrl,
    int chapterIndex,
    int chapterPos,
    String? chapterTitle,
  ) {}
}

bool _canRunJsRuntime() {
  JsRuntime? runtime;
  try {
    runtime = JsRuntime.acquire();
    return runtime.evaluate('1 + 1')?.toString() == '2';
  } catch (_) {
    return false;
  } finally {
    if (runtime != null) JsRuntime.release(runtime);
  }
}
