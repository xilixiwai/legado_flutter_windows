import 'dart:io';
import 'package:drift/drift.dart';
import '../../config/app_constants.dart';
import '../../data/database/app_database.dart' hide Book;
import '../../data/dao/book_chapter_dao.dart';
import '../../data/entities/book.dart';
import '../../utils/logger.dart';
import '../../utils/path_utils.dart';
import 'txt_parser.dart';
import 'epub_content_marker.dart';
import 'epub_parser.dart';

class ChapterInfo {
  final String title;
  final int startByte;
  final int endByte;
  final bool isVolume;
  final int level;
  final String? parentId;

  const ChapterInfo({
    required this.title,
    required this.startByte,
    required this.endByte,
    this.isVolume = false,
    this.level = 1,
    this.parentId,
  });
}

class LocalBookReaderService {
  final AppDatabase _db;
  late final BookChapterDao _chapterDao;
  TextEncodingType? detectedEncoding;

  LocalBookReaderService(this._db) {
    _chapterDao = BookChapterDao(_db);
  }

  bool _isEpub(String filePath) => filePath.toLowerCase().endsWith('.epub');

  Future<List<ChapterInfo>> getChaptersFromDb(Book book) async {
    final dbChapters = await _chapterDao.getChaptersByBookUrl(book.bookUrl);
    if (dbChapters.isNotEmpty) {
      return dbChapters
          .map(
            (c) => ChapterInfo(
              title: c.title,
              startByte: c.start ?? 0,
              endByte: c.end ?? 0,
              isVolume: c.isVolume,
              level: c.level,
              parentId: c.parentId,
            ),
          )
          .toList();
    }
    return [];
  }

  Future<List<ChapterInfo>> quickScan(Book book) async {
    final filePath = _getFilePath(book.bookUrl);
    if (!await File(filePath).exists()) {
      LogHelper.error('file not found: $filePath');
      return [];
    }

    // EPUB 文件直接用 EpubParser 解析
    if (_isEpub(filePath)) {
      return await backgroundScanChapters(book);
    }

    final firstChapter = await TxtParser.quickScanFirstChapter(filePath);
    if (firstChapter != null) {
      detectedEncoding ??= TxtParser.detectEncoding(
        await _readSampleBytes(filePath),
      );
      return [
        ChapterInfo(
          title: firstChapter.title,
          startByte: firstChapter.startByte,
          endByte: firstChapter.endByte,
        ),
      ];
    }

    final fileSize = await File(filePath).length();
    detectedEncoding ??= TxtParser.detectEncoding(
      await _readSampleBytes(filePath),
    );
    return [ChapterInfo(title: 'fulltext', startByte: 0, endByte: fileSize)];
  }

  Future<List<ChapterInfo>> backgroundScanChapters(Book book) async {
    final filePath = _getFilePath(book.bookUrl);

    // EPUB 文件用 EpubParser 解析
    if (_isEpub(filePath)) {
      final epubParser = EpubParser();
      final result = await epubParser.parse(File(filePath));
      final chapters = result.chapters
          .map(
            (c) => ChapterInfo(
              title: c.title,
              startByte: c.startIndex,
              endByte: c.endIndex,
              isVolume: c.isVolume,
              level: c.level,
              parentId: c.parentId,
            ),
          )
          .toList();
      await _saveChapters(book.bookUrl, chapters);
      return chapters;
    }

    final offsets = await TxtParser.fullScanChapters(filePath);
    final chapters = offsets
        .map(
          (o) => ChapterInfo(
            title: o.title,
            startByte: o.startByte,
            endByte: o.endByte,
            isVolume: o.isVolume,
            level: o.level,
            parentId: o.parentId,
          ),
        )
        .toList();
    await _saveChapters(book.bookUrl, chapters);
    return chapters;
  }

  Future<String> readChapterContent(
    Book book,
    ChapterInfo chapter, {
    TextEncodingType? encoding,
    bool silent = false,
  }) async {
    final filePath = _getFilePath(book.bookUrl);
    if (!await File(filePath).exists()) {
      return 'file not found: $filePath';
    }

    // EPUB 文件从缓存文件读取已转换的纯文本
    if (_isEpub(filePath)) {
      return _readEpubChapter(
        book,
        chapter,
        filePath: filePath,
        silent: silent,
      );
    }

    try {
      final raf = await File(filePath).open(mode: FileMode.read);
      try {
        await raf.setPosition(chapter.startByte);
        final length = chapter.endByte - chapter.startByte;
        final bytes = await raf.read(length);
        final useEncoding = encoding ?? detectedEncoding;
        if (useEncoding != null) {
          final result = useEncoding.decode(bytes);
          if (!silent) {
            LogHelper.debug('读取章节: ${chapter.title} (${useEncoding.name})');
          }
          return result;
        }
        detectedEncoding = TxtParser.detectEncoding(
          bytes.length >= 64 ? bytes : await _readSampleBytes(filePath),
        );
        final result = detectedEncoding!.decode(bytes);
        if (!silent) {
          LogHelper.debug('读取章节: ${chapter.title} (${detectedEncoding!.name})');
        }
        return result;
      } finally {
        await raf.close();
      }
    } catch (e) {
      LogHelper.error('read chapter failed', error: e);
      return 'read failed: $e';
    }
  }

  Future<int?> findEpubAnchorChapter(
    Book book,
    List<ChapterInfo> chapters,
    String anchorMarker,
  ) async {
    final filePath = _getFilePath(book.bookUrl);
    if (!_isEpub(filePath) || chapters.isEmpty || anchorMarker.isEmpty) {
      return null;
    }

    try {
      await EpubParser.ensureCache(File(filePath), book.bookUrl);
      final cacheFile = File(PathUtils.getEpubCachePath(book.bookUrl));
      if (!await cacheFile.exists()) return null;
      final content = await cacheFile.readAsString();
      final requestedTarget = EpubAnchorMarker.tryParsePrefix(anchorMarker);
      final markerOffset = requestedTarget == null
          ? content.indexOf(anchorMarker)
          : _findEpubAnchorOffset(content, requestedTarget);
      if (markerOffset < 0) return null;

      for (var i = 0; i < chapters.length; i++) {
        final chapter = chapters[i];
        if (markerOffset >= chapter.startByte &&
            markerOffset < chapter.endByte) {
          return i;
        }
      }
      return null;
    } catch (e) {
      LogHelper.warning('[EPUB] 定位脚注所属章节失败', error: e);
      return null;
    }
  }

  int _findEpubAnchorOffset(String content, String requestedTarget) {
    final markerPattern = RegExp(
      r'\[\[LEGADO_EPUB_ANCHOR\|([^\]]+)\]\]',
    );
    for (final match in markerPattern.allMatches(content)) {
      final storedTarget = EpubAnchorMarker.tryParsePrefix(match.group(0)!);
      if (storedTarget != null &&
          EpubAnchorMarker.matchesTarget(storedTarget, requestedTarget)) {
        return match.start;
      }
    }
    return -1;
  }

  Future<void> saveChaptersToDb(
    String bookUrl,
    List<ChapterInfo> chapters,
  ) async {
    await _saveChapters(bookUrl, chapters);
  }

  /// 从 EPUB 缓存文件读取章节内容
  Future<String> _readEpubChapter(
    Book book,
    ChapterInfo chapter, {
    required String filePath,
    bool silent = false,
  }) async {
    try {
      final cachePath = PathUtils.getEpubCachePath(book.bookUrl);
      var cacheFile = File(cachePath);

      // 目录可能来自旧数据库，而正文缓存可能被清理、切换资料库或因源文件
      // 更新而失效。直接返回错误会让阅读器持续重试同一个坏状态；这里做一次
      // 受控重建，后续调用即可复用新缓存。
      await EpubParser.ensureCache(File(filePath), book.bookUrl);

      // 兼容修复前已经导入的书籍：旧版本用原始文件路径计算缓存 hash，
      // 新版本用数据库中的 local:// bookUrl 计算。读取到旧缓存后立即迁移，
      // 后续阅读和删除书籍都只需要维护统一的新路径。
      if (!await cacheFile.exists()) {
        final legacyPath = PathUtils.getEpubCachePath(
          _getFilePath(book.bookUrl),
        );
        final legacyFile = File(legacyPath);
        if (legacyPath != cachePath && await legacyFile.exists()) {
          try {
            await cacheFile.parent.create(recursive: true);
            await legacyFile.copy(cachePath);
            cacheFile = File(cachePath);
            LogHelper.info('[EPUB] 已迁移旧缓存: $legacyPath -> $cachePath');
          } catch (e) {
            LogHelper.warning('[EPUB] 迁移旧缓存失败，继续读取旧路径', error: e);
            cacheFile = legacyFile;
          }
        }
      }
      if (!await cacheFile.exists()) {
        LogHelper.error('[EPUB] 缓存文件不存在: $cachePath');
        return 'EPUB 缓存文件不存在，请重新导入';
      }

      final content = await cacheFile.readAsString();
      final start = chapter.startByte;
      final end = chapter.endByte;

      if (start >= content.length) return '';
      final safeEnd = end > content.length ? content.length : end;
      final result = content.substring(start, safeEnd);

      if (!silent) {
        LogHelper.debug('[EPUB] 读取章节: ${chapter.title}, ${result.length} 字符');
      }
      return result;
    } catch (e) {
      LogHelper.error('[EPUB] 读取章节失败: ${chapter.title}', error: e);
      return '读取失败: $e';
    }
  }

  Future<List<int>> _readSampleBytes(String filePath) async {
    final raf = await File(filePath).open(mode: FileMode.read);
    try {
      final fileSize = await raf.length();
      final readSize = fileSize < 65536 ? fileSize : 65536;
      return await raf.read(readSize);
    } finally {
      await raf.close();
    }
  }

  String _getFilePath(String bookUrl) {
    return bookUrl.replaceFirst(AppConstants.localScheme, '');
  }

  Future<void> _saveChapters(String bookUrl, List<ChapterInfo> chapters) async {
    // 先清除旧章节，防止 (bookUrl, index) UNIQUE 约束冲突
    await _chapterDao.deleteChaptersByBookUrl(bookUrl);

    // 批量插入，避免逐条 insert 在千章级 TXT 导入时的性能问题
    final companions = chapters.asMap().entries.map((entry) {
      final i = entry.key;
      final chapter = entry.value;
      return ChaptersCompanion.insert(
        url: '$bookUrl#chapter=$i',
        title: chapter.title,
        baseUrl: bookUrl,
        bookUrl: bookUrl,
        index: i,
        isVolume: Value(chapter.isVolume),
        level: Value(chapter.level),
        parentId: Value(chapter.parentId),
        start: Value(chapter.startByte),
        end: Value(chapter.endByte),
      );
    }).toList();

    await _chapterDao.importChapters(companions);
  }
}
