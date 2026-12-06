import 'dart:io';
import 'package:drift/drift.dart';
import '../../config/app_constants.dart';
import '../../data/database/app_database.dart' hide Book;
import '../../data/dao/book_dao.dart';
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

  /// true 表示等长兜底切分的临时章节（规则未命中任何行），
  /// 不是正则识别结果；随章节目录持久化，重开后仍可辨识。
  final bool isFallback;

  const ChapterInfo({
    required this.title,
    required this.startByte,
    required this.endByte,
    this.isVolume = false,
    this.level = 1,
    this.parentId,
    this.isFallback = false,
  });
}

/// 一次 EPUB 全文搜索持有的原始缓存文本；不跨查询、书籍或资料库复用。
/// 章节仍使用缓存的 UTF-16 坐标，清洗、替换和可见文本映射由调用方处理。
class EpubSearchSnapshot {
  final String _content;

  const EpubSearchSnapshot._(this._content);

  String readChapter(ChapterInfo chapter) {
    try {
      final start = chapter.startByte;
      if (start >= _content.length) return '';
      final end = chapter.endByte > _content.length
          ? _content.length
          : chapter.endByte;
      return _content.substring(start, end);
    } catch (e) {
      // 与原逐章读取保持相同的损坏坐标处理。
      LogHelper.error('[EPUB] 读取章节失败: ${chapter.title}', error: e);
      return '读取失败: $e';
    }
  }
}

/// 仅保存校验所需的数据库快照，不保留章节字节或正文。
class _TxtBookmarkEncodingProof {
  final String? charset;
  final List<BookChapterData> chapters;
  final List<Bookmark> bookmarks;
  final File file;
  final FileStat scannedStat;

  const _TxtBookmarkEncodingProof({
    required this.charset,
    required this.chapters,
    required this.bookmarks,
    required this.file,
    required this.scannedStat,
  });

  Future<void> checkFile() async {
    final current = await file.stat();
    if (current.type != FileSystemEntityType.file ||
        current.size != scannedStat.size ||
        current.modified != scannedStat.modified ||
        current.changed != scannedStat.changed) {
      throw StateError('书签校验期间TXT文件已变化，保留原编码和目录');
    }
  }
}

class LocalBookReaderService {
  final AppDatabase _db;
  late final BookChapterDao _chapterDao;
  TextEncodingType? detectedEncoding;

  // One bounded snapshot per reader session, never a process-wide book cache.
  // 48Mi UTF-16 units cost at most 96MiB of character storage. Larger books
  // retain the existing disk-read behaviour instead of accumulating memory.
  static const _maxEpubSessionUnits = 48 * 1024 * 1024;
  (String, int, DateTime, DateTime)? _epubTextKey;
  String? _epubText;
  (String, int, DateTime, DateTime)? _epubReadKey;
  Future<String>? _epubRead;
  int _epubSessionGeneration = 0;

  LocalBookReaderService(this._db) {
    _chapterDao = BookChapterDao(_db);
  }

  bool _isEpub(String filePath) => filePath.toLowerCase().endsWith('.epub');

  /// Release retained text and prevent an older in-flight read from refilling it.
  void releaseEpubSession() {
    _epubSessionGeneration++;
    _epubTextKey = null;
    _epubText = null;
    _epubReadKey = null;
    _epubRead = null;
  }

  Future<String> _readEpubText(File file) async {
    final stat = await file.stat();
    final key = (file.absolute.path, stat.size, stat.modified, stat.changed);
    if (_epubTextKey == key && _epubText != null) return _epubText!;
    if (_epubReadKey == key && _epubRead != null) return _epubRead!;
    // Evict a previous book/storage root before reading another.
    _epubTextKey = null;
    _epubText = null;
    final generation = _epubSessionGeneration;
    final pending = file.readAsString();
    _epubReadKey = key;
    _epubRead = pending;
    try {
      final text = await pending;
      final after = await file.stat();
      if (generation == _epubSessionGeneration &&
          identical(_epubRead, pending) &&
          after.type == FileSystemEntityType.file &&
          (file.absolute.path, after.size, after.modified, after.changed) ==
              key &&
          text.length <= _maxEpubSessionUnits) {
        _epubTextKey = key;
        _epubText = text;
      }
      return text;
    } finally {
      if (identical(_epubRead, pending)) {
        _epubReadKey = null;
        _epubRead = null;
      }
    }
  }

  /// 仅搜索使用：每次查询校验并读取一次，不在 Service 中保留整本字符串。
  /// 失败返回 null，让调用方沿用原逐章读取及错误处理路径。
  Future<EpubSearchSnapshot?> createEpubSearchSnapshot(Book book) async {
    final filePath = _getFilePath(book.bookUrl);
    if (!_isEpub(filePath)) return null;
    final cacheFile = File(PathUtils.getEpubCachePath(book.bookUrl));
    try {
      if (!await File(filePath).exists()) return null;
      await EpubParser.ensureCache(File(filePath), book.bookUrl);
      return EpubSearchSnapshot._(await cacheFile.readAsString());
    } catch (e) {
      LogHelper.warning('[EPUB] 搜索快照读取失败，回退逐章读取', error: e);
      return null;
    }
  }

  Future<List<ChapterInfo>> getChaptersFromDb(Book book) async {
    final dbChapters = await _chapterDao.getChaptersByBookUrl(book.bookUrl);
    if (dbChapters.isNotEmpty) {
      try {
        if (dbChapters.indexed.every((entry) => entry.$2.index == entry.$1)) {
          await BookDao(_db).updateTotalChapterNum(
            book.bookUrl,
            dbChapters.where((c) => !c.isVolume).length,
          );
        }
      } catch (error) {
        LogHelper.warning('[本地目录] 同步有效总章数失败，继续读取已有目录', error: error);
      }
      return dbChapters
          .map(
            (c) => ChapterInfo(
              title: c.title,
              startByte: c.start ?? 0,
              endByte: c.end ?? 0,
              isVolume: c.isVolume,
              level: c.level,
              parentId: c.parentId,
              isFallback: c.isFallback,
            ),
          )
          .toList();
    }
    return [];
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
    final markerPattern = RegExp(r'\[\[LEGADO_EPUB_ANCHOR\|([^\]]+)\]\]');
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

  /// 候选扫描完成后才提交编码、目录、保守进度与字数失效。
  /// 跨编码只迁移字节范围、标题与完整解码文本都不变的现代offset书签。
  /// 其余坐标不猜测；当前阅读进度仍从保守章锚的页0开始。
  Future<int> saveChaptersAndCharsetToDb(
    String bookUrl,
    List<ChapterInfo> chapters, {
    required String? charset,
    required int currentChapterIndex,
    required bool Function() isActive,
    FileStat? scannedFileStat,
  }) async {
    final firstReadable = chapters.indexWhere((c) => !c.isVolume);
    if (firstReadable < 0) throw StateError('新目录没有可读章节');
    // 文件读取在SQL事务外；事务内逐字段复验快照，拒绝准备期间的增删改。
    final proof = await _prepareTxtBookmarkEncodingProof(
      bookUrl,
      chapters,
      charset,
      scannedFileStat,
      isActive,
    );

    return _db.transaction(() async {
      void checkActive() {
        if (!isActive()) throw StateError('阅读会话已失效，保留原编码和目录');
      }

      checkActive();
      final book = await (_db.select(
        _db.books,
      )..where((t) => t.bookUrl.equals(bookUrl))).getSingleOrNull();
      if (book == null) throw StateError('书籍已不存在');
      final oldChapters = await _chapterDao.getChaptersByBookUrl(bookUrl);
      final marks = await _txtBookmarks(bookUrl);
      if (proof != null) {
        if (book.charset != proof.charset ||
            !_sameRows(oldChapters, proof.chapters) ||
            !_sameRows(marks, proof.bookmarks)) {
          throw StateError('书签校验后书籍数据已变化，请重新切换编码');
        }
        await proof.checkFile();
      }
      if ((book.charset ?? '') != (charset ?? '')) {
        if (marks.isNotEmpty && proof == null) {
          throw StateError('本书已有书签，暂不支持安全迁移跨编码位置，已保留原编码和目录');
        }
      }
      final old = oldChapters.where((c) => c.index == currentChapterIndex);
      var relocated = firstReadable;
      if (old.length == 1 && !old.single.isVolume && old.single.start != null) {
        final matches = [
          for (var i = 0; i < chapters.length; i++)
            if (!chapters[i].isVolume &&
                chapters[i].startByte == old.single.start)
              i,
        ];
        if (matches.length == 1) relocated = matches.single;
      }

      await _saveChapters(bookUrl, chapters);
      await (_db.update(
        _db.books,
      )..where((t) => t.bookUrl.equals(bookUrl))).write(
        BooksCompanion(
          charset: Value(charset),
          durChapterIndex: Value(relocated),
          durChapterPos: const Value(0),
          durChapterTitle: Value(chapters[relocated].title),
          durChapterTime: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );

      // 字面前缀与整数后缀匹配控制器实际读取的保留键；URL中的%/_
      // 不作为SQL通配符。历史无metadata的缓存也必须一起失效。
      final prefix = 'wordcount_${bookUrl}_';
      final caches = await _db.select(_db.caches).get();
      for (final cache in caches) {
        if (cache.key.startsWith(prefix) &&
            int.tryParse(cache.key.substring(prefix.length)) != null) {
          await (_db.delete(
            _db.caches,
          )..where((t) => t.key.equals(cache.key))).go();
        }
      }
      if (proof != null) await proof.checkFile();
      checkActive();
      return relocated;
    });
  }

  Future<List<Bookmark>> _txtBookmarks(String bookUrl) =>
      (_db.select(_db.bookmarks)
            ..where((t) => t.bookUrl.equals(bookUrl))
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .get();

  static bool _sameRows<T>(List<T> left, List<T> right) {
    if (left.length != right.length) return false;
    for (var i = 0; i < left.length; i++) {
      if (left[i] != right[i]) return false;
    }
    return true;
  }

  static TextEncodingType? _explicitTxtEncoding(String? charset) =>
      switch (charset) {
        'UTF-8' => TextEncodingType.utf8,
        'UTF-16LE' => TextEncodingType.utf16le,
        'UTF-16BE' => TextEncodingType.utf16be,
        'GBK' => TextEncodingType.gbk,
        'GB18030' => TextEncodingType.gb18030,
        'Latin1' => TextEncodingType.latin1,
        _ => null,
      };

  Future<_TxtBookmarkEncodingProof?> _prepareTxtBookmarkEncodingProof(
    String bookUrl,
    List<ChapterInfo> chapters,
    String? charset,
    FileStat? scannedStat,
    bool Function() isActive,
  ) async {
    final book = await (_db.select(
      _db.books,
    )..where((t) => t.bookUrl.equals(bookUrl))).getSingleOrNull();
    if (book == null || (book.charset ?? '') == (charset ?? '')) return null;
    final marks = await _txtBookmarks(bookUrl);
    if (marks.isEmpty) return null;
    Never reject() => throw StateError('无法确认书签章节与解码正文完全不变，已保留原编码、目录和全部书签');
    final oldEncoding = _explicitTxtEncoding(book.charset);
    final newEncoding = _explicitTxtEncoding(charset);
    if (oldEncoding == null ||
        newEncoding == null ||
        scannedStat == null ||
        scannedStat.type != FileSystemEntityType.file ||
        !bookUrl.startsWith(AppConstants.localScheme) ||
        !_getFilePath(bookUrl).toLowerCase().endsWith('.txt')) {
      reject();
    }
    final old = await _chapterDao.getChaptersByBookUrl(bookUrl);
    final proof = _TxtBookmarkEncodingProof(
      charset: book.charset,
      chapters: old,
      bookmarks: marks,
      file: File(_getFilePath(bookUrl)),
      scannedStat: scannedStat,
    );
    await proof.checkFile();
    final oldByStart = <int, BookChapterData?>{};
    for (final chapter in old) {
      final start = chapter.start;
      if (!chapter.isVolume && start != null) {
        oldByStart.update(start, (_) => null, ifAbsent: () => chapter);
      }
    }
    final newByStart = <int, ChapterInfo?>{};
    for (final chapter in chapters) {
      if (!chapter.isVolume) {
        newByStart.update(
          chapter.startByte,
          (_) => null,
          ifAbsent: () => chapter,
        );
      }
    }
    final indices = <int>{};
    var total = 0;
    final prefix = '$bookUrl#chapter=';
    for (final mark in marks) {
      final index = mark.chapterUrl.startsWith(prefix)
          ? int.tryParse(mark.chapterUrl.substring(prefix.length))
          : null;
      final pos = mark.pagePos;
      final offset = pos != null && pos.startsWith('offset:')
          ? int.tryParse(pos.substring('offset:'.length))
          : null;
      if (index == null ||
          index < 0 ||
          index >= old.length ||
          mark.chapterUrl != '$prefix$index' ||
          offset == null ||
          offset < 0 ||
          pos != 'offset:$offset') {
        reject();
      }
      if (!indices.add(index)) continue;
      final source = old[index];
      final start = source.start;
      final end = source.end;
      if (source.index != index ||
          source.url != mark.chapterUrl ||
          source.isVolume ||
          start == null ||
          end == null ||
          start < 0 ||
          end <= start ||
          end > scannedStat.size ||
          oldByStart[start] != source) {
        reject();
      }
      final target = newByStart[start];
      if (target == null ||
          target.endByte != end ||
          target.title != source.title) {
        reject();
      }
      final length = end - start;
      total += length;
      if (length > 4 * 1024 * 1024 || total > 32 * 1024 * 1024) reject();
    }
    final input = await proof.file.open();
    try {
      for (final index in indices) {
        if (!isActive()) reject();
        final chapter = old[index];
        final length = chapter.end! - chapter.start!;
        await input.setPosition(chapter.start!);
        final bytes = await input.read(length);
        if (bytes.length != length ||
            oldEncoding.decode(bytes) != newEncoding.decode(bytes)) {
          reject();
        }
      }
    } finally {
      await input.close();
    }
    await proof.checkFile();
    return proof;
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

      final content = await _readEpubText(cacheFile);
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
    // 重扫可能改变章节数与顺序，而书签用 chapterUrl（含章节索引）定位。
    // 先把旧章节按 startByte 对齐到新索引并迁移书签，再删旧目录，
    // 避免章节重排后书签指向错误的章节。
    final moved = await _db.transaction(() async {
      final oldChapters = await _chapterDao.getChaptersByBookUrl(bookUrl);
      final moved = oldChapters.isEmpty
          ? 0
          : await _migrateBookmarksForRescan(bookUrl, oldChapters, chapters);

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
          isFallback: Value(chapter.isFallback),
        );
      }).toList();

      await _chapterDao.importChapters(companions);
      await BookDao(_db).updateTotalChapterNum(
        bookUrl,
        chapters.where((c) => !c.isVolume).length,
      );
      return moved;
    });
    if (moved > 0) {
      LogHelper.info('[Reader] 章节重扫后已按 startByte 对齐 $moved 条书签');
    }
  }

  /// 章节重扫后的书签对齐：书签 chapterUrl 里的章节索引按 startByte
  /// 映射到新列表。未匹配记录不删除；若保留地址会误指另一可读章，拒绝重扫。
  /// 必须在目录保存事务内调用，临时地址和新目录一起提交或回滚。
  Future<int> _migrateBookmarksForRescan(
    String bookUrl,
    List<BookChapterData> oldChapters,
    List<ChapterInfo> newChapters,
  ) async {
    final marks = await (_db.select(
      _db.bookmarks,
    )..where((tbl) => tbl.bookUrl.equals(bookUrl))).get();
    if (marks.isEmpty) return 0;

    final oldStartByIndex = <int, int>{
      for (final c in oldChapters) c.index: c.start ?? -1,
    };
    final newIndexByStart = <int, int?>{};
    for (var i = 0; i < newChapters.length; i++) {
      final chapter = newChapters[i];
      if (chapter.isVolume) continue;
      newIndexByStart.update(chapter.startByte, (_) => null, ifAbsent: () => i);
    }
    final moves = <({int id, String url})>[];
    final finalKeys = <(String, int)>{};
    final reservedUrls = {for (final mark in marks) mark.chapterUrl};
    final prefix = '$bookUrl#chapter=';
    for (final mark in marks) {
      var finalUrl = mark.chapterUrl;
      final oldIndex = finalUrl.startsWith(prefix)
          ? int.tryParse(finalUrl.substring(prefix.length))
          : null;
      if (oldIndex != null && finalUrl == '$prefix$oldIndex') {
        final oldStart = oldStartByIndex[oldIndex];
        final newIndex = oldStart == null || oldStart < 0
            ? null
            : newIndexByStart[oldStart];
        if (newIndex != null) {
          finalUrl = '$prefix$newIndex';
        } else {
          // 原索引若被新可读章复用，保持旧 URL 也会静默跳错，必须保留旧目录。
          if (oldIndex >= 0 &&
              oldIndex < newChapters.length &&
              !newChapters[oldIndex].isVolume) {
            throw StateError('重扫无法安全对齐书签章节: ${mark.chapterName}');
          }
          LogHelper.warning(
            '[Reader] 书签章节在新目录中未找到对应位置，保持失效记录: ${mark.chapterName}',
          );
        }
      }
      if (!finalKeys.add((finalUrl, mark.pageIndex))) {
        throw StateError('重扫后的书签地址冲突，保留原目录与书签');
      }
      reservedUrls.add(finalUrl);
      if (finalUrl != mark.chapterUrl) moves.add((id: mark.id, url: finalUrl));
    }

    Future<void> updateUrl(int id, String url) =>
        (_db.update(_db.bookmarks)..where((tbl) => tbl.id.equals(id))).write(
          BookmarksCompanion(chapterUrl: Value(url)),
        );

    // SQLite 的 UNIQUE 即时检查；先腾空全部移动地址，支持前移、后移及交换。
    var counter = 0;
    for (final move in moves) {
      String temporary;
      do {
        temporary = '$bookUrl#bookmark-rescan=${counter++}';
      } while (!reservedUrls.add(temporary));
      await updateUrl(move.id, temporary);
    }
    for (final move in moves) {
      await updateUrl(move.id, move.url);
    }
    return moves.length;
  }
}
