import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/chapters_table.dart';

part 'book_chapter_dao.g.dart';

@DriftAccessor(tables: [Chapters])
class BookChapterDao extends DatabaseAccessor<AppDatabase>
    with _$BookChapterDaoMixin {
  BookChapterDao(AppDatabase db) : super(db);

  Future<List<BookChapterData>> getChaptersByBookUrl(String bookUrl) =>
      (select(chapters)
            ..where((t) => t.bookUrl.equals(bookUrl))
            ..orderBy([(t) => OrderingTerm.asc(t.index)]))
          .get();

  Stream<List<BookChapterData>> watchChaptersByBookUrl(String bookUrl) =>
      (select(chapters)
            ..where((t) => t.bookUrl.equals(bookUrl))
            ..orderBy([(t) => OrderingTerm.asc(t.index)]))
          .watch();

  Future<BookChapterData?> getChapterByUrl(String url, String bookUrl) =>
      (select(chapters)
            ..where((t) => t.url.equals(url) & t.bookUrl.equals(bookUrl)))
          .getSingleOrNull();

  Future<int> insertChapter(ChaptersCompanion chapter) =>
      into(chapters).insert(chapter);

  Future<bool> updateChapter(ChaptersCompanion chapter) =>
      update(chapters).replace(chapter);

  Future<int> updateChapterTitle({
    required String url,
    required String bookUrl,
    required String title,
  }) {
    return (update(chapters)
          ..where((t) => t.url.equals(url) & t.bookUrl.equals(bookUrl)))
        .write(ChaptersCompanion(title: Value(title)));
  }

  Future<int> deleteChapter(String url, String bookUrl) => (delete(
    chapters,
  )..where((t) => t.url.equals(url) & t.bookUrl.equals(bookUrl))).go();

  Future<int> deleteChaptersByBookUrl(String bookUrl) =>
      (delete(chapters)..where((t) => t.bookUrl.equals(bookUrl))).go();

  Future<int> getChaptersCount(String bookUrl) async {
    final count = chapters.url.count();
    final query = selectOnly(chapters)
      ..addColumns([count])
      ..where(chapters.bookUrl.equals(bookUrl));
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }

  Future<int> getMaxChapterIndex(String bookUrl) async {
    final maxIndex = chapters.index.max();
    final query = selectOnly(chapters)
      ..addColumns([maxIndex])
      ..where(chapters.bookUrl.equals(bookUrl));
    final result = await query.getSingle();
    return result.read(maxIndex) ?? 0;
  }

  Future<void> importChapters(List<ChaptersCompanion> chaptersList) async {
    await batch((batch) {
      batch.insertAll(chapters, chaptersList, mode: InsertMode.insertOrReplace);
    });
  }

  Future<void> replaceChapterUrls(String oldPrefix, String newPrefix) async {
    final canContinueWithoutBoundary =
        oldPrefix.endsWith('/') ||
        oldPrefix.endsWith('?') ||
        oldPrefix.endsWith('&') ||
        oldPrefix.endsWith('#') ||
        oldPrefix.endsWith(',');
    final prefixMatch = canContinueWithoutBoundary
        ? 'SUBSTR(%s, 1, LENGTH(?)) = ?'
        : '''(%s = ? OR
            (SUBSTR(%s, 1, LENGTH(?)) = ? AND
             INSTR('/?#&,', SUBSTR(%s, LENGTH(?) + 1, 1)) > 0))''';
    final bookUrlMatch = prefixMatch.replaceAll('%s', 'book_url');
    final urlMatch = prefixMatch.replaceAll('%s', 'url');
    final prefixVariables = canContinueWithoutBoundary
        ? [Variable.withString(oldPrefix), Variable.withString(oldPrefix)]
        : [
            Variable.withString(oldPrefix),
            Variable.withString(oldPrefix),
            Variable.withString(oldPrefix),
            Variable.withString(oldPrefix),
          ];

    await customUpdate(
      'UPDATE chapters SET '
      'url = CASE WHEN $urlMatch THEN ? || SUBSTR(url, LENGTH(?) + 1) ELSE url END, '
      'book_url = ? || SUBSTR(book_url, LENGTH(?) + 1) '
      'WHERE $bookUrlMatch',
      variables: [
        ...prefixVariables,
        Variable.withString(newPrefix),
        Variable.withString(oldPrefix),
        Variable.withString(newPrefix),
        Variable.withString(oldPrefix),
        ...prefixVariables,
      ],
    );
  }

  Future<List<BookChapterData>> searchChapters(
    String bookUrl,
    String keyword,
  ) =>
      (select(chapters)..where(
            (t) => t.bookUrl.equals(bookUrl) & t.title.like('%$keyword%'),
          ))
          .get();
}
