import 'dart:io';
import 'dart:convert';
import 'dart:math';
import 'package:path/path.dart' as p;
import 'package:charset/charset.dart';
import '../../data/entities/book.dart';
import '../../utils/logger.dart';
import '../../utils/path_utils.dart';
import 'book_file_parser.dart';
import 'local_book_result.dart';

class ChapterOffset {
  final String title;
  final int startByte;
  final int endByte;

  const ChapterOffset({
    required this.title,
    required this.startByte,
    required this.endByte,
  });

  int get length => endByte - startByte;
}

enum TextEncodingType { utf8, utf16le, utf16be, gbk, gb18030, latin1 }

extension TextEncodingDecode on TextEncodingType {
  static bool _hasReportedDecodeError = false;

  /// 重置错误标记（在新的扫描任务开始时调用）
  static void resetErrorFlags() {
    _hasReportedDecodeError = false;
  }

  String decode(List<int> bytes) {
    try {
      switch (this) {
        case TextEncodingType.utf8:
          return utf8.decode(bytes, allowMalformed: true);
        case TextEncodingType.utf16le:
          return _decodeUtf16(bytes, true);
        case TextEncodingType.utf16be:
          return _decodeUtf16(bytes, false);
        case TextEncodingType.gbk:
          return GbkCodec(allowMalformed: true).decode(bytes);
        case TextEncodingType.gb18030:
          return GbkCodec(allowMalformed: true).decode(bytes);
        case TextEncodingType.latin1:
          return latin1.decode(bytes, allowInvalid: true);
      }
    } catch (e) {
      if (!_hasReportedDecodeError) {
        _hasReportedDecodeError = true;
        print('⚠️ [解码错误] $name 解码失败，回退到 UTF-8 容错模式: $e');
      }
      return utf8.decode(bytes, allowMalformed: true);
    }
  }

  /// 解码 UTF-16 字节
  static String _decodeUtf16(List<int> bytes, bool littleEndian) {
    // 移除 BOM（如果存在）
    int start = 0;
    if (bytes.length >= 2) {
      if (littleEndian && bytes[0] == 0xFF && bytes[1] == 0xFE) {
        start = 2; // UTF-16 LE BOM
      } else if (!littleEndian && bytes[0] == 0xFE && bytes[1] == 0xFF) {
        start = 2; // UTF-16 BE BOM
      }
    }

    final codeUnits = <int>[];
    for (int i = start; i < bytes.length - 1; i += 2) {
      final codeUnit = littleEndian
          ? (bytes[i] | (bytes[i + 1] << 8))
          : ((bytes[i] << 8) | bytes[i + 1]);
      codeUnits.add(codeUnit);
    }

    return String.fromCharCodes(codeUnits);
  }
}

class TxtParser extends BookFileParser {
  @override
  List<String> get supportedExtensions => ['.txt'];

  static final _chapterPatterns = [
    RegExp(r'^第[零一二三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟\d]+[章节回卷集部篇]', multiLine: true),
    RegExp(r'^Chapter\s+\d+', multiLine: true, caseSensitive: false),
    RegExp(r'^\d+[\.、]\s*\S+', multiLine: true),
    RegExp(r'^【.+?】', multiLine: true),
    RegExp(r'^卷[零一二三四五六七八九十百千万\d]+', multiLine: true),
    RegExp(r'^序章|^序言|^前言|^引子|^楔子|^尾声|^后记|^番外', multiLine: true),
    RegExp(r'^.{0,8}(章|卷|篇)[^。，；：]*$', multiLine: true),
  ];

  static TextEncodingType detectEncoding(List<int> sampleBytes) {
    // 检测 UTF-16 BOM
    if (sampleBytes.length >= 2) {
      if (sampleBytes[0] == 0xFF && sampleBytes[1] == 0xFE) {
        return TextEncodingType.utf16le; // UTF-16 LE BOM
      }
      if (sampleBytes[0] == 0xFE && sampleBytes[1] == 0xFF) {
        return TextEncodingType.utf16be; // UTF-16 BE BOM
      }
    }

    // 检测 UTF-8 BOM
    if (sampleBytes.length >= 3 &&
        sampleBytes[0] == 0xEF &&
        sampleBytes[1] == 0xBB &&
        sampleBytes[2] == 0xBF) {
      return TextEncodingType.utf8;
    }

    // 尝试 UTF-8 解码
    try {
      final result = utf8.decode(sampleBytes, allowMalformed: false);
      if (_isValidChineseText(result)) {
        return TextEncodingType.utf8;
      }
    } catch (_) {}

    // 尝试 GBK/GB18030 解码
    try {
      gbk.decode(sampleBytes);
      return TextEncodingType.gb18030;
    } catch (_) {}

    // 尝试 UTF-16 LE（无 BOM）
    if (sampleBytes.length >= 2) {
      try {
        final result = TextEncodingDecode._decodeUtf16(sampleBytes, true);
        if (_isValidChineseText(result)) {
          return TextEncodingType.utf16le;
        }
      } catch (_) {}
    }

    return TextEncodingType.utf8;
  }

  static bool _isValidChineseText(String text) {
    final sample = text.length > 100 ? text.substring(0, 100) : text;
    final chineseRegex = RegExp(r'[\u4e00-\u9fa5]');
    return chineseRegex.hasMatch(sample);
  }

  static bool _isChapterTitle(String line, {List<String> extraPatterns = const []}) {
    if (line.length > 100) return false;
    if (line.contains('。') || line.contains('，')) return false;

    // 保底规则排除：包含以下关键词的行不是章节标题
    if (RegExp(r'参考|参见|请见|如图|如表|所示|如下|以下|以上|说明|注意|提示|备注|标签|描述|搜索|问题|回答|分享|推荐|关注|收藏').hasMatch(line)) return false;

    // 用户明确选择了规则时，只用用户规则；否则用内置规则
    if (extraPatterns.isNotEmpty) {
      for (final patternStr in extraPatterns) {
        try {
          if (RegExp(patternStr, multiLine: true).hasMatch(line)) return true;
        } catch (_) {}
      }
      return false;
    }
    return _chapterPatterns.any((p) => p.hasMatch(line));
  }

  /// 快速扫描：只读前 [scanBytes] 字节，找第一个章节标记
  /// [extraPatterns] 是用户自定义的正则规则，优先级低于内置规则
  static Future<ChapterOffset?> quickScanFirstChapter(
    String filePath, {
    int scanBytes = 2000,
    List<String> extraPatterns = const [],
  }) async {
    final file = File(filePath);
    if (!await file.exists()) return null;

    final fileSize = await file.length();
    final raf = await file.open(mode: FileMode.read);
    try {
      final readSize = min(scanBytes, fileSize);
      await raf.setPosition(0);
      final sampleBytes = await raf.read(readSize);
      final encoding = detectEncoding(sampleBytes);

      var lineStart = 0;
      for (var i = 0; i < sampleBytes.length; i++) {
        if (sampleBytes[i] == 0x0A) {
          final lineStartByte = lineStart;
          final lineBytes =
              i > lineStart ? sampleBytes.sublist(lineStart, i) : <int>[];
          lineStart = i + 1;

          if (lineBytes.isNotEmpty) {
            final line = encoding.decode(lineBytes);
            final trimmed = line.trim();
            if (trimmed.isNotEmpty && _isChapterTitle(trimmed, extraPatterns: extraPatterns)) {
              return ChapterOffset(
                title: trimmed,
                startByte: lineStartByte,
                endByte: fileSize,
              );
            }
          }
        }
      }

      if (lineStart < sampleBytes.length) {
        final lineBytes = sampleBytes.sublist(lineStart);
        if (lineBytes.isNotEmpty) {
          final line = encoding.decode(lineBytes);
          final trimmed = line.trim();
          if (trimmed.isNotEmpty && _isChapterTitle(trimmed, extraPatterns: extraPatterns)) {
            return ChapterOffset(
              title: trimmed,
              startByte: lineStart,
              endByte: fileSize,
            );
          }
        }
      }

      return null;
    } finally {
      await raf.close();
    }
  }

  /// 流式全文章节扫描（可在 Isolate 中运行）
  /// 使用 RandomAccessFile + 64KB 缓冲区，逐行扫描章节标记
  /// [extraPatterns] 是用户自定义的正则规则
  static Future<List<ChapterOffset>> fullScanChapters(
    String filePath, {
    List<String> extraPatterns = const [],
    TextEncodingType? encoding,
  }) async {
    final file = File(filePath);
    if (!await file.exists()) {
      return [ChapterOffset(title: '全文', startByte: 0, endByte: 0)];
    }

    final fileSize = await file.length();
    final raf = await file.open(mode: FileMode.read);
    try {
      await raf.setPosition(0);
      if (encoding == null) {
        final sampleSize = min(4096, fileSize);
        final sampleBytes = await raf.read(sampleSize);
        encoding = detectEncoding(sampleBytes);
      }

      const bufferSize = 65536;
      var offsets = <ChapterOffset>[];
      var filePosition = 0;
      var lineStartByte = 0;
      var remainderBytes = <int>[];

      while (filePosition < fileSize) {
        final readSize = min(bufferSize, fileSize - filePosition);
        final buffer = await raf.read(readSize);
        filePosition += readSize;

        final combined = remainderBytes.isEmpty
            ? buffer
            : [...remainderBytes, ...buffer];
        remainderBytes = [];

        var lineDataStart = 0;
        for (var i = 0; i < combined.length; i++) {
          if (combined[i] == 0x0A) {
            final lineBytes =
                i > lineDataStart ? combined.sublist(lineDataStart, i) : <int>[];
            final lineAbsoluteStart = lineStartByte;
            lineStartByte += lineBytes.length + 1;
            lineDataStart = i + 1;

            if (lineBytes.isNotEmpty) {
              final line = encoding.decode(lineBytes);
              final trimmed = line.trim();

              if (trimmed.isNotEmpty && _isChapterTitle(trimmed, extraPatterns: extraPatterns)) {
                if (offsets.isNotEmpty) {
                  final last = offsets.last;
                  offsets[offsets.length - 1] = ChapterOffset(
                    title: last.title,
                    startByte: last.startByte,
                    endByte: lineAbsoluteStart,
                  );
                }
                offsets.add(ChapterOffset(
                  title: trimmed,
                  startByte: lineAbsoluteStart,
                  endByte: fileSize,
                ));
              }
            }
          }
        }

        if (lineDataStart < combined.length) {
          remainderBytes = combined.sublist(lineDataStart);
        }
      }

      if (remainderBytes.isNotEmpty) {
        final line = encoding.decode(remainderBytes);
        final trimmed = line.trim();
        if (trimmed.isNotEmpty && _isChapterTitle(trimmed)) {
          if (offsets.isNotEmpty) {
            final last = offsets.last;
            offsets[offsets.length - 1] = ChapterOffset(
              title: last.title,
              startByte: last.startByte,
              endByte: lineStartByte,
            );
          }
          offsets.add(ChapterOffset(
            title: trimmed,
            startByte: lineStartByte,
            endByte: fileSize,
          ));
        }
      }

      // 合并过近的相邻章节（< 300 字节），消除保底规则的假阳性匹配
      if (offsets.length > 1) {
        const minGap = 300;
        final merged = <ChapterOffset>[];
        for (final offset in offsets) {
          if (merged.isEmpty) {
            merged.add(offset);
          } else {
            final last = merged.last;
            final gap = offset.startByte - last.startByte;
            if (gap < minGap) {
              // 假章节：把它的内容合并到上一章
              merged[merged.length - 1] = ChapterOffset(
                title: last.title,
                startByte: last.startByte,
                endByte: offset.endByte,
              );
            } else {
              // 真章节：闭合上一章的 endByte，添加新章节
              merged[merged.length - 1] = ChapterOffset(
                title: last.title,
                startByte: last.startByte,
                endByte: offset.startByte,
              );
              merged.add(offset);
            }
          }
        }
        // 确保最后一章的 endByte 为 fileSize
        final lastMerged = merged.last;
        merged[merged.length - 1] = ChapterOffset(
          title: lastMerged.title,
          startByte: lastMerged.startByte,
          endByte: fileSize,
        );
        offsets = merged;
      }

      if (offsets.isNotEmpty) {
        final last = offsets.last;
        offsets[offsets.length - 1] = ChapterOffset(
          title: last.title,
          startByte: last.startByte,
          endByte: fileSize,
        );
        return offsets;
      }

      return _splitByFixedLength(fileSize);
    } finally {
      await raf.close();
    }
  }

  static List<ChapterOffset> _splitByFixedLength(int fileSize) {
    if (fileSize == 0) {
      return [ChapterOffset(title: '全文', startByte: 0, endByte: 0)];
    }
    const int charsPerChapter = 5000;
    final estimatedChars = fileSize ~/ 3;
    final chapterCount = max(1, (estimatedChars / charsPerChapter).ceil());

    if (chapterCount <= 1) {
      return [ChapterOffset(title: '全文', startByte: 0, endByte: fileSize)];
    }

    final chapters = <ChapterOffset>[];
    final bytesPerChapter = fileSize ~/ chapterCount;

    for (var i = 0; i < chapterCount; i++) {
      chapters.add(ChapterOffset(
        title: '第 ${i + 1} 章',
        startByte: i * bytesPerChapter,
        endByte: (i + 1) < chapterCount ? (i + 1) * bytesPerChapter : fileSize,
      ));
    }

    return chapters;
  }

  /// 按章节偏移量读取内容（只读取章节范围，不读全文）
  static Future<String> readChapterContent(
    String filePath,
    ChapterOffset offset, {
    TextEncodingType? encoding,
  }) async {
    final raf = await File(filePath).open(mode: FileMode.read);
    try {
      await raf.setPosition(offset.startByte);
      final bytes = await raf.read(offset.length);
      if (encoding != null) {
        return encoding.decode(bytes);
      }
      return utf8.decode(bytes, allowMalformed: true);
    } finally {
      await raf.close();
    }
  }

  @override
  Future<LocalBookResult> parse(File file) async {
    LogHelper.info('开始解析TXT文件: ${file.path}');

    final offsets = await fullScanChapters(file.path);
    LogHelper.debug('扫描到 ${offsets.length} 个章节');

    final header = await _readFileHeader(file, 1024);
    final bookName = _extractBookName(file, header);
    final author = _extractAuthor(header);

    LogHelper.debug('解析完成: 书名=$bookName, 作者=$author, 章节数=${offsets.length}');

    final chapters = <LocalChapter>[];
    for (var i = 0; i < offsets.length; i++) {
      final offset = offsets[i];
      chapters.add(LocalChapter(
        title: offset.title,
        startIndex: offset.startByte,
        endIndex: offset.endByte,
      ));
    }

    final book = Book(
      bookUrl: 'local://${file.path}',
      origin: 'local',
      originName: '本地书籍',
      name: bookName,
      author: author,
    );

    await _copyToCache(file, book.bookUrl);

    return LocalBookResult(
      book: book,
      chapters: chapters,
      fullContent: '',
    );
  }

  Future<String> _readFileHeader(File file, int maxBytes) async {
    final raf = await file.open(mode: FileMode.read);
    try {
      final bytes = await raf.read(maxBytes);
      final encoding = detectEncoding(bytes);
      return encoding.decode(bytes);
    } finally {
      await raf.close();
    }
  }

  String _extractBookName(File file, String content) {
    final lines = content.split('\n');
    for (final line in lines.take(10)) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;

      final nameMatch = RegExp(r'书名[：:]\s*(.+)').firstMatch(trimmed);
      if (nameMatch != null) return nameMatch.group(1)!.trim();

      final bookMatch = RegExp(r'《(.+?)》').firstMatch(trimmed);
      if (bookMatch != null) return bookMatch.group(1)!.trim();

      if (!_isChapterTitle(trimmed) && trimmed.length < 50) return trimmed;
    }
    return p.basenameWithoutExtension(file.path);
  }

  String _extractAuthor(String content) {
    final lines = content.split('\n');
    for (final line in lines.take(20)) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;

      final authorMatch = RegExp(r'作者[：:]\s*(.+)').firstMatch(trimmed);
      if (authorMatch != null) return authorMatch.group(1)!.trim();

      final authorMatch2 = RegExp(r'(.+?)\s*著').firstMatch(trimmed);
      if (authorMatch2 != null && authorMatch2.group(1)!.length < 20) {
        return authorMatch2.group(1)!.trim();
      }
    }
    return '未知作者';
  }

  Future<void> _copyToCache(File file, String bookUrl) async {
    try {
      final cachePath = PathUtils.getBookCachePath(bookUrl);
      await file.copy(cachePath);
      LogHelper.debug('文件已复制到缓存: $cachePath');
    } catch (e) {
      LogHelper.warning('复制文件到缓存失败', error: e);
    }
  }
}
