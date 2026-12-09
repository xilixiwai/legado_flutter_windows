import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/model/web_service_book_binding.dart';
import 'package:legado_windows/model/web_service_reader_service.dart';

const _desktopUrl = 'https://desktop.example/existing-book';
const _migratedUrl = 'https://desktop.example/migrated-book';
const _serverA = 'http://android-a.example:1122';
const _serverB = 'http://android-b.example:1122';
const _remoteUrl = '/storage/emulated/0/Books/本地.epub';
const _pending = WebServiceBookProgress(
  chapterIndex: 7,
  charPos: 123456,
  durChapterTime: 100,
  chapterTitle: '第七章',
);
const _newerPending = WebServiceBookProgress(
  chapterIndex: 8,
  charPos: 654321,
  durChapterTime: 200,
  chapterTitle: '第八章',
);

List<BookChapter> _chapters(String label, int count) => [
  for (var index = 0; index < count; index++)
    BookChapter(
      url: 'chapter/$index',
      title: '$label-$index',
      baseUrl: _remoteUrl,
      bookUrl: _desktopUrl,
      index: index,
    ),
];

String _encodeChapters(String label, int count) => jsonEncode(
  _chapters(label, count).map((chapter) => chapter.toJson()).toList(),
);

String _legacyBindingKey(String bookUrl) =>
    'web_service_book_${md5.convert(utf8.encode(bookUrl))}';

void main() {
  late AppDatabase database;
  late CacheDao cacheDao;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    cacheDao = CacheDao(database);
    await BookDao(database).insertOrUpdateEntities([
      const Book(
        bookUrl: _desktopUrl,
        origin: 'https://desktop-source.example',
      ),
    ]);
  });

  tearDown(() async {
    await database.close().timeout(const Duration(seconds: 5));
  });

  Future<WebServiceBookBinding> bindA({
    WebServiceBookProgress? pending = _pending,
  }) async {
    await WebServiceReaderService.bindBook(
      cacheDao,
      bookUrl: _desktopUrl,
      serverUrl: _serverA,
      remoteBookUrl: _remoteUrl,
      name: '书名',
      author: '作者',
      remoteOrigin: 'loc_book',
      pendingRemoteProgress: pending,
    );
    return (await WebServiceReaderService.getBinding(cacheDao, _desktopUrl))!;
  }

  Future<int> totalChapterNum() async {
    final row = await database
        .customSelect(
          'SELECT total_chapter_num FROM books WHERE book_url = ?',
          variables: [const Variable<String>(_desktopUrl)],
        )
        .getSingle();
    return row.read<int>('total_chapter_num');
  }

  test('TOC and body namespaces separate servers and remote identities', () {
    String toc(String server, String remote) =>
        WebServiceReaderService.chapterSnapshotCacheKey(
          _desktopUrl,
          serverUrl: server,
          remoteBookUrl: remote,
        );
    String body(String server, String remote, int index) =>
        WebServiceReaderService.contentCacheKey(
          bookUrl: _desktopUrl,
          chapterUrl: 'chapter/1',
          serverUrl: server,
          remoteBookUrl: remote,
          remoteChapterIndex: index,
        );
    expect(toc(_serverA, _remoteUrl), isNot(toc(_serverB, _remoteUrl)));
    expect(toc('$_serverA///', _remoteUrl), toc(_serverA, _remoteUrl));
    expect(
      toc(_serverA, _remoteUrl),
      isNot(toc(_serverA, '/another/book.txt')),
    );
    expect(body(_serverA, _remoteUrl, 1), isNot(body(_serverB, _remoteUrl, 1)));
    expect(body('$_serverA///', _remoteUrl, 1), body(_serverA, _remoteUrl, 1));
    expect(body(_serverA, _remoteUrl, 1), isNot(body(_serverA, _remoteUrl, 2)));
    expect(
      body(_serverA, _remoteUrl, 1),
      isNot(body(_serverA, '/other.txt', 1)),
    );
  });

  test(
    'same normalized binding preserves original identity and pending metadata',
    () async {
      final original = await bindA();
      await WebServiceReaderService.bindBook(
        cacheDao,
        bookUrl: _desktopUrl,
        serverUrl: '$_serverA///',
      );
      final restored = await WebServiceReaderService.getBinding(
        cacheDao,
        _desktopUrl,
      );
      expect(restored!.toJson(), original.toJson());
      expect(restored.pendingRemoteCharPos, 123456);
      expect(restored.remoteBookUrl, _remoteUrl);
      expect(restored.remoteOrigin, 'loc_book');
    },
  );

  test(
    'server or remote URL change clears old metadata and pending progress',
    () async {
      await bindA();
      await WebServiceReaderService.bindBook(
        cacheDao,
        bookUrl: _desktopUrl,
        serverUrl: _serverB,
        remoteBookUrl: _remoteUrl,
      );
      var current = (await WebServiceReaderService.getBinding(
        cacheDao,
        _desktopUrl,
      ))!;
      expect(current.pendingRemoteProgress, isNull);
      expect(current.name, isEmpty);
      expect(current.author, isEmpty);
      expect(current.remoteOrigin, isEmpty);
      await WebServiceReaderService.bindBook(
        cacheDao,
        bookUrl: _desktopUrl,
        serverUrl: _serverB,
        remoteBookUrl: _remoteUrl,
        name: 'B 书名',
        author: 'B 作者',
        pendingRemoteProgress: _newerPending,
      );
      await WebServiceReaderService.bindBook(
        cacheDao,
        bookUrl: _desktopUrl,
        serverUrl: _serverB,
        remoteBookUrl: '/storage/emulated/0/another.txt',
      );
      current = (await WebServiceReaderService.getBinding(
        cacheDao,
        _desktopUrl,
      ))!;
      expect(current.pendingRemoteProgress, isNull);
      expect(current.name, isEmpty);
      expect(current.author, isEmpty);
    },
  );

  test(
    'rebind B cannot read A by fallback and B publishes active TOC mirror',
    () async {
      final bindingA = await bindA();
      await WebServiceReaderService.saveCachedChapters(
        cacheDao,
        bookUrl: _desktopUrl,
        chapters: _chapters('A', 2),
        binding: bindingA,
      );
      await WebServiceReaderService.bindBook(
        cacheDao,
        bookUrl: _desktopUrl,
        serverUrl: _serverB,
        remoteBookUrl: _remoteUrl,
      );
      expect(
        await WebServiceReaderService.getCachedChapters(
          cacheDao,
          bookUrl: _desktopUrl,
        ),
        isEmpty,
      );
      final fromA = await WebServiceReaderService.getCachedChapters(
        cacheDao,
        bookUrl: _desktopUrl,
        serverUrl: _serverA,
        remoteBookUrl: _remoteUrl,
      );
      expect(fromA.map((chapter) => chapter.title), ['A-0', 'A-1']);
      await WebServiceReaderService.saveCachedChapters(
        cacheDao,
        bookUrl: _desktopUrl,
        chapters: _chapters('B', 1),
      );
      final active = await WebServiceReaderService.getCachedChapters(
        cacheDao,
        bookUrl: _desktopUrl,
      );
      expect(active.single.title, 'B-0');
      final mirror = await cacheDao.getCacheValue(
        WebServiceReaderService.chapterSnapshotCacheKey(_desktopUrl),
      );
      expect((jsonDecode(mirror!) as List).single['title'], 'B-0');
      expect(await totalChapterNum(), 1);
    },
  );

  test(
    'late A snapshot cannot replace active B mirror or chapter denominator',
    () async {
      final bindingA = await bindA();
      await WebServiceReaderService.bindBook(
        cacheDao,
        bookUrl: _desktopUrl,
        serverUrl: _serverB,
        remoteBookUrl: _remoteUrl,
      );
      await WebServiceReaderService.saveCachedChapters(
        cacheDao,
        bookUrl: _desktopUrl,
        chapters: _chapters('B', 1),
      );
      await WebServiceReaderService.saveCachedChapters(
        cacheDao,
        bookUrl: _desktopUrl,
        chapters: _chapters('A-late', 3),
        binding: bindingA,
      );
      expect(await totalChapterNum(), 1);
      final active = await WebServiceReaderService.getCachedChapters(
        cacheDao,
        bookUrl: _desktopUrl,
      );
      expect(active.single.title, 'B-0');
      final mirror = await cacheDao.getCacheValue(
        WebServiceReaderService.chapterSnapshotCacheKey(_desktopUrl),
      );
      expect((jsonDecode(mirror!) as List).single['title'], 'B-0');
      final old = await WebServiceReaderService.getCachedChapters(
        cacheDao,
        bookUrl: _desktopUrl,
        binding: bindingA,
      );
      expect(old.map((chapter) => chapter.title), [
        'A-late-0',
        'A-late-1',
        'A-late-2',
      ]);
      expect(await totalChapterNum(), 1);
    },
  );

  test(
    'pending CAS rejects older layout and clears only the expected snapshot',
    () async {
      final old = await bindA();
      await WebServiceReaderService.bindBook(
        cacheDao,
        bookUrl: _desktopUrl,
        serverUrl: _serverA,
        pendingRemoteProgress: _newerPending,
      );
      expect(
        await WebServiceReaderService.consumePendingRemoteProgress(
          cacheDao,
          bookUrl: _desktopUrl,
          expectedBinding: old,
        ),
        isFalse,
      );
      final latest = (await WebServiceReaderService.getBinding(
        cacheDao,
        _desktopUrl,
      ))!;
      expect(latest.pendingRemoteProgress, _newerPending);
      expect(
        await WebServiceReaderService.consumePendingRemoteProgress(
          cacheDao,
          bookUrl: _desktopUrl,
          expectedBinding: latest,
        ),
        isTrue,
      );
      final consumed = (await WebServiceReaderService.getBinding(
        cacheDao,
        _desktopUrl,
      ))!;
      expect(
        consumed.toJson(),
        latest.copyWith(clearPendingRemoteProgress: true).toJson(),
      );
      expect(
        await WebServiceReaderService.consumePendingRemoteProgress(
          cacheDao,
          bookUrl: _desktopUrl,
          expectedBinding: latest,
        ),
        isFalse,
      );
    },
  );

  test(
    'pending CAS cannot consume an identical position from a different server',
    () async {
      final old = await bindA();
      await WebServiceReaderService.bindBook(
        cacheDao,
        bookUrl: _desktopUrl,
        serverUrl: _serverB,
        remoteBookUrl: _remoteUrl,
        pendingRemoteProgress: _pending,
      );
      expect(
        await WebServiceReaderService.consumePendingRemoteProgress(
          cacheDao,
          bookUrl: _desktopUrl,
          expectedBinding: old,
        ),
        isFalse,
      );
      expect(
        (await WebServiceReaderService.getBinding(
          cacheDao,
          _desktopUrl,
        ))!.pendingRemoteProgress,
        _pending,
      );
    },
  );

  test(
    'legacy server binding reads old TOC and upgrades into its original scope',
    () async {
      await cacheDao.saveCache(
        _legacyBindingKey(_desktopUrl),
        '$_serverA///',
        0,
        bookUrl: _desktopUrl,
        kind: 'webbind',
      );
      await cacheDao.saveCache(
        WebServiceReaderService.chapterSnapshotCacheKey(_desktopUrl),
        _encodeChapters('legacy', 2),
        0,
        bookUrl: _desktopUrl,
        kind: 'chapterSnapshot',
      );
      final legacy = (await WebServiceReaderService.getBinding(
        cacheDao,
        _desktopUrl,
      ))!;
      expect(legacy.isLegacy, isTrue);
      expect(legacy.serverUrl, _serverA);
      expect(legacy.remoteBookUrl, _desktopUrl);
      expect(
        await WebServiceReaderService.getCachedChapters(
          cacheDao,
          bookUrl: _desktopUrl,
        ),
        hasLength(2),
      );
      await WebServiceReaderService.bindBook(
        cacheDao,
        bookUrl: _desktopUrl,
        serverUrl: _serverA,
        name: '升级元数据',
        pendingRemoteProgress: _pending,
      );
      final upgraded = (await WebServiceReaderService.getBinding(
        cacheDao,
        _desktopUrl,
      ))!;
      expect(upgraded.isLegacy, isFalse);
      expect(upgraded.remoteBookUrl, _desktopUrl);
      expect(upgraded.pendingRemoteProgress, _pending);
      final scoped = await cacheDao.getCacheValue(
        WebServiceReaderService.chapterSnapshotCacheKey(
          _desktopUrl,
          serverUrl: _serverA,
          remoteBookUrl: _desktopUrl,
        ),
      );
      expect(scoped, isNotNull);
      expect(
        (await WebServiceReaderService.getCachedChapters(
          cacheDao,
          bookUrl: _desktopUrl,
        )).map((chapter) => chapter.title),
        ['legacy-0', 'legacy-1'],
      );
    },
  );

  test(
    'cache URL migration preserves Android raw identity, pending and scoped TOC',
    () async {
      final original = await bindA();
      await WebServiceReaderService.saveCachedChapters(
        cacheDao,
        bookUrl: _desktopUrl,
        chapters: _chapters('before-copy', 2)
            .map(
              (chapter) => chapter.copyWith(
                url: 'https://desktop.example/${chapter.url}',
                baseUrl: _desktopUrl,
              ),
            )
            .toList(),
      );
      expect(
        await WebServiceReaderService.copyBookCaches(
          cacheDao,
          oldBookUrl: _desktopUrl,
          newBookUrl: _migratedUrl,
          targetSourceUrl: 'https://moved.example',
        ),
        3,
      );
      final copied = (await WebServiceReaderService.getBinding(
        cacheDao,
        _migratedUrl,
      ))!;
      expect(copied.toJson(), original.toJson());
      expect(copied.remoteBookUrl, _remoteUrl);
      final chapters = await WebServiceReaderService.getCachedChapters(
        cacheDao,
        bookUrl: _migratedUrl,
      );
      expect(chapters.map((chapter) => chapter.title), [
        'before-copy-0',
        'before-copy-1',
      ]);
      expect(
        chapters.map((chapter) => chapter.bookUrl),
        everyElement(_migratedUrl),
      );
      expect(chapters.map((chapter) => chapter.url), [
        'https://moved.example/chapter/0',
        'https://moved.example/chapter/1',
      ]);
      expect(chapters.map((chapter) => chapter.remoteChapterIndex), [0, 1]);
      final mirror =
          jsonDecode(
                (await cacheDao.getCacheByKey(
                  WebServiceReaderService.chapterSnapshotCacheKey(_migratedUrl),
                ))!.value!,
              )
              as List;
      expect(mirror.first['url'], chapters.first.url);
      expect(
        await cacheDao.getCacheValue(
          WebServiceReaderService.chapterSnapshotCacheKey(
            _migratedUrl,
            serverUrl: _serverA,
            remoteBookUrl: _remoteUrl,
          ),
        ),
        isNotNull,
      );
    },
  );

  test(
    'copying legacy binding keeps old desktop URL as its Android identity',
    () async {
      await cacheDao.saveCache(
        _legacyBindingKey(_desktopUrl),
        _serverA,
        0,
        bookUrl: _desktopUrl,
        kind: 'webbind',
      );
      await cacheDao.saveCache(
        WebServiceReaderService.chapterSnapshotCacheKey(_desktopUrl),
        _encodeChapters('legacy-copy', 1),
        0,
        bookUrl: _desktopUrl,
        kind: 'chapterSnapshot',
      );
      await WebServiceReaderService.copyBookCaches(
        cacheDao,
        oldBookUrl: _desktopUrl,
        newBookUrl: _migratedUrl,
      );
      final copied = (await WebServiceReaderService.getBinding(
        cacheDao,
        _migratedUrl,
      ))!;
      expect(copied.remoteBookUrl, _desktopUrl);
      expect(copied.serverUrl, _serverA);
      final chapters = await WebServiceReaderService.getCachedChapters(
        cacheDao,
        bookUrl: _migratedUrl,
      );
      expect(chapters.single.title, 'legacy-copy-0');
      expect(chapters.single.bookUrl, _migratedUrl);
    },
  );

  test(
    'expired and corrupt scoped snapshots safely return an empty list',
    () async {
      await bindA();
      final key = WebServiceReaderService.chapterSnapshotCacheKey(
        _desktopUrl,
        serverUrl: _serverA,
        remoteBookUrl: _remoteUrl,
      );
      for (final value in [
        (_encodeChapters('expired', 1), 1),
        ('{invalid-json', 0),
        ('{"not":"a-list"}', 0),
      ]) {
        await cacheDao.saveCache(
          key,
          value.$1,
          value.$2,
          bookUrl: _desktopUrl,
          kind: 'chapterSnapshot',
        );
        expect(
          await WebServiceReaderService.getCachedChapters(
            cacheDao,
            bookUrl: _desktopUrl,
          ),
          isEmpty,
        );
      }
    },
  );

  test(
    'unbind removes active mirror so an unbound read cannot use old TOC',
    () async {
      final binding = await bindA();
      await WebServiceReaderService.saveCachedChapters(
        cacheDao,
        bookUrl: _desktopUrl,
        chapters: _chapters('bound', 1),
      );
      await WebServiceReaderService.unbindBook(cacheDao, _desktopUrl);
      expect(
        await WebServiceReaderService.getBinding(cacheDao, _desktopUrl),
        isNull,
      );
      expect(
        await cacheDao.getCacheValue(
          WebServiceReaderService.chapterSnapshotCacheKey(_desktopUrl),
        ),
        isNull,
      );
      expect(
        await WebServiceReaderService.getCachedChapters(
          cacheDao,
          bookUrl: _desktopUrl,
        ),
        isEmpty,
      );
      expect(
        await WebServiceReaderService.getCachedChapters(
          cacheDao,
          bookUrl: _desktopUrl,
          binding: binding,
        ),
        hasLength(1),
      );
    },
  );
}
