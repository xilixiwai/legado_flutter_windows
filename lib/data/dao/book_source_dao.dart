import 'package:drift/drift.dart';
import '../../analyzer/source_js_library_loader.dart';
import '../database/app_database.dart';
import '../database/tables/book_sources_table.dart';

part 'book_source_dao.g.dart';

@DriftAccessor(tables: [BookSources])
class BookSourceDao extends DatabaseAccessor<AppDatabase>
    with _$BookSourceDaoMixin {
  BookSourceDao(super.db);

  Future<List<BookSource>> getAllBookSources() => select(bookSources).get();

  Stream<List<BookSource>> watchAllBookSources() => select(bookSources).watch();

  Future<BookSource?> getBookSourceByUrl(String bookSourceUrl) => (select(
    bookSources,
  )..where((t) => t.bookSourceUrl.equals(bookSourceUrl))).getSingleOrNull();

  Future<int> insertBookSource(BookSourcesCompanion bookSource) async {
    final result = await into(bookSources).insert(bookSource);
    _invalidateChangedLibrary(bookSource);
    return result;
  }

  Future<int> insertOrReplaceBookSource(BookSourcesCompanion bookSource) async {
    final result = await into(
      bookSources,
    ).insert(bookSource, mode: InsertMode.insertOrReplace);
    _invalidateChangedLibrary(bookSource, replacing: true);
    return result;
  }

  Future<bool> updateBookSource(
    BookSourcesCompanion bookSource, [
    String? matchUrl,
  ]) async {
    final url = matchUrl ?? bookSource.bookSourceUrl.value;
    final count = await (update(
      bookSources,
    )..where((t) => t.bookSourceUrl.equals(url))).write(bookSource);
    if (count > 0) {
      if (bookSource.bookSourceUrl.present &&
          url != bookSource.bookSourceUrl.value) {
        SourceJsLibraryLoader.shared.invalidate(url);
      }
      _invalidateChangedLibrary(bookSource, matchUrl: url);
    }
    return count > 0;
  }

  Future<int> deleteBookSource(String bookSourceUrl) async {
    final result = await (delete(
      bookSources,
    )..where((t) => t.bookSourceUrl.equals(bookSourceUrl))).go();
    SourceJsLibraryLoader.shared.invalidate(bookSourceUrl);
    return result;
  }

  Future<List<BookSource>> getEnabledBookSources() =>
      (select(bookSources)..where((t) => t.enabled.equals(true))).get();

  Stream<List<BookSource>> watchEnabledBookSources() =>
      (select(bookSources)..where((t) => t.enabled.equals(true))).watch();

  Future<List<BookSource>> getEnabledExploreSources() =>
      (select(bookSources)..where(
            (t) => t.enabled.equals(true) & t.enabledExplore.equals(true),
          ))
          .get();

  Future<void> enableBookSource(String bookSourceUrl, bool enabled) async {
    await (update(bookSources)
          ..where((t) => t.bookSourceUrl.equals(bookSourceUrl)))
        .write(BookSourcesCompanion(enabled: Value(enabled)));
  }

  Future<void> enableAllBookSources(bool enabled) async {
    await update(
      bookSources,
    ).write(BookSourcesCompanion(enabled: Value(enabled)));
  }

  Future<int> getBookSourcesCount() async {
    final count = bookSources.bookSourceUrl.count();
    final query = selectOnly(bookSources)..addColumns([count]);
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }

  Future<int> getEnabledBookSourcesCount() async {
    final count = bookSources.bookSourceUrl.count();
    final query = selectOnly(bookSources)
      ..addColumns([count])
      ..where(bookSources.enabled.equals(true));
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }

  Future<List<BookSource>> searchBookSources(String keyword) {
    final escaped = keyword.replaceAll('%', '\\%').replaceAll('_', '\\_');
    return (select(bookSources)..where(
          (t) =>
              t.bookSourceName.like('%$escaped%') |
              t.bookSourceUrl.like('%$escaped%') |
              t.bookSourceGroup.like('%$escaped%'),
        ))
        .get();
  }

  Future<List<BookSource>> getBookSourcesByGroup(String group) => (select(
    bookSources,
  )..where((t) => t.bookSourceGroup.equals(group))).get();

  Future<List<String>> getAllBookSourceGroups() async {
    final query = selectOnly(bookSources, distinct: true)
      ..addColumns([bookSources.bookSourceGroup])
      ..where(bookSources.bookSourceGroup.isNotNull());
    final results = await query.get();
    return results
        .map((row) => row.read(bookSources.bookSourceGroup)!)
        .toList();
  }

  Future<void> importBookSources(List<BookSourcesCompanion> sources) async {
    await batch((batch) {
      batch.insertAll(bookSources, sources, mode: InsertMode.insertOrReplace);
    });
    for (final source in sources) {
      _invalidateChangedLibrary(source, replacing: true);
    }
  }

  Future<void> deleteAllBookSources() async {
    await delete(bookSources).go();
    SourceJsLibraryLoader.shared.invalidateAll();
  }

  void _invalidateChangedLibrary(
    BookSourcesCompanion source, {
    bool replacing = false,
    String? matchUrl,
  }) {
    final url = source.bookSourceUrl.present
        ? source.bookSourceUrl.value
        : matchUrl;
    if (url != null && (source.jsLib.present || replacing)) {
      SourceJsLibraryLoader.shared.invalidateIfChanged(
        url,
        source.jsLib.present ? source.jsLib.value : null,
      );
    }
  }

  Future<void> updateLastUpdateTime(String bookSourceUrl) async {
    await (update(
      bookSources,
    )..where((t) => t.bookSourceUrl.equals(bookSourceUrl))).write(
      BookSourcesCompanion(
        lastUpdateTime: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  Future<void> updateBookSourceVariable(
    String bookSourceUrl,
    String? variable,
  ) async {
    await (update(bookSources)
          ..where((t) => t.bookSourceUrl.equals(bookSourceUrl)))
        .write(BookSourcesCompanion(variable: Value(variable)));
  }
}
