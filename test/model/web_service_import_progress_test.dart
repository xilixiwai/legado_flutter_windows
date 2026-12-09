import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart'
    hide Book, BookSource;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/web_service_book_binding.dart';
import 'package:legado_windows/model/web_service_import_service.dart';
import 'package:legado_windows/model/web_service_reader_service.dart';
import 'package:legado_windows/utils/source_type_utils.dart';

void main() {
  late AppDatabase database;
  late BookDao books;
  late CacheDao caches;
  late WebServiceImportService service;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    books = BookDao(database);
    caches = CacheDao(database);
    service = WebServiceImportService(database);
  });

  tearDown(() async {
    await database.close().timeout(const Duration(seconds: 5));
  });

  test('accepts Android text/local/archive flags and legacy text only', () {
    for (final type in [0, 8, 264, 776, 8 | 16 | 256 | 512 | 1024]) {
      expect(
        WebServiceImportService.isSupportedTextBook(
          Book(bookUrl: '/storage/book.txt', type: type),
        ),
        isTrue,
        reason: 'Android text flags: $type',
      );
    }
    for (final type in [1, 2, 256, 32, 64, 128, 40, 72, 136, 8 | 2048, -1]) {
      expect(
        WebServiceImportService.isSupportedTextBook(
          Book(bookUrl: '/storage/book.txt', type: type),
        ),
        isFalse,
        reason: 'Nontext/unknown flags must not enter text reader: $type',
      );
    }
  });

  test('rejects media source types and video even with legacy text flag', () {
    const book = Book(bookUrl: 'https://example.com/book/1');
    for (final sourceType in [1, 2, 3]) {
      expect(
        WebServiceImportService.isSupportedTextBook(
          book,
          source: BookSource(
            bookSourceUrl: 'https://example.com',
            bookSourceType: sourceType,
          ),
        ),
        isFalse,
      );
    }
    expect(
      WebServiceImportService.isSupportedTextBook(
        const Book(bookUrl: 'https://example.com/movie.mp4', type: 8),
      ),
      isFalse,
    );
  });

  test(
    'TXT and archived EPUB import with safe desktop identities and bindings',
    () async {
      const remoteTxt = Book(
        bookUrl: '/storage/emulated/0/books/本地.txt',
        origin: 'loc_book',
        name: 'TXT',
        author: '甲',
        type: 264,
        durChapterIndex: 14,
        durChapterPos: 123456,
        durChapterTime: 900,
        durChapterTitle: '第十四章',
      );
      const remoteEpub = Book(
        bookUrl: 'content://media/external/book.epub',
        tocUrl: '/storage/emulated/0/book.epub',
        origin: 'loc_book',
        name: 'EPUB',
        author: '乙',
        type: 776,
        durChapterIndex: 22,
        durChapterPos: 234567,
        durChapterTime: 901,
      );

      final result = await service.importBooks(
        const [remoteTxt, remoteEpub],
        const [],
        serverUrl: 'https://phone.example///',
        sourceOverrides: {remoteTxt.bookUrl: 'https://unrelated.example'},
      );

      expect(result.imported, 2);
      expect(result.skippedLocal, 0);
      expect(result.skippedUnsupported, 0);
      expect(result.unmatched, 0);
      for (final remote in [remoteTxt, remoteEpub]) {
        final desktopUrl = WebServiceBookBinding.localBookUrl(
          'https://phone.example',
          remote.bookUrl,
        );
        final desktop = await books.getBookEntityByUrl(desktopUrl);
        expect(desktop, isNotNull);
        expect(
          desktop!.bookUrl,
          startsWith('https://web-service.invalid/books/'),
        );
        expect(desktop.bookUrl.endsWith('.epub'), isFalse);
        expect(desktop.tocUrl, isEmpty);
        expect(desktop.origin, WebServiceBookBinding.localOrigin);
        expect(desktop.durChapterIndex, remote.durChapterIndex);
        expect(
          desktop.durChapterPos,
          0,
          reason: 'Android character offset must never become a desktop page',
        );
        final binding = await WebServiceReaderService.getBinding(
          caches,
          desktopUrl,
        );
        expect(binding!.remoteBookUrl, remote.bookUrl);
        expect(binding.serverUrl, 'https://phone.example');
        expect(binding.name, remote.name);
        expect(binding.author, remote.author);
        expect(binding.remoteOrigin, 'loc_book');
        expect(binding.pendingRemoteCharPos, remote.durChapterPos);
        expect(binding.pendingRemoteChapterIndex, remote.durChapterIndex);
        expect(binding.pendingRemoteDurChapterTime, remote.durChapterTime);
      }
      expect(await books.getBookEntityByUrl(remoteTxt.bookUrl), isNull);
      expect(await books.getBookEntityByUrl(remoteEpub.bookUrl), isNull);
    },
  );

  test(
    'Android local flag routes an HTTP looking local identity through service',
    () async {
      const remote = Book(
        bookUrl: 'https://phone-storage.example/book.epub',
        type: 264,
        name: '服务书籍',
        author: '作者',
      );
      expect(WebServiceImportService.isLocalBook(remote), isTrue);
      await service.importBooks(
        const [remote],
        const [],
        serverUrl: 'https://phone.example',
      );
      final saved = (await books.getAllBookEntities()).single;
      expect(saved.bookUrl, isNot(remote.bookUrl));
      expect(saved.origin, WebServiceBookBinding.localOrigin);
    },
  );

  test('local text without server is safely skipped', () async {
    final result = await service.importBooks(const [
      Book(bookUrl: '/storage/emulated/0/book.txt', type: 264),
    ], const []);
    expect(result.skippedLocal, 1);
    expect(result.imported, 0);
    expect(await books.getAllBookEntities(), isEmpty);
  });

  test(
    'legacy HTTP local EPUB is isolated from Windows file routing',
    () async {
      const remote = Book(
        bookUrl: 'https://phone-files.example/legacy.epub',
        origin: 'loc_book',
        type: 0,
        name: '旧版本地书',
      );
      expect(WebServiceImportService.isLocalBook(remote), isTrue);
      await service.importBooks(
        const [remote],
        const [],
        serverUrl: 'https://phone.example',
      );
      final saved = (await books.getAllBookEntities()).single;
      expect(saved.bookUrl, startsWith('https://web-service.invalid/books/'));
      expect(saved.origin, WebServiceBookBinding.localOrigin);
      expect(saved.bookUrl.endsWith('.epub'), isFalse);
      expect(
        (await WebServiceReaderService.getBinding(
          caches,
          saved.bookUrl,
        ))!.remoteBookUrl,
        remote.bookUrl,
      );
    },
  );

  test(
    'empty direct-import identity is skipped while its valid peer imports',
    () async {
      final result = await service.importBooks(
        const [
          Book(bookUrl: '   ', type: 264, name: '无地址'),
          Book(bookUrl: '/storage/valid.txt', type: 264, name: '有效书籍'),
        ],
        const [],
        serverUrl: 'https://phone.example',
      );
      expect(result.imported, 1);
      expect(result.skippedUnsupported, 1);
      expect((await books.getAllBookEntities()).single.name, '有效书籍');
    },
  );

  test(
    'invalid remote progress keeps local page and does not abort valid peer',
    () async {
      const desktop = Book(
        bookUrl: 'https://site.example/invalid-progress',
        origin: 'https://site.example',
        name: '原有书籍',
        author: '作者',
        durChapterIndex: 4,
        durChapterPos: 12,
        durChapterTime: 200,
        durChapterTitle: '本机第四章',
      );
      await books.insertOrUpdateEntity(desktop);
      final result = await service.importBooks(
        [
          desktop.copyWith(
            durChapterIndex: -1,
            durChapterPos: 98765,
            durChapterTime: 999,
          ),
          const Book(
            bookUrl: 'https://site.example/valid-peer',
            origin: 'https://site.example',
            name: '有效书籍',
            author: '另一位作者',
            durChapterIndex: 3,
            durChapterPos: 54321,
            durChapterTime: 1000,
          ),
        ],
        const [],
        serverUrl: 'https://phone.example',
      );
      expect(result.merged, 1);
      expect(result.imported, 1);
      final saved = (await books.getBookEntityByUrl(desktop.bookUrl))!;
      expect(saved.durChapterIndex, desktop.durChapterIndex);
      expect(saved.durChapterPos, desktop.durChapterPos);
      expect(saved.durChapterTime, desktop.durChapterTime);
      expect(saved.durChapterTitle, desktop.durChapterTitle);
      expect(
        (await WebServiceReaderService.getBinding(
          caches,
          desktop.bookUrl,
        ))!.pendingRemoteProgress,
        isNull,
      );
      expect(
        (await books.getBookEntityByUrl(
          'https://site.example/valid-peer',
        ))!.durChapterPos,
        0,
      );
    },
  );

  test(
    'new book with invalid remote progress initializes safe desktop progress',
    () async {
      await service.importBooks(
        const [
          Book(
            bookUrl: '/storage/negative.txt',
            type: 264,
            durChapterIndex: 7,
            durChapterPos: -9,
            durChapterTime: 800,
          ),
        ],
        const [],
        serverUrl: 'https://phone.example',
      );
      final saved = (await books.getAllBookEntities()).single;
      expect(saved.durChapterIndex, 0);
      expect(saved.durChapterPos, 0);
      expect(saved.durChapterTime, 0);
      expect(
        (await WebServiceReaderService.getBinding(
          caches,
          saved.bookUrl,
        ))!.pendingRemoteProgress,
        isNull,
      );
    },
  );

  test(
    'service rejects media flags and matched media sources before saving',
    () async {
      final result = await service.importBooks(
        const [
          Book(bookUrl: '/storage/audio.txt', type: 8 | 32),
          Book(bookUrl: '/storage/manga.epub', type: 8 | 64),
          Book(bookUrl: 'https://files.example/1', type: 128),
          Book(
            bookUrl: 'https://audio.example/1',
            origin: 'https://audio.example',
          ),
          Book(bookUrl: 'https://video.example/book.mp4', type: 8),
        ],
        const [
          BookSource(
            bookSourceUrl: 'https://audio.example',
            bookSourceType: SourceTypeUtils.bookSourceTypeAudio,
          ),
        ],
        serverUrl: 'https://phone.example',
      );
      expect(result.skippedUnsupported, 5);
      expect(result.skippedLocal, 0);
      expect(result.imported, 0);
      expect(await books.getAllBookEntities(), isEmpty);
      expect(await caches.getAllCaches(), isEmpty);
    },
  );

  test(
    'deselected Android media source and text override cannot admit media',
    () async {
      const remote = Book(
        bookUrl: 'https://audio.example/book',
        origin: 'https://audio.example',
        type: 0,
      );
      const textSource = BookSource(bookSourceUrl: 'https://text.example');
      final result = await service.importBooks(
        const [remote],
        const [textSource],
        knownRemoteSources: const [
          BookSource(
            bookSourceUrl: 'https://audio.example',
            bookSourceType: SourceTypeUtils.bookSourceTypeAudio,
          ),
        ],
        sourceOverrides: {remote.bookUrl: textSource.bookSourceUrl},
        serverUrl: 'https://phone.example',
      );
      expect(result.skippedUnsupported, 1);
      expect(result.imported, 0);
      expect(await books.getAllBookEntities(), isEmpty);
    },
  );

  test(
    'same Android local URL on separate servers produces separate shelf books',
    () async {
      const remote = Book(
        bookUrl: '/storage/emulated/0/book.txt',
        type: 264,
        name: '同名',
        author: '同作者',
      );
      await service.importBooks(
        const [remote],
        const [],
        serverUrl: 'https://phone-a.example',
      );
      await service.importBooks(
        const [remote],
        const [],
        serverUrl: 'https://phone-b.example',
      );
      final repeated = await service.importBooks(
        const [remote],
        const [],
        serverUrl: 'https://phone-a.example///',
      );
      expect(repeated.merged, 1);
      final saved = await books.getAllBookEntities();
      expect(saved, hasLength(2));
      expect(saved.map((book) => book.bookUrl).toSet(), hasLength(2));
      final servers = <String>{};
      for (final book in saved) {
        servers.add(
          (await WebServiceReaderService.getBinding(
            caches,
            book.bookUrl,
          ))!.serverUrl,
        );
      }
      expect(servers, {'https://phone-a.example', 'https://phone-b.example'});
    },
  );

  test(
    'local phone text never name merges with a real Windows local file',
    () async {
      const desktop = Book(
        bookUrl: 'local://C:/books/同名.epub',
        name: '同名',
        author: '同作者',
        durChapterPos: 12,
        durChapterTime: 200,
      );
      await books.insertOrUpdateEntity(desktop);
      final result = await service.importBooks(
        const [
          Book(
            bookUrl: '/storage/emulated/0/同名.epub',
            type: 264,
            name: '同名',
            author: '同作者',
            durChapterPos: 87654,
            durChapterTime: 300,
          ),
        ],
        const [],
        serverUrl: 'https://phone.example',
      );
      expect(result.imported, 1);
      expect(result.merged, 0);
      expect(await books.getAllBookEntities(), hasLength(2));
      expect(
        (await books.getBookEntityByUrl(desktop.bookUrl))!.durChapterPos,
        12,
      );
      expect(
        await WebServiceReaderService.getBinding(caches, desktop.bookUrl),
        isNull,
      );
    },
  );

  test(
    'merge retains desktop URL/customizations and raw remote progress identity',
    () async {
      const desktop = Book(
        bookUrl: 'https://site.example/desktop/book',
        origin: 'https://site.example/desktop/source',
        name: '同一本书',
        author: '同作者',
        group: 4,
        order: 5,
        originOrder: 6,
        customTag: '自定义标签',
        customCoverUrl: 'https://cover.example/custom',
        customIntro: '本机介绍',
        readConfig: '{"fontSize":20}',
        durChapterIndex: 3,
        durChapterPos: 7,
        durChapterTime: 100,
      );
      const remote = Book(
        bookUrl: 'https://site.example/android/book',
        origin: 'https://site.example/android/source',
        name: '同一本书',
        author: '同作者',
        type: 8,
        durChapterIndex: 16,
        durChapterPos: 999999,
        durChapterTitle: '安卓第十六章',
        durChapterTime: 200,
      );
      await books.insertOrUpdateEntity(desktop);
      final result = await service.importBooks(
        const [remote],
        const [],
        serverUrl: 'https://phone.example',
      );
      expect(result.merged, 1);
      final saved = (await books.getBookEntityByUrl(desktop.bookUrl))!;
      expect(await books.getBookEntityByUrl(remote.bookUrl), isNull);
      expect(saved.group, desktop.group);
      expect(saved.order, desktop.order);
      expect(saved.originOrder, desktop.originOrder);
      expect(saved.customTag, desktop.customTag);
      expect(saved.customCoverUrl, desktop.customCoverUrl);
      expect(saved.customIntro, desktop.customIntro);
      expect(saved.readConfig, desktop.readConfig);
      expect(saved.durChapterIndex, 16);
      expect(saved.durChapterPos, 0);
      expect(saved.durChapterTime, 200);
      final binding = (await WebServiceReaderService.getBinding(
        caches,
        desktop.bookUrl,
      ))!;
      expect(binding.remoteBookUrl, remote.bookUrl);
      expect(binding.name, remote.name);
      expect(binding.author, remote.author);
      expect(binding.remoteOrigin, remote.origin);
      expect(
        binding.pendingRemoteProgress,
        const WebServiceBookProgress(
          chapterIndex: 16,
          charPos: 999999,
          durChapterTime: 200,
          chapterTitle: '安卓第十六章',
        ),
      );
    },
  );

  for (final remoteTime in [100, 200]) {
    test(
      'remote timestamp $remoteTime preserves newer/equal local page and pending',
      () async {
        const desktop = Book(
          bookUrl: 'https://site.example/book',
          origin: 'https://site.example',
          name: '书',
          author: '作者',
          durChapterIndex: 5,
          durChapterPos: 11,
          durChapterTitle: '本机第五章',
          durChapterTime: 200,
        );
        const pending = WebServiceBookProgress(
          chapterIndex: 4,
          charPos: 5678,
          durChapterTime: 150,
        );
        await books.insertOrUpdateEntity(desktop);
        await WebServiceReaderService.bindBook(
          caches,
          bookUrl: desktop.bookUrl,
          serverUrl: 'https://phone.example',
          remoteBookUrl: desktop.bookUrl,
          name: desktop.name,
          author: desktop.author,
          pendingRemoteProgress: pending,
        );
        await service.importBooks(
          [
            desktop.copyWith(
              durChapterIndex: 40,
              durChapterPos: 999999,
              durChapterTime: remoteTime,
              durChapterTitle: '安卓第四十章',
            ),
          ],
          const [],
          serverUrl: 'https://phone.example',
        );

        final saved = (await books.getBookEntityByUrl(desktop.bookUrl))!;
        expect(saved.durChapterIndex, desktop.durChapterIndex);
        expect(saved.durChapterPos, desktop.durChapterPos);
        expect(saved.durChapterTime, desktop.durChapterTime);
        expect(saved.durChapterTitle, desktop.durChapterTitle);
        expect(
          (await WebServiceReaderService.getBinding(
            caches,
            desktop.bookUrl,
          ))!.pendingRemoteProgress,
          pending,
        );
      },
    );
  }
}
