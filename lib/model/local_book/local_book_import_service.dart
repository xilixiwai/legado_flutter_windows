import 'dart:io';
import 'package:drift/drift.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import '../../config/app_constants.dart';
import '../../data/database/app_database.dart' hide Book;
import '../../data/dao/book_dao.dart';
import '../../data/dao/book_chapter_dao.dart';
import '../../data/entities/book.dart';
import '../../utils/logger.dart';

class LocalBookImportService {
  final AppDatabase _db;
  late final BookDao _bookDao;
  int _lastImportTime = 0;

  LocalBookImportService(this._db) {
    _bookDao = BookDao(_db);
  }

  /// 选择并添加本地书籍（只保存文件路径，不做解析）
  Future<Book?> pickAndAddBook() async {
    LogHelper.info('开始选择本地书籍文件');

    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['txt', 'epub'],
      );

      if (picked == null || picked.path == null) {
        LogHelper.debug('用户取消选择文件');
        return null;
      }

      final file = File(picked.path!);
      return await addBookFromFile(file);
    } catch (e, stackTrace) {
      LogHelper.error('选择文件失败', error: e, stackTrace: stackTrace);
      return null;
    }
  }

  /// 选择多个本地书籍文件
  Future<List<File>> pickMultipleFiles() async {
    LogHelper.info('开始多选本地书籍文件');
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['txt', 'epub'],
      );
      if (picked.isEmpty) {
        LogHelper.debug('用户取消选择文件');
        return [];
      }
      return picked
          .where((f) => f.path != null)
          .map((f) => File(f.path!))
          .toList();
    } catch (e, stackTrace) {
      LogHelper.error('多选文件失败', error: e, stackTrace: stackTrace);
      return [];
    }
  }

  /// 扫描文件夹内的所有支持的书籍文件
  Future<List<File>> scanDirectoryForBooks(String directoryPath) async {
    LogHelper.info('扫描文件夹: $directoryPath');
    final directory = Directory(directoryPath);
    final List<File> bookFiles = [];
    const supportedExtensions = {'.txt', '.epub'};

    try {
      await for (final entity in directory.list(recursive: true)) {
        if (entity is File) {
          final ext = p.extension(entity.path).toLowerCase();
          if (supportedExtensions.contains(ext)) {
            bookFiles.add(entity);
          }
        }
      }
    } catch (e, stackTrace) {
      LogHelper.error('扫描文件夹失败', error: e, stackTrace: stackTrace);
    }

    LogHelper.info('扫描完成，找到 ${bookFiles.length} 个书籍文件');
    return bookFiles;
  }

  /// 从文件添加书籍（只保存文件路径和基本信息）
  Future<Book?> addBookFromFile(File file) async {
    LogHelper.info('添加书籍: ${file.path}');

    // 1. 检查文件是否存在
    if (!await file.exists()) {
      LogHelper.error('文件不存在: ${file.path}');
      return null;
    }

    // 2. 检查文件扩展名
    final ext = p.extension(file.path).toLowerCase();
    if (ext != '.txt' && ext != '.epub') {
      LogHelper.warning('不支持的文件格式: $ext');
      return null;
    }

    // 下载器或浏览器可能先创建一个 0 字节占位文件。旧流程会把它正常
    // 写入书架，直到打开时才报“EPUB 文件为空”，既难理解也会留下无效
    // 书架记录。导入阶段直接拒绝空文件，让批量导入明确计入失败。
    final fileSize = await file.length();
    if (fileSize <= 0) {
      LogHelper.error('本地书籍文件为空，可能尚未下载完成: ${file.path}');
      return null;
    }

    // 3. 从文件名提取书名
    final fileName = p.basenameWithoutExtension(file.path);
    final bookName = _extractBookNameFromFileName(fileName);
    final author = _extractAuthorFromFileName(fileName);
    final now = DateTime.now().millisecondsSinceEpoch;
    final addedAt = now <= _lastImportTime ? _lastImportTime + 1 : now;
    _lastImportTime = addedAt;

    // 4. 创建书籍对象
    final bookUrl = '${AppConstants.localScheme}${file.path}';
    final book = Book(
      bookUrl: bookUrl,
      origin: AppConstants.localOrigin,
      originName: '本地书籍',
      name: bookName,
      author: author,
      lastCheckTime: addedAt,
      syncTime: addedAt,
    );

    // 5. 检查是否已添加
    final existing = await _bookDao.getBookEntityByUrl(bookUrl);
    if (existing != null) {
      LogHelper.warning('书籍已添加: $bookName');
      final saved = await _withCachedChapterTotal(existing);
      await _bookDao.updateTotalChapterNum(bookUrl, saved.totalChapterNum);
      return saved;
    }

    // 6. 保存书籍信息（只保存基本信息，不解析章节）
    final saved = await _withCachedChapterTotal(book);
    final companion = _bookToCompanion(saved);
    await _bookDao.insertBook(companion);
    LogHelper.info('书籍添加成功: $bookName');

    return saved;
  }

  /// 只复用数据库中已有的完整目录，不为导入发起解析或正文读取。
  Future<Book> _withCachedChapterTotal(Book book) async {
    final chapters = await BookChapterDao(
      _db,
    ).getChaptersByBookUrl(book.bookUrl);
    if (!chapters.indexed.every((entry) => entry.$2.index == entry.$1)) {
      return book;
    }
    final total = chapters.where((chapter) => !chapter.isVolume).length;
    return total > 0 ? book.copyWith(totalChapterNum: total) : book;
  }

  String _extractBookNameFromFileName(String fileName) {
    // 尝试从文件名提取书名
    // 格式：《书名》作者：xxx
    final match = RegExp(r'《(.+?)》').firstMatch(fileName);
    if (match != null) return match.group(1)!;

    // 格式：书名-作者
    final parts = fileName.split(RegExp(r'[-_—]'));
    if (parts.length >= 2) return parts[0].trim();

    // 格式：书名 作者：xxx
    final authorMatch = RegExp(r'(.+?)\s*作者').firstMatch(fileName);
    if (authorMatch != null) return authorMatch.group(1)!;

    // 直接使用文件名
    return fileName;
  }

  String _extractAuthorFromFileName(String fileName) {
    // 格式：《书名》作者：xxx
    final match1 = RegExp(r'作者[：:]\s*(.+)').firstMatch(fileName);
    if (match1 != null) return match1.group(1)!.trim();

    // 格式：书名-作者
    final parts = fileName.split(RegExp(r'[-_—]'));
    if (parts.length >= 2) return parts[1].trim();

    return '未知作者';
  }

  BooksCompanion _bookToCompanion(Book book) {
    return BooksCompanion.insert(
      bookUrl: Value(book.bookUrl),
      tocUrl: Value(book.tocUrl),
      origin: Value(book.origin),
      originName: Value(book.originName),
      name: Value(book.name),
      author: Value(book.author),
      kind: Value(book.kind),
      customTag: Value(book.customTag),
      coverUrl: Value(book.coverUrl),
      customCoverUrl: Value(book.customCoverUrl),
      intro: Value(book.intro),
      customIntro: Value(book.customIntro),
      charset: Value(book.charset),
      type: Value(book.type),
      group: Value(book.group),
      latestChapterTitle: Value(book.latestChapterTitle),
      latestChapterTime: Value(book.latestChapterTime),
      lastCheckTime: Value(book.lastCheckTime),
      lastCheckCount: Value(book.lastCheckCount),
      totalChapterNum: Value(book.totalChapterNum),
      durChapterTitle: Value(book.durChapterTitle),
      durChapterIndex: Value(book.durChapterIndex),
      durChapterPos: Value(book.durChapterPos),
      durChapterTime: Value(book.durChapterTime),
      wordCount: Value(book.wordCount),
      canUpdate: Value(book.canUpdate),
      order: Value(book.order),
      originOrder: Value(book.originOrder),
      variable: Value(book.variable),
      readConfig: Value(book.readConfig),
      syncTime: Value(book.syncTime),
    );
  }
}
