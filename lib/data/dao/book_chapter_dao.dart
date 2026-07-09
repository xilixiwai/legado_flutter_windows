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
    await customUpdate(
      'UPDATE chapters SET url = ?1 || SUBSTR(url, ?2 + 1), bookUrl = ?1 || SUBSTR(bookUrl, ?2 + 1) WHERE bookUrl LIKE ?3',
      variables: [
        Variable.withString(newPrefix),
        Variable.withInt(oldPrefix.length + 1),
        Variable.withString('$oldPrefix%'),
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
