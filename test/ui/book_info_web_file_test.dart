import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_windows/data/database/app_database.dart' hide BookSource;
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/entities/search_book.dart';
import 'package:legado_windows/providers/book_source_provider.dart';
import 'package:legado_windows/providers/book_detail_provider.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/chapter_provider.dart';
import 'package:legado_windows/ui/book_info/book_info_page.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/utils/path_utils.dart';

import '../helpers/reader_lifecycle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late AppDatabase database;
  late BookSourceProvider sources;
  late HttpServer server;
  late String baseUrl;
  late _SavePicker picker;
  late FilePickerPlatform originalPicker;
  final requests = <String>[];
  var fixtureIndex = 0;
  var databaseClosed = false;
  Future<void> Function()? closeCurrentDetail;
  final bytes = utf8.encode('第一章 文件源回归\n这是下载后在本地书架中的正文。');
  final epubBytes = ZipEncoder().encode(
    Archive()
      ..addFile(ArchiveFile.string('mimetype', 'application/epub+zip'))
      ..addFile(
        ArchiveFile.string(
          'META-INF/container.xml',
          '''<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container" version="1.0"><rootfiles><rootfile full-path="content.opf" media-type="application/oebps-package+xml"/></rootfiles></container>''',
        ),
      )
      ..addFile(
        ArchiveFile.string(
          'content.opf',
          '''<package xmlns="http://www.idpf.org/2007/opf" version="2.0" unique-identifier="id"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier id="id">download-fixture</dc:identifier><dc:title>下载测试书</dc:title><dc:language>zh</dc:language></metadata><manifest><item id="ch" href="chapter.xhtml" media-type="application/xhtml+xml"/></manifest><spine><itemref idref="ch"/></spine></package>''',
        ),
      )
      ..addFile(
        ArchiveFile.string(
          'chapter.xhtml',
          '<html xmlns="http://www.w3.org/1999/xhtml"><body><h1>第一章</h1><p>下载测试正文。</p></body></html>',
        ),
      ),
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    directory = await Directory.systemTemp.createTemp('legado-file-source-');
    PathUtils.init(projectRoot: directory.path);
    database = AppDatabase.forTesting(NativeDatabase.memory());
    databaseClosed = false;
    sources = BookSourceProvider(database);
    await sources.loadSources();
    originalPicker = FilePickerPlatform.instance;
    picker = _SavePicker(directory);
    FilePickerPlatform.instance = picker;
    requests.clear();
    // DioHelper keeps per-host Future gates; distinct loopback hosts prevent a
    // completed gate created in an earlier FakeAsync zone from being reused.
    server = await HttpServer.bind(
      InternetAddress('127.0.0.${++fixtureIndex}'),
      0,
    );
    baseUrl = 'http://${server.address.host}:${server.port}';
    unawaited(() async {
      await for (final request in server) {
        requests.add(request.uri.path);
        request.response.persistentConnection = false;
        if (request.uri.path == '/detail') {
          request.response.headers.contentType = ContentType.html;
          request.response.write('''<h1>下载测试书</h1>
            <a class="file" href="/book.txt">txt</a>
            <a class="file" href="/book.epub">epub</a>
            <a class="file" href="/archive.zip">zip</a>''');
        } else {
          request.response.add(
            request.uri.path == '/book.epub' ? epubBytes : bytes,
          );
        }
        await request.response.close();
      }
    }());
    await sources.importFromJson(
      jsonEncode({
        'bookSourceUrl': '$baseUrl/source',
        'bookSourceName': '下载回归书源',
        'bookSourceType': 3,
        'ruleBookInfo': {'name': 'h1@text', 'downloadUrls': 'a.file@href'},
      }),
    );
  });

  tearDown(() async {
    FilePickerPlatform.instance = originalPicker;
    await server.close(force: true);
    sources.dispose();
    if (!databaseClosed) {
      await database.close().timeout(const Duration(seconds: 5));
    }
    PathUtils.init();
    await directory.delete(recursive: true);
  });

  void testFileWidgets(String description, WidgetTesterCallback callback) {
    testNetworkWidgets(description, (tester) async {
      closeCurrentDetail = null;
      try {
        await callback(tester);
      } finally {
        // Finish before Flutter verifies that the widget test has no timers.
        await closeCurrentDetail?.call();
      }
    });
  }

  Future<void> pumpDetail(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Future<void> closeDetail() async {
      if (databaseClosed) return;
      try {
        await tester.pumpWidget(const SizedBox.shrink());
      } finally {
        // Provider disposal cancels the last Drift listener in FakeAsync.
        await closeReaderTestDatabase(tester, database);
        databaseClosed = true;
      }
    }

    closeCurrentDetail = closeDetail;
    addTearDown(closeDetail);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: database),
          ChangeNotifierProvider(create: (_) => BookshelfProvider(database)),
          ChangeNotifierProvider(create: (_) => BookDetailProvider(database)),
          ChangeNotifierProvider(create: (_) => ChapterProvider(database)),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: BookInfoPage(
            source: sources.allSources.single,
            searchBook: SearchBook(
              bookUrl: '$baseUrl/detail',
              origin: '$baseUrl/source',
              name: '下载测试书',
            ),
          ),
        ),
      ),
    );
    await waitFor(tester, () => find.text('选择文件下载（3）').evaluate().isNotEmpty);
    expect(find.text('开始阅读'), findsNothing);
    expect(find.text('加入书架'), findsNothing);
    expect(requests, ['/detail'], reason: '文件源不应预加载目录');
  }

  testFileWidgets(
    'detail choice downloads bytes, saves TXT and imports local shelf',
    (tester) async {
      await pumpDetail(tester);
      await tester.tap(find.text('选择文件下载（3）'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('book.txt'));
      await waitFor(
        tester,
        () => find.text('下载完成，已加入本地书架').evaluate().isNotEmpty,
      );
      final books = await tester.runAsync(
        () => BookDao(database).getAllBooks(),
      );
      expect(books, hasLength(1));
      expect(
        books!.single.bookUrl,
        'local://${directory.path}${Platform.pathSeparator}book.txt',
      );
      expect(picker.savedBytes, bytes);
      expect(requests, ['/detail', '/book.txt']);
    },
  );

  testFileWidgets('unsupported extension is saved without a bookshelf record', (
    tester,
  ) async {
    await pumpDetail(tester);
    await tester.tap(find.text('选择文件下载（3）'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('archive.zip'));
    await waitFor(
      tester,
      () => find.text('文件已保存：archive.zip').evaluate().isNotEmpty,
    );
    final books = await tester.runAsync(() => BookDao(database).getAllBooks());
    expect(books, isEmpty);
    expect(picker.savedBytes, bytes);
    expect(requests, ['/detail', '/archive.zip']);
  });

  testFileWidgets('canceling save leaves the bookshelf empty', (tester) async {
    picker.cancel = true;
    await pumpDetail(tester);
    await tester.tap(find.text('选择文件下载（3）'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('book.txt'));
    await waitFor(tester, () => picker.calls == 1);
    final books = await tester.runAsync(() => BookDao(database).getAllBooks());
    expect(books, isEmpty);
  });

  testFileWidgets(
    'EPUB selection saves original ZIP bytes and imports locally',
    (tester) async {
      await pumpDetail(tester);
      await tester.tap(find.text('选择文件下载（3）'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('book.epub'));
      await waitFor(
        tester,
        () => find.text('下载完成，已加入本地书架').evaluate().isNotEmpty,
      );
      final books = await tester.runAsync(
        () => BookDao(database).getAllBooks(),
      );
      expect(books, hasLength(1));
      expect(books!.single.bookUrl, endsWith('book.epub'));
      expect(picker.savedBytes, epubBytes);
      expect(
        utf8.decode(
          ZipDecoder()
              .decodeBytes(picker.savedBytes!)
              .findFile('mimetype')!
              .content,
        ),
        'application/epub+zip',
      );
      expect(requests, ['/detail', '/book.epub']);
    },
  );
}

class _RealHttpOverrides extends HttpOverrides {
  final clients = <HttpClient>[];
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context)..idleTimeout = Duration.zero;
    clients.add(client);
    return client;
  }

  void close() {
    for (final client in clients) {
      client.close(force: true);
    }
  }
}

void testNetworkWidgets(String description, WidgetTesterCallback callback) {
  testWidgets(description, (tester) async {
    final http = _RealHttpOverrides();
    try {
      await HttpOverrides.runWithHttpOverrides(() => callback(tester), http);
    } finally {
      http.close();
    }
  });
}

Future<void> waitFor(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 250; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 20));
    if (ready()) return;
  }
  fail('文件下载界面未达到预期状态');
}

class _SavePicker extends FilePickerPlatform {
  _SavePicker(this.directory);
  final Directory directory;
  bool cancel = false;
  int calls = 0;
  Uint8List? savedBytes;

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    calls++;
    if (cancel) return null;
    final file = File('${directory.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(bytes);
    savedBytes = bytes;
    return file.uri;
  }
}
