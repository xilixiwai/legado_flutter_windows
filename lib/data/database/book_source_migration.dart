import 'dart:io';
import 'package:drift/drift.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import '../../utils/logger.dart';
import 'app_database.dart';

typedef DocumentsDirectoryProvider = Future<Directory> Function();

class BookSourceMigration {
  final AppDatabase _db;
  final DocumentsDirectoryProvider _documentsDirectoryProvider;

  BookSourceMigration(
    this._db, {
    DocumentsDirectoryProvider? documentsDirectoryProvider,
  }) : _documentsDirectoryProvider =
           documentsDirectoryProvider ?? getApplicationDocumentsDirectory;

  Future<void> migrateBookSourceUrl(String oldUrl, String newUrl) async {
    if (oldUrl == newUrl) return;

    await _db.transaction(() async {
      await _db.customStatement('PRAGMA defer_foreign_keys = ON');

      await _updateChaptersBookUrl(oldUrl, newUrl);
      await _updateChaptersUrl(oldUrl, newUrl);
      await _updateBooksBookUrl(oldUrl, newUrl);
      await _updateBooksTocUrl(oldUrl, newUrl);
      await _updateSearchBooksOrigin(oldUrl, newUrl);
      await _updateBookSource(oldUrl, newUrl);

      await _db.customStatement('PRAGMA defer_foreign_keys = OFF');
    });

    await _migrateCacheDirectory(oldUrl, newUrl);
  }

  Future<void> _updateChaptersBookUrl(String oldUrl, String newUrl) async {
    await _db.customUpdate(
      'UPDATE chapters SET book_url = ? || SUBSTR(book_url, LENGTH(?) + 1) WHERE book_url LIKE ?',
      variables: [
        Variable.withString(newUrl),
        Variable.withString(oldUrl),
        Variable.withString('$oldUrl%'),
      ],
    );
  }

  Future<void> _updateChaptersUrl(String oldUrl, String newUrl) async {
    await _db.customUpdate(
      'UPDATE chapters SET url = ? || SUBSTR(url, LENGTH(?) + 1) WHERE url LIKE ?',
      variables: [
        Variable.withString(newUrl),
        Variable.withString(oldUrl),
        Variable.withString('$oldUrl%'),
      ],
    );
  }

  Future<void> _updateBooksBookUrl(String oldUrl, String newUrl) async {
    await _db.customUpdate(
      'UPDATE books SET book_url = ? || SUBSTR(book_url, LENGTH(?) + 1) WHERE book_url LIKE ?',
      variables: [
        Variable.withString(newUrl),
        Variable.withString(oldUrl),
        Variable.withString('$oldUrl%'),
      ],
    );
  }

  Future<void> _updateBooksTocUrl(String oldUrl, String newUrl) async {
    await _db.customUpdate(
      'UPDATE books SET toc_url = ? || SUBSTR(toc_url, LENGTH(?) + 1) WHERE toc_url LIKE ?',
      variables: [
        Variable.withString(newUrl),
        Variable.withString(oldUrl),
        Variable.withString('$oldUrl%'),
      ],
    );
  }

  Future<void> _updateSearchBooksOrigin(String oldUrl, String newUrl) async {
    await _db.customUpdate(
      'UPDATE search_books SET origin = ? WHERE origin = ?',
      variables: [Variable.withString(newUrl), Variable.withString(oldUrl)],
    );
  }

  Future<void> _updateBookSource(String oldUrl, String newUrl) async {
    await _db.customUpdate(
      'UPDATE book_sources SET book_source_url = ? WHERE book_source_url = ?',
      variables: [Variable.withString(newUrl), Variable.withString(oldUrl)],
    );
  }

  Future<void> _migrateCacheDirectory(String oldUrl, String newUrl) async {
    try {
      final appDir = await _documentsDirectoryProvider();
      final cacheDir = Directory(p.join(appDir.path, 'book_cache'));

      if (!await cacheDir.exists()) return;

      final oldDirName = _getCacheDirName(oldUrl);
      final newDirName = _getCacheDirName(newUrl);

      final oldDir = Directory(p.join(cacheDir.path, oldDirName));
      final newDir = Directory(p.join(cacheDir.path, newDirName));

      if (await oldDir.exists()) {
        if (await newDir.exists()) {
          await newDir.delete(recursive: true);
        }
        await oldDir.rename(newDir.path);
      }
    } catch (e) {
      LogHelper.warning('[书源迁移] 缓存目录迁移失败', error: e);
    }
  }

  String _getCacheDirName(String bookUrl) {
    final uri = Uri.tryParse(bookUrl);
    if (uri == null) return bookUrl.replaceAll(RegExp(r'[^\w]'), '_');

    final host = uri.host.replaceAll('.', '_');
    final path = uri.path.replaceAll(RegExp(r'[^\w]'), '_');
    return '${host}_$path'.substring(0, 50.clamp(0, '${host}_$path'.length));
  }

  Future<void> cleanSourceConfig() async {
    await _db.customUpdate(
      "UPDATE book_sources SET header = NULL WHERE header = '' OR header = '{}'",
    );
    await _db.customUpdate(
      "UPDATE book_sources SET login_url = NULL WHERE login_url = ''",
    );
    await _db.customUpdate(
      "UPDATE book_sources SET login_ui = NULL WHERE login_ui = ''",
    );
    await _db.customUpdate(
      "UPDATE book_sources SET login_check_js = NULL WHERE login_check_js = ''",
    );
    await _db.customUpdate(
      "UPDATE book_sources SET js_lib = NULL WHERE js_lib = ''",
    );
    await _db.customUpdate(
      "UPDATE book_sources SET book_source_comment = NULL WHERE book_source_comment = ''",
    );
    await _db.customUpdate(
      "UPDATE book_sources SET variable_comment = NULL WHERE variable_comment = ''",
    );
  }

  Future<void> fixBookSourceData() async {
    await _db.customUpdate(
      "UPDATE book_sources SET book_source_group = '' WHERE book_source_group IS NULL",
    );
    await _db.customUpdate(
      "UPDATE book_sources SET concurrent_rate = '' WHERE concurrent_rate IS NULL",
    );
    await _db.customUpdate("UPDATE books SET kind = '' WHERE kind IS NULL");
    await _db.customUpdate(
      "UPDATE books SET custom_tag = '' WHERE custom_tag IS NULL",
    );
  }
}
