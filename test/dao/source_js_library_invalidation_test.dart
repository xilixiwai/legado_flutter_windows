import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/source_js_binding.dart';
import 'package:legado_windows/analyzer/source_js_library_loader.dart';
import 'package:legado_windows/data/dao/book_source_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';

void main() {
  const url = 'https://library-source.test';
  const script = 'var originalLibrary = true;';
  final loader = SourceJsLibraryLoader.shared;
  late AppDatabase database;
  late BookSourceDao dao;

  BookSourcesCompanion source({String key = url, String? library = script}) =>
      BookSourcesCompanion.insert(
        bookSourceUrl: key,
        bookSourceName: 'Library source',
        jsLib: Value(library),
      );

  Future<PreparedJsLibrary> prepare([String key = url]) async =>
      (await loader.prepare(key, script))!;

  setUp(() {
    loader.resetForTesting();
    database = AppDatabase.forTesting(NativeDatabase.memory());
    dao = BookSourceDao(database);
  });

  tearDown(() async {
    loader.resetForTesting();
    await database.close();
  });

  test(
    'insert invalidates a previously prepared different declaration',
    () async {
      final before = await prepare();
      await dao.insertBookSource(
        source(library: 'var insertedLibrary = true;'),
      );
      expect((await prepare()).generation, isNot(before.generation));
    },
  );

  test('update invalidates changed jsLib through the actual DAO', () async {
    await dao.insertBookSource(source());
    final before = await prepare();
    await dao.updateBookSource(
      BookSourcesCompanion(
        bookSourceUrl: const Value(url),
        jsLib: const Value('var replacementLibrary = true;'),
      ),
    );
    expect((await prepare()).generation, isNot(before.generation));
  });

  test(
    'partial update with match URL also invalidates changed jsLib',
    () async {
      await dao.insertBookSource(source());
      final before = await prepare();
      await dao.updateBookSource(
        const BookSourcesCompanion(jsLib: Value('var partialLibrary = true;')),
        url,
      );
      expect((await prepare()).generation, isNot(before.generation));
    },
  );

  test(
    'unrelated writes and an unchanged jsLib preserve the warm library',
    () async {
      await dao.insertBookSource(source());
      final before = await prepare();
      await dao.updateBookSource(
        const BookSourcesCompanion(
          bookSourceUrl: Value(url),
          jsLib: Value(script),
          bookSourceName: Value('Renamed source'),
        ),
      );
      await dao.updateBookSourceVariable(url, '{"token":"changed"}');
      await dao.enableBookSource(url, false);
      await dao.enableAllBookSources(true);
      await dao.updateLastUpdateTime(url);
      await dao.updateBookSource(
        const BookSourcesCompanion(bookSourceGroup: Value('Changed group')),
        url,
      );
      expect(await prepare(), same(before));
      expect((await dao.getBookSourceByUrl(url))!.jsLib, script);
    },
  );

  for (final empty in <String?>[null, '']) {
    test(
      'clearing jsLib to ${empty == null ? 'null' : 'empty'} invalidates',
      () async {
        await dao.insertBookSource(source());
        final before = await prepare();
        await dao.updateBookSource(
          BookSourcesCompanion(
            bookSourceUrl: const Value(url),
            jsLib: Value(empty),
          ),
        );
        expect((await dao.getBookSourceByUrl(url))!.jsLib, empty);
        expect((await prepare()).generation, isNot(before.generation));
      },
    );
  }

  test(
    'URL rename invalidates the old and changed destination identities',
    () async {
      const destination = 'https://renamed-library-source.test';
      await dao.insertBookSource(source());
      final oldBefore = await prepare();
      final destinationBefore = await prepare(destination);
      await dao.updateBookSource(
        source(key: destination, library: 'var renamedLibrary = true;'),
        url,
      );
      expect(await dao.getBookSourceByUrl(url), isNull);
      expect(await dao.getBookSourceByUrl(destination), isNotNull);
      expect((await prepare()).generation, isNot(oldBefore.generation));
      expect(
        (await prepare(destination)).generation,
        isNot(destinationBefore.generation),
      );
    },
  );

  test(
    'replacement changes invalidate but unchanged replacement stays warm',
    () async {
      await dao.insertBookSource(source());
      final before = await prepare();
      await dao.insertOrReplaceBookSource(source());
      expect(await prepare(), same(before));
      await dao.insertOrReplaceBookSource(
        source(library: 'var replaced = true;'),
      );
      expect((await prepare()).generation, isNot(before.generation));
    },
  );

  test(
    'replacement omitting jsLib resets SQL value and invalidates the old library',
    () async {
      await dao.insertBookSource(source());
      final before = await prepare();
      await dao.insertOrReplaceBookSource(
        BookSourcesCompanion.insert(
          bookSourceUrl: url,
          bookSourceName: 'No library',
        ),
      );
      expect((await dao.getBookSourceByUrl(url))!.jsLib, isNull);
      expect((await prepare()).generation, isNot(before.generation));
    },
  );

  test('batch import invalidates changed declarations only', () async {
    const unchanged = 'https://unchanged-library-source.test';
    await dao.importBookSources([source(), source(key: unchanged)]);
    final changedBefore = await prepare();
    final unchangedBefore = await prepare(unchanged);
    await dao.importBookSources([
      source(library: 'var importedLibrary = true;'),
      source(key: unchanged),
    ]);
    expect((await prepare()).generation, isNot(changedBefore.generation));
    expect(await prepare(unchanged), same(unchangedBefore));
  });

  test(
    'batch import omitting jsLib clears and invalidates an existing library',
    () async {
      await dao.insertBookSource(source());
      final before = await prepare();
      await dao.importBookSources([
        BookSourcesCompanion.insert(
          bookSourceUrl: url,
          bookSourceName: 'Imported',
        ),
      ]);
      expect((await dao.getBookSourceByUrl(url))!.jsLib, isNull);
      expect((await prepare()).generation, isNot(before.generation));
    },
  );

  test(
    'delete invalidates the deleted source without discarding another source',
    () async {
      const retained = 'https://retained-library-source.test';
      await dao.importBookSources([source(), source(key: retained)]);
      final deletedBefore = await prepare();
      final retainedBefore = await prepare(retained);
      await dao.deleteBookSource(url);
      expect((await prepare()).generation, isNot(deletedBefore.generation));
      expect(await prepare(retained), same(retainedBefore));
    },
  );

  test('delete all invalidates all prepared source identities', () async {
    const second = 'https://second-library-source.test';
    await dao.importBookSources([source(), source(key: second)]);
    final before = await prepare();
    final secondBefore = await prepare(second);
    await dao.deleteAllBookSources();
    expect(await dao.getAllBookSources(), isEmpty);
    expect((await prepare()).generation, isNot(before.generation));
    expect((await prepare(second)).generation, isNot(secondBefore.generation));
  });

  test(
    'a write matching no database row does not invalidate a warm identity',
    () async {
      final before = await prepare();
      final updated = await dao.updateBookSource(
        const BookSourcesCompanion(
          bookSourceUrl: Value(url),
          jsLib: Value(null),
        ),
      );
      expect(updated, isFalse);
      expect(await prepare(), same(before));
    },
  );
}
