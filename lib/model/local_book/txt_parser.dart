import 'dart:io';
import 'dart:convert';
import 'dart:math';
import 'package:path/path.dart' as p;
import 'package:charset/charset.dart';
import '../../config/app_constants.dart';
import '../../data/entities/book.dart';
import '../../utils/logger.dart';
import '../../utils/path_utils.dart';
import 'book_file_parser.dart';
import 'local_book_result.dart';

class ChapterOffset {
  final String title;
  final int startByte;
  final int endByte;
  final bool isVolume;
  final int level;
  final String? parentId;
  final int matchPriority;
  final bool fromExtraPattern;

  const ChapterOffset({
    required this.title,
    required this.startByte,
    required this.endByte,
    this.isVolume = false,
    this.level = 1,
    this.parentId,
    this.matchPriority = 0,
    this.fromExtraPattern = false,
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
        LogHelper.warning('[TxtParser] $name 解码失败，回退到 UTF-8 容错模式', error: e);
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
      // 过滤孤立代理码位（0xD800-0xDFFF），防止产生无效 UTF-16 字符串
      if (codeUnit >= 0xD800 && codeUnit <= 0xDFFF) continue;
      codeUnits.add(codeUnit);
    }

    return String.fromCharCodes(codeUnits);
  }
}

class TxtParser extends BookFileParser {
  @override
  List<String> get supportedExtensions => ['.txt'];

  static final _filterRegex = RegExp(r'参考|参见|请见|如图|如表|所示|备注|标签|搜索|收藏');

  static final _chapterPatterns = [
    // === 基础规则 ===
    RegExp(r'^第[零一二三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟\d]+[章节回卷集部篇]', multiLine: true),
    RegExp(r'^Chapter\s+\d+', multiLine: true, caseSensitive: false),
    RegExp(r'^\d+[\.、]\s*\S+', multiLine: true),
    RegExp(r'^【.+?】', multiLine: true),
    RegExp(r'^卷[零一二三四五六七八九十百千万\d]+', multiLine: true),
    RegExp(r'^序章|^序言|^前言|^引子|^楔子|^尾声|^后记|^番外', multiLine: true),
    RegExp(r'^.{0,8}(章|卷|篇)[^。，；：]*$', multiLine: true),
    // === 目录风格 ===
    RegExp(
      r'^[　\s]{0,4}(?:序章|楔子|正文(?!完|结)|终章|后记|尾声|番外|第\s{0,4}[\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节(?!课)|卷|集(?![合和])|部(?![分赛游])|篇(?!张))).{0,30}$',
      multiLine: true,
    ),
    RegExp(
      r'^[　\s]{0,4}(?:(?:内容|文章)?简介|文案|前言|序章|楔子|正文(?!完|结)|终章|后记|尾声|番外|第\s{0,4}[\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节(?!课)|卷|集(?![合和])|部(?![分赛游])|回(?![合来事去])|场(?![和合比电是])|篇(?!张))).{0,30}$',
      multiLine: true,
    ),
    RegExp(
      r'^[　\s]{0,4}(?:序章|楔子|正文(?!完|结)|终章|后记|尾声|番外|第\s{0,4}[\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节(?!课)|卷|集(?![合和])|部(?![分赛游])|回(?![合来事去])|场(?![和合比电是])|话|篇(?!张))).{0,30}$',
      multiLine: true,
    ),
    // === 数字分隔符 ===
    RegExp(r'^[ 　\t]{0,4}\d{1,5}[:：,.， 、_—\-].{1,30}$', multiLine: true),
    RegExp(
      r'^[ 　\t]{0,4}(?:序章|楔子|正文(?!完|结)|终章|后记|尾声|番外|[零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8}章?)[ 、_—\-].{1,30}$',
      multiLine: true,
    ),
    RegExp(
      r'^[ 　\t]{0,4}(?:序章|楔子|正文(?!完|结)|终章|后记|尾声|番外|[零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8}章?[ 、_—\-]|\d{1,5}章?[:：,.， 、_—\-]).{0,30}$',
      multiLine: true,
    ),
    // === 英文章节 ===
    RegExp(
      r'^[ 　\t]{0,4}(?:[Cc]hapter|[Ss]ection|[Pp]art|ＰＡＲＴ|[Nn][oO][.、]|[Ee]pisode)\s{0,4}\d{1,4}.{0,30}$',
      multiLine: true,
    ),
    // === 符号与特殊格式 ===
    RegExp(
      r'^[　\s]{0,4}[【〔〖「『〈［\[](?:第|[Cc]hapter)[\d零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,10}[章节].{0,20}$',
      multiLine: true,
    ),
    RegExp(
      r'^[ \t　]{0,4}(?:(?:内容|文章)?简介|文案|前言|序章|楔子|正文(?!完|结)|终章|后记|尾声|番外|[卷章][\d零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8})[ 　]{0,4}.{0,30}$',
      multiLine: true,
    ),
    RegExp(
      r'^[一-龥]{1,20}[ 　\t]{0,4}[(（][\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8}[)）][ 　\t]{0,4}$',
      multiLine: true,
    ),
    RegExp(r'^={3,6}.{1,40}?={1,6}$', multiLine: true),
    RegExp(
      r'^[ 　\t]{0,4}(?:.{0,15}分[页节章段]阅读[-_ ]|第\s{0,4}[\d零一二两三四五六七八九十百千万]{1,6}\s{0,4}[页节]).{0,30}$',
      multiLine: true,
    ),
    // === 通用规则（兜底） ===
    RegExp(
      r'^.{0,6}(?:[引楔]子|正文(?!完|结)|[引序前]言|[序终]章|扉页|[上中下][部篇卷]|卷首语|后记|尾声|番外|={2,4}|第\s{0,4}[\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节(?!课)|卷|页[、 　]|集(?![合和])|部(?![分是门落])|篇(?!张))).{0,40}$|^.{0,6}[\d零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟a-z]{1,8}[、. 　].{0,20}$',
      multiLine: true,
      caseSensitive: false,
    ),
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

  static final _shortStandaloneChapterTitles = {
    '序章',
    '序言',
    '前言',
    '引子',
    '楔子',
    '尾声',
    '后记',
    '终章',
  };

  static final _strictNumberedTitlePattern = RegExp(
    r'^(?:={2,6})?[　\s]*(?:第\s{0,4}[\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节|回|卷|集|部|篇|话)|[Cc]hapter\s+\d+|【.+?】).{0,40}$',
  );

  static bool _matchesExtraPattern(String line, List<String> extraPatterns) {
    for (final patternStr in extraPatterns) {
      try {
        if (RegExp(patternStr, multiLine: true).hasMatch(line)) return true;
      } catch (_) {}
    }
    return false;
  }

  static bool _isChapterTitle(
    String line, {
    List<String> extraPatterns = const [],
  }) {
    final normalized = line.trim();

    // 1. 长度检查（原项目 3-80，放宽到 3-100；序章/楔子/后记等允许 2 字）
    if (normalized.length > 100) return false;
    if (normalized.length < 3 &&
        !_shortStandaloneChapterTitles.contains(normalized)) {
      return false;
    }

    // 2. 标点排除
    if (normalized.contains('。') ||
        normalized.contains('，') ||
        normalized.contains('！') ||
        normalized.contains('？')) {
      return false;
    }

    // 3. 关键词排除
    if (_filterRegex.hasMatch(normalized)) return false;

    if (_shortStandaloneChapterTitles.contains(normalized)) return true;

    // 4. 正则匹配
    // 如果用户有自定义规则，优先使用用户规则
    if (extraPatterns.isNotEmpty) {
      if (_matchesExtraPattern(normalized, extraPatterns)) return true;
      // 用户规则未匹配时，使用基础内置规则兜底（确保基本格式能被识别）
      // 这些是用户通常期望的基本匹配，不会与用户规则冲突
      return _basicChapterPatterns.any((p) => p.hasMatch(normalized));
    }

    // 没有用户规则时，使用完整内置规则
    return _chapterPatterns.any((p) => p.hasMatch(normalized));
  }

  /// 基础章节规则（用户规则未匹配时的兜底，确保基本格式能被识别）
  static final _basicChapterPatterns = [
    RegExp(r'^第[零一二三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟\d]+[章节回卷集部篇]'), // 第X章、第X卷
    RegExp(r'^Chapter\s+\d+', caseSensitive: false), // Chapter X
    RegExp(r'^\d+[\.、]\s*\S+'), // 数字序号
    RegExp(r'^【.+?】'), // 书名号标题
    RegExp(r'^卷[零一二三四五六七八九十百千万\d]+'), // 卷X
    RegExp(r'^序章|^序言|^前言|^引子|^楔子|^尾声|^后记|^番外'), // 特殊章节
  ];

  static final _volumePatterns = [
    RegExp(r'^第[零一二三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟\d]+卷'),
    RegExp(r'^卷[零一二三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟\d]+'),
    RegExp(r'^[　\s]{0,4}第\s{0,4}[\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}卷'),
    RegExp(r'^[　\s]{0,4}卷\s{0,4}[\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+'),
  ];

  /// 检测卷标题（如 "第一卷 风起云涌"、"卷二 剑指苍穹"）
  /// 卷标题始终使用内置规则识别（用户规则只控制章节标题）
  static bool _isVolumeTitle(String line) {
    if (line.length < 3 || line.length > 100) return false;
    if (line.contains('。') ||
        line.contains('，') ||
        line.contains('！') ||
        line.contains('？')) {
      return false;
    }

    // 使用内置卷标题规则
    return _volumePatterns.any((p) => p.hasMatch(line));
  }

  /// 从行中提取用于显示的标题
  /// - 保留完整的 "第X卷/章 + 标题" 结构
  /// - 仅去除行尾多余的标点符号（：:。，、等）
  /// - "第一卷笼中雀:" → "第一卷笼中雀"
  /// - "第一章惊蛰" → "第一章惊蛰"
  /// - "第三卷 新世界。" → "第三卷 新世界"
  static final _trailingPunctRegex = RegExp(r'[：:。、，！？!\?\s]+$');

  static String _extractTitle(String line) {
    return line.trim().replaceAll(_trailingPunctRegex, '');
  }

  static int _matchPriority(
    String title, {
    required bool isVolume,
    required bool matchedExtraPattern,
  }) {
    if (isVolume) return 100;
    if (matchedExtraPattern) return 95;
    if (_strictNumberedTitlePattern.hasMatch(title)) return 90;
    if (_shortStandaloneChapterTitles.contains(title)) return 85;
    if (title.startsWith('番外')) return 80;
    return 60;
  }

  static bool _isProtectedShortTitle(String title) {
    return _shortStandaloneChapterTitles.contains(title) ||
        title.startsWith('番外');
  }

  static ChapterOffset _copyOffset(
    ChapterOffset offset, {
    String? title,
    int? startByte,
    int? endByte,
    bool? isVolume,
    int? level,
    String? parentId,
    int? matchPriority,
    bool? fromExtraPattern,
  }) {
    return ChapterOffset(
      title: title ?? offset.title,
      startByte: startByte ?? offset.startByte,
      endByte: endByte ?? offset.endByte,
      isVolume: isVolume ?? offset.isVolume,
      level: level ?? offset.level,
      parentId: parentId ?? offset.parentId,
      matchPriority: matchPriority ?? offset.matchPriority,
      fromExtraPattern: fromExtraPattern ?? offset.fromExtraPattern,
    );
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
          final lineBytes = i > lineStart
              ? sampleBytes.sublist(lineStart, i)
              : <int>[];
          lineStart = i + 1;

          if (lineBytes.isNotEmpty) {
            final line = encoding.decode(lineBytes);
            final trimmed = line.trim();
            if (trimmed.isNotEmpty) {
              final isVol = _isVolumeTitle(trimmed);
              final matchedExtra =
                  !isVol && _matchesExtraPattern(trimmed, extraPatterns);
              final isCh =
                  !isVol &&
                  _isChapterTitle(trimmed, extraPatterns: extraPatterns);
              if (isVol || isCh) {
                final title = _extractTitle(trimmed);
                return ChapterOffset(
                  title: title,
                  startByte: lineStartByte,
                  endByte: fileSize,
                  isVolume: isVol,
                  level: isVol ? 0 : 1,
                  matchPriority: _matchPriority(
                    title,
                    isVolume: isVol,
                    matchedExtraPattern: matchedExtra,
                  ),
                  fromExtraPattern: matchedExtra,
                );
              }
            }
          }
        }
      }

      if (lineStart < sampleBytes.length) {
        final lineBytes = sampleBytes.sublist(lineStart);
        if (lineBytes.isNotEmpty) {
          final line = encoding.decode(lineBytes);
          final trimmed = line.trim();
          if (trimmed.isNotEmpty) {
            final isVol = _isVolumeTitle(trimmed);
            final matchedExtra =
                !isVol && _matchesExtraPattern(trimmed, extraPatterns);
            final isCh =
                !isVol &&
                _isChapterTitle(trimmed, extraPatterns: extraPatterns);
            if (isVol || isCh) {
              final title = _extractTitle(trimmed);
              return ChapterOffset(
                title: title,
                startByte: lineStart,
                endByte: fileSize,
                isVolume: isVol,
                level: isVol ? 0 : 1,
                matchPriority: _matchPriority(
                  title,
                  isVolume: isVol,
                  matchedExtraPattern: matchedExtra,
                ),
                fromExtraPattern: matchedExtra,
              );
            }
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
      if (encoding == null) {
        final sampleSize = min(4096, fileSize);
        final sampleBytes = await raf.read(sampleSize);
        encoding = detectEncoding(sampleBytes);
      }
      await raf.setPosition(0);

      const bufferSize = 65536;
      var offsets = <ChapterOffset>[];
      var filePosition = 0;
      var lineStartByte = 0;
      var remainderBytes = <int>[];
      String? currentVolumeUrl;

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
            final lineBytes = i > lineDataStart
                ? combined.sublist(lineDataStart, i)
                : <int>[];
            final lineAbsoluteStart = lineStartByte;
            lineStartByte += lineBytes.length + 1;
            lineDataStart = i + 1;

            if (lineBytes.isNotEmpty) {
              final line = encoding.decode(lineBytes);
              final trimmed = line.trim();

              if (trimmed.isEmpty) continue;

              final isVolume = _isVolumeTitle(trimmed);
              final matchedExtra =
                  !isVolume && _matchesExtraPattern(trimmed, extraPatterns);
              final isChapter =
                  !isVolume &&
                  _isChapterTitle(trimmed, extraPatterns: extraPatterns);

              // 调试日志：显示包含"第"和"章"的行的匹配结果
              if (trimmed.contains('第') &&
                  (trimmed.contains('章') || trimmed.contains('卷'))) {
                LogHelper.debug(
                  '[TxtParser] 匹配详情: "$trimmed" -> isVolume=$isVolume, isChapter=$isChapter',
                );
              }

              if (isVolume || isChapter) {
                if (offsets.isNotEmpty) {
                  final last = offsets.last;
                  offsets[offsets.length - 1] = _copyOffset(
                    last,
                    endByte: lineAbsoluteStart,
                  );
                }
                final url = '${file.path}#$lineAbsoluteStart';
                final displayTitle = _extractTitle(trimmed);
                offsets.add(
                  ChapterOffset(
                    title: displayTitle,
                    startByte: lineAbsoluteStart,
                    endByte: fileSize,
                    isVolume: isVolume,
                    level: isVolume ? 0 : 1,
                    parentId: isVolume ? null : currentVolumeUrl,
                    matchPriority: _matchPriority(
                      displayTitle,
                      isVolume: isVolume,
                      matchedExtraPattern: matchedExtra,
                    ),
                    fromExtraPattern: matchedExtra,
                  ),
                );
                // 调试日志：显示添加的条目
                LogHelper.debug(
                  '[TxtParser] 添加条目: "$displayTitle" (isVolume=$isVolume, startByte=$lineAbsoluteStart)',
                );
                if (isVolume) {
                  currentVolumeUrl = url;
                }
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
        if (trimmed.isNotEmpty) {
          final isVolume = _isVolumeTitle(trimmed);
          final matchedExtra =
              !isVolume && _matchesExtraPattern(trimmed, extraPatterns);
          final isChapter =
              !isVolume &&
              _isChapterTitle(trimmed, extraPatterns: extraPatterns);
          if (isVolume || isChapter) {
            if (offsets.isNotEmpty) {
              final last = offsets.last;
              offsets[offsets.length - 1] = _copyOffset(
                last,
                endByte: lineStartByte,
              );
            }
            final displayTitle = _extractTitle(trimmed);
            offsets.add(
              ChapterOffset(
                title: displayTitle,
                startByte: lineStartByte,
                endByte: fileSize,
                isVolume: isVolume,
                level: isVolume ? 0 : 1,
                parentId: isVolume ? null : currentVolumeUrl,
                matchPriority: _matchPriority(
                  displayTitle,
                  isVolume: isVolume,
                  matchedExtraPattern: matchedExtra,
                ),
                fromExtraPattern: matchedExtra,
              ),
            );
          }
        }
      }

      // 合并过近的相邻章节（< 300 字节），消除保底规则的假阳性匹配
      // 但不要合并卷标题和用户自定义规则命中的标题。
      if (offsets.length > 1) {
        const minGap = 300;
        final merged = <ChapterOffset>[];
        for (final offset in offsets) {
          if (merged.isEmpty) {
            merged.add(offset);
          } else {
            final last = merged.last;
            final gap = offset.startByte - last.startByte;
            // 如果上一个条目是卷标题，不要合并（卷标题后的第一章是独立章节）
            final shouldMerge =
                gap < minGap &&
                !last.isVolume &&
                !offset.isVolume &&
                !last.fromExtraPattern &&
                !offset.fromExtraPattern &&
                !_isProtectedShortTitle(last.title) &&
                !_isProtectedShortTitle(offset.title);
            if (shouldMerge) {
              final preferCurrent = offset.matchPriority >= last.matchPriority;
              LogHelper.debug(
                '[TxtParser] 合并近距章节: "${last.title}" + "${offset.title}" '
                '(gap=$gap, keep=${preferCurrent ? offset.title : last.title})',
              );
              if (preferCurrent) {
                if (merged.length > 1) {
                  final previous = merged[merged.length - 2];
                  merged[merged.length - 2] = _copyOffset(
                    previous,
                    endByte: offset.startByte,
                  );
                }
                merged[merged.length - 1] = offset;
              } else {
                // 假章节：把它的内容合并到上一章（保留上一章的层级信息）
                merged[merged.length - 1] = _copyOffset(
                  last,
                  endByte: offset.endByte,
                );
              }
            } else {
              // 真章节：闭合上一章的 endByte，添加新章节
              merged[merged.length - 1] = _copyOffset(
                last,
                endByte: offset.startByte,
              );
              merged.add(offset);
            }
          }
        }
        // 确保最后一章的 endByte 为 fileSize
        final lastMerged = merged.last;
        merged[merged.length - 1] = _copyOffset(lastMerged, endByte: fileSize);
        offsets = merged;
      }

      if (offsets.isNotEmpty) {
        final last = offsets.last;
        offsets[offsets.length - 1] = _copyOffset(last, endByte: fileSize);
        // 调试日志：显示解析结果摘要
        final volumeCount = offsets.where((o) => o.isVolume).length;
        final chapterCount = offsets.where((o) => !o.isVolume).length;
        LogHelper.debug(
          '[TxtParser] fullScanChapters 返回: ${offsets.length} 章 (卷=$volumeCount, 章=$chapterCount)',
        );
        if (offsets.length > 5) {
          LogHelper.debug(
            '[TxtParser] 前3章: ${offsets.take(3).map((o) => '${o.title}${o.isVolume ? "(卷)" : ""}').toList()}',
          );
          LogHelper.debug(
            '[TxtParser] 后3章: ${offsets.skip(offsets.length - 3).map((o) => '${o.title}${o.isVolume ? "(卷)" : ""}').toList()}',
          );
        }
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
      chapters.add(
        ChapterOffset(
          title: '第 ${i + 1} 章',
          startByte: i * bytesPerChapter,
          endByte: (i + 1) < chapterCount
              ? (i + 1) * bytesPerChapter
              : fileSize,
        ),
      );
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
    LogHelper.debug('[TxtParser] 开始解析: ${file.path}');

    final offsets = await fullScanChapters(file.path);
    LogHelper.debug('[TxtParser] 扫描到 ${offsets.length} 个章节');

    final header = await _readFileHeader(file, 1024);
    final bookName = _extractBookName(file, header);
    final author = _extractAuthor(header);

    final chapters = <LocalChapter>[];
    for (var i = 0; i < offsets.length; i++) {
      final offset = offsets[i];
      chapters.add(
        LocalChapter(
          title: offset.title,
          startIndex: offset.startByte,
          endIndex: offset.endByte,
        ),
      );
    }

    final book = Book(
      bookUrl: '${AppConstants.localScheme}${file.path}',
      origin: AppConstants.localOrigin,
      originName: '本地书籍',
      name: bookName,
      author: author,
    );

    await _copyToCache(file, book.bookUrl);

    return LocalBookResult(book: book, chapters: chapters, fullContent: '');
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
    } catch (e) {
      LogHelper.warning('[TxtParser] 复制文件到缓存失败', error: e);
    }
  }
}
