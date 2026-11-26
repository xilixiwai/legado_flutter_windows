import 'dart:io';
import 'dart:convert';
import 'dart:math';
import 'package:path/path.dart' as p;
import 'package:charset/charset.dart';
import '../../config/app_constants.dart';
import '../../data/entities/book.dart';
import '../../utils/logger.dart';
import '../../utils/path_utils.dart';
import '../../utils/gb18030_decoder.dart';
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

  /// true 表示该条目来自等长兜底切分（规则未命中任何章节行），
  /// 不是正则识别结果。持久化到 chapters.is_fallback，重开后仍可辨识。
  final bool isFallback;

  const ChapterOffset({
    required this.title,
    required this.startByte,
    required this.endByte,
    this.isVolume = false,
    this.level = 1,
    this.parentId,
    this.matchPriority = 0,
    this.fromExtraPattern = false,
    this.isFallback = false,
  });

  int get length => endByte - startByte;
}

/// 一条编译成功的用户目录规则。
///
/// 编译一次、整个扫描过程复用——旧实现在每一行上对每条规则重新
/// `RegExp(patternStr)`，几十万行的书会重复构造几十万次。
class CompiledTocPattern {
  final String source;
  final RegExp regex;

  const CompiledTocPattern(this.source, this.regex);
}

enum TextEncodingType { utf8, utf16le, utf16be, gbk, gb18030, latin1 }

/// 解码 UTF-16 字节。移除头部 BOM（如存在）；增补平面字符按代理对
/// 配对还原，孤立代理码元丢弃（防止产生无效 UTF-16 字符串）。
/// 供 [TextEncodingDecode.decode] 与编码检测共用。
String decodeUtf16Bytes(List<int> bytes, bool littleEndian) {
  // 移除 BOM（如果存在）
  int start = 0;
  if (bytes.length >= 2) {
    if (littleEndian && bytes[0] == 0xFF && bytes[1] == 0xFE) {
      start = 2; // UTF-16 LE BOM
    } else if (!littleEndian && bytes[0] == 0xFE && bytes[1] == 0xFF) {
      start = 2; // UTF-16 BE BOM
    }
  }

  final buffer = StringBuffer();
  for (int i = start; i + 1 < bytes.length; i += 2) {
    final codeUnit = littleEndian
        ? (bytes[i] | (bytes[i + 1] << 8))
        : ((bytes[i] << 8) | bytes[i + 1]);
    // 高代理：尝试与下一个码元配对还原增补平面字符。
    if (codeUnit >= 0xD800 && codeUnit <= 0xDBFF && i + 3 < bytes.length) {
      final nextUnit = littleEndian
          ? (bytes[i + 2] | (bytes[i + 3] << 8))
          : ((bytes[i + 2] << 8) | bytes[i + 3]);
      if (nextUnit >= 0xDC00 && nextUnit <= 0xDFFF) {
        buffer.writeCharCode(
          0x10000 + ((codeUnit - 0xD800) << 10) + (nextUnit - 0xDC00),
        );
        i += 2;
        continue;
      }
    }
    // 孤立代理码位（0xD800-0xDFFF）无法映射为合法字符，丢弃。
    if (codeUnit >= 0xD800 && codeUnit <= 0xDFFF) continue;
    buffer.writeCharCode(codeUnit);
  }

  return buffer.toString();
}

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
          return decodeUtf16Bytes(bytes, true);
        case TextEncodingType.utf16be:
          return decodeUtf16Bytes(bytes, false);
        case TextEncodingType.gbk:
          return GbkCodec(allowMalformed: true).decode(bytes);
        case TextEncodingType.gb18030:
          return const Gb18030Decoder(allowMalformed: true).convert(bytes);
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
}

class TxtParser extends BookFileParser {
  @override
  List<String> get supportedExtensions => ['.txt'];

  static final _chapterPatterns = [
    // === 基础规则 ===
    // 序号限长、排除"章/卷"后黏连动词字（"第三章的比试…"是正文句）、
    // 排除省略号结尾、尾锚限长。防误报约束由规则文本自身承担，
    // 识别路径不再有独立的标点/关键词/长度过滤。
    RegExp(
      r'^第[零一二三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟０-９\d]{1,8}[章节回卷集部篇](?![的着了是在地和与把就又])[^…]{0,30}$',
      multiLine: true,
    ),
    RegExp(r'^Chapter\s+\d+', multiLine: true, caseSensitive: false),
    RegExp(r'^\d{1,5}[\.、]\s*[^…\d][^…]{0,24}$', multiLine: true),
    // 书名号壳：【】整行，或【卷名】后紧跟章节序号词（正文引用【xx】后
    // 跟普通句子的情况不命中）
    RegExp(
      r'^【.+?】$|^【.+?】[ 　]{0,4}第\s{0,4}[\d０-９〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}[章节回卷集部篇话].{0,28}$',
      multiLine: true,
    ),
    RegExp(
      r'^卷[零一二三四五六七八九十百千万０-９\d]+(?![的着了是在地和与把就又])[^…]{0,25}$',
      multiLine: true,
    ),
    RegExp(r'^序章|^序言|^前言|^引子|^楔子|^尾声|^后记|^番外', multiLine: true),
    // === 目录风格 ===
    RegExp(
      r'^[　\s]{0,4}(?:序章|楔子|正文(?=\s|$|[：:（(【\[]—\-·])|终章|后记|尾声|番外|第\s{0,4}[\d０-９〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节(?!课)|卷|集(?![合和])|部(?![分赛游])|篇(?!张))).{0,30}$',
      multiLine: true,
    ),
    RegExp(
      r'^[　\s]{0,4}(?:(?:内容|文章)?简介|文案|前言|序章|楔子|正文(?=\s|$|[：:（(【\[]—\-·])|终章|后记|尾声|番外|第\s{0,4}[\d０-９〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节(?!课)|卷|集(?![合和])|部(?![分赛游])|回(?![合来事去])|场(?![和合比电是])|篇(?!张))).{0,30}$',
      multiLine: true,
    ),
    RegExp(
      r'^[　\s]{0,4}(?:序章|楔子|正文(?=\s|$|[：:（(【\[]—\-·])|终章|后记|尾声|番外|第\s{0,4}[\d０-９〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节(?!课)|卷|集(?![合和])|部(?![分赛游])|回(?![合来事去])|场(?![和合比电是])|话|篇(?!张))).{0,30}$',
      multiLine: true,
    ),
    // === 数字分隔符 ===
    // 分隔符后不得紧跟数字/句读（"30，50"、"1，代表敌夏派。"是正文列举），
    // 正文句读不得出现在标题主体。
    RegExp(
      r'^[ 　\t]{0,4}\d{1,5}[:：,， 、_—\-](?![\d，。！？…])[^。，！？…]{1,27}$',
      multiLine: true,
    ),
    RegExp(
      r'^[ 　\t]{0,4}(?:序章|楔子|正文(?=\s|$|[：:（(【\[]—\-·])|终章|后记|尾声|番外|[零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8}章?)[ 、_—\-](?![\d，。！？…])[^。，！？…]{1,27}$',
      multiLine: true,
    ),
    RegExp(
      r'^[ 　\t]{0,4}(?:序章|楔子|正文(?=\s|$|[：:（(【\[]—\-·])|终章|后记|尾声|番外|[零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8}章?[ 、_—\-]|\d{1,5}章?[:：,.， 、_—\-])(?![\d，。！？…])[^。，！？…]{1,27}$',
      multiLine: true,
    ),
    // === 英文章节 ===
    RegExp(
      r'^[ 　\t]{0,4}(?:[Cc]hapter|[Ss]ection|[Pp]art|ＰＡＲＴ|[Nn][oO][.、]|[Ee]pisode)\s{0,4}\d{1,4}.{0,30}$',
      multiLine: true,
    ),
    // === 符号与特殊格式 ===
    RegExp(
      r'^[　\s]{0,4}[【〔〖「『〈［\[](?:第|[Cc]hapter)[\d０-９零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,10}[章节].{0,20}$',
      multiLine: true,
    ),
    RegExp(
      r'^[ \t　]{0,4}(?:(?:内容|文章)?简介|文案|前言|序章|楔子|正文(?=\s|$|[：:（(【\[]—\-·])|终章|后记|尾声|番外|[卷章][\d０-９零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8})(?![，。的])[ 　]{0,4}.{0,30}$',
      multiLine: true,
    ),
    RegExp(
      r'^[一-龥]{1,20}[ 　\t]{0,4}[(（][\d０-９〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]{1,8}[)）][ 　\t]{0,4}$',
      multiLine: true,
    ),
    RegExp(r'^={3,6}.{1,40}?={1,6}$', multiLine: true),
    RegExp(
      r'^[ 　\t]{0,4}(?:.{0,15}分[页节章段]阅读[-_ ]|第\s{0,4}[\d０-９零一二两三四五六七八九十百千万]{1,6}\s{0,4}[页节]).{0,30}$',
      multiLine: true,
    ),
    // === 通用规则（兜底） ===
    // 前缀最多 2 个且不能是汉字（"玄九、"不是章节）；"扉页/前言"类词后
    // 不得直接跟句读；"第N章"后不得黏连动词字。与 BookTocRuleDao
    // 内置种子里的「通用规则」文本保持一致。
    RegExp(
      r'^[^\u4e00-\u9fa5]{0,2}(?:(?:[引楔]子|[引序前]言|[序终]章|扉页|卷首语|后记|尾声|番外)(?![，。])|={2,4}|第\s{0,4}[\d０-９〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节(?!课)|卷|页[、 　]|集(?![合和])|部(?![分是门落])|篇(?!张))(?![的着了是在地和与把就又])).{0,38}$|^[^\u4e00-\u9fa5]{0,2}[\d０-９零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟a-z]{1,8}[、. 　][^…]{1,20}$',
      multiLine: true,
      caseSensitive: false,
    ),
  ];

  static TextEncodingType detectEncoding(List<int> sampleBytes) {
    // BOM 是最可靠的信号，优先尊重。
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

    // UTF-8 严格解码成功即可判定：GBK/GB18030 字节流几乎不可能构成大段
    // 合法 UTF-8；ASCII 是两者的公共子集，按哪种解码结果都相同。
    // 采样可能在多字节字符中间截断——先裁掉尾部残字节再试。
    if (_tryStrictUtf8(sampleBytes)) {
      return TextEncodingType.utf8;
    }

    // 0x00 字节在 UTF-8/GBK 文本中几乎不出现：优先按 UTF-16 试。
    if (sampleBytes.contains(0) && sampleBytes.length >= 2) {
      final leValid = _tryUtf16WithChinese(sampleBytes, true);
      final beValid = _tryUtf16WithChinese(sampleBytes, false);
      if (leValid && beValid) {
        // 字节交换后也可能碰巧含中文。只用完整、对齐的 LF 码元消歧；
        // CRLF 自带 LF，残尾/跨码元字节不能作证。双方都有或都没有
        // 换行时保留原回退，不按数量猜测（U+0A00 会产生反向证据）。
        var hasLeNewline = false;
        var hasBeNewline = false;
        for (var i = 0; i + 1 < sampleBytes.length; i += 2) {
          if (sampleBytes[i] == 0x0A && sampleBytes[i + 1] == 0) {
            hasLeNewline = true;
          }
          if (sampleBytes[i] == 0 && sampleBytes[i + 1] == 0x0A) {
            hasBeNewline = true;
          }
        }
        if (hasLeNewline != hasBeNewline) {
          return hasLeNewline
              ? TextEncodingType.utf16le
              : TextEncodingType.utf16be;
        }
      }
      if (leValid) {
        return TextEncodingType.utf16le;
      }
      if (beValid) {
        return TextEncodingType.utf16be;
      }
    }

    // 兼容GBK；合法四字节本身也是GB18030证据，不能只看基本区中文。
    if (_tryGb18030(sampleBytes)) {
      return TextEncodingType.gb18030;
    }

    // 无 BOM UTF-16：每个字符的高位字节落在 CJK 区间（LE 在奇位、BE 在偶
    // 位）。GBK 汉字次字节分布远散于 0x4E-0x9F，占比阈值可以区分两者。
    if (sampleBytes.length >= 4) {
      if (_utf16HighByteCjkRatio(sampleBytes, true) > 0.6 &&
          _tryUtf16WithChinese(sampleBytes, true)) {
        return TextEncodingType.utf16le;
      }
      if (_utf16HighByteCjkRatio(sampleBytes, false) > 0.6 &&
          _tryUtf16WithChinese(sampleBytes, false)) {
        return TextEncodingType.utf16be;
      }
    }

    return TextEncodingType.utf8;
  }

  /// 严格 UTF-8 解码能否成功；采样在多字节字符中间截断时依次裁掉
  /// 1-3 个尾部字节重试（截断残字节不是文件内容）。
  static bool _tryStrictUtf8(List<int> bytes) {
    for (var trim = 0; trim <= 3 && trim < bytes.length; trim++) {
      try {
        utf8.decode(
          trim == 0 ? bytes : bytes.sublist(0, bytes.length - trim),
          allowMalformed: false,
        );
        return true;
      } catch (_) {}
    }
    return false;
  }

  static bool _tryUtf16WithChinese(List<int> bytes, bool littleEndian) {
    try {
      final text = decodeUtf16Bytes(bytes, littleEndian);
      return _isValidChineseText(text);
    } catch (_) {
      return false;
    }
  }

  /// 严格检查完整序列，仅允许采样末尾的1-3个合法残字节被忽略。
  /// 普通GBK仍需中文证据；四字节允许纯增补字符或BMP扩展字符文本。
  static bool _tryGb18030(List<int> bytes) {
    try {
      final text = const Gb18030Decoder(
        ignoreIncompleteTail: true,
      ).convert(bytes);
      if (_isValidChineseText(text)) return true;
      // 上一步已校验完整序列；按字符前进，避免把GBK尾字节误当首字节。
      for (var i = 0; i + 1 < bytes.length; i++) {
        if (bytes[i] >= 0x81 && bytes[i] <= 0xfe) {
          if (i + 3 < bytes.length &&
              bytes[i + 1] >= 0x30 &&
              bytes[i + 1] <= 0x39) {
            return true;
          }
          i++;
        }
      }
      return false;
    } on FormatException {
      return false;
    }
  }

  /// UTF-16 字符高位字节（LE=奇位、BE=偶位）落在 CJK 区间 [0x4E,0x9F]
  /// 的占比。用于区分无 BOM 的 UTF-16 中文与 GBK。
  static double _utf16HighByteCjkRatio(List<int> bytes, bool littleEndian) {
    var total = 0;
    var hits = 0;
    for (var i = littleEndian ? 1 : 0; i < bytes.length; i += 2) {
      total++;
      if (bytes[i] >= 0x4E && bytes[i] <= 0x9F) hits++;
    }
    return total == 0 ? 0 : hits / total;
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
    r'^(?:={2,6})?[　\s]*(?:第\s{0,4}[\d０-９〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节|回|卷|集|部|篇|话)|[Cc]hapter\s+\d+|【.+?】).{0,40}$',
  );

  /// 把用户目录规则字符串编译为可复用的 [CompiledTocPattern] 列表。
  ///
  /// Dart 的 RegExp 不支持 `(?i)` 式内联标志（构造时直接抛 FormatException），
  /// 而从原版 Legado 习惯迁移来的规则常带这些前缀（如内置"通用规则"的
  /// `(?im)`）。这里把**开头的** `(?imsu)` 组剥出来映射成构造参数：
  /// i→caseSensitive:false、m→multiLine:true、s→dotAll:true、u→unicode:true。
  ///
  /// 带负向关闭（如 `(?i-i)`）或出现在模式中部的内联标志无法安全转换，
  /// 按编译失败处理：逐条记日志告警并跳过，**绝不静默**；失败清单随
  /// 返回值带回，供调用方向上报告。默认 `multiLine: true` 与逐行匹配的
  /// 既有语义一致。
  static (List<CompiledTocPattern>, List<String>) compileTocPatterns(
    List<String> patterns,
  ) {
    final ok = <CompiledTocPattern>[];
    final failed = <String>[];
    for (final raw in patterns) {
      var body = raw;
      var caseSensitive = true;
      var dotAll = false;
      var unicode = false;
      // 逐行匹配的既有语义：旧实现对每条用户规则都以 multiLine: true 构造。
      var multiLine = true;
      final inline = RegExp(r'^\(\?([a-zA-Z]+)\)').firstMatch(raw);
      if (inline != null) {
        const knownFlags = {'i', 'm', 's', 'u'};
        final flags = inline.group(1)!.split('');
        // 含未知标志（如 (?L)）时不猜测语义：保留原样交给构造器，
        // Dart 不支持就会编译失败并走告警路径，而不是丢标志静默偏移。
        if (flags.every(knownFlags.contains)) {
          for (final ch in flags) {
            switch (ch) {
              case 'i':
                caseSensitive = false;
              case 'm':
                multiLine = true;
              case 's':
                dotAll = true;
              case 'u':
                unicode = true;
            }
          }
          body = raw.substring(inline.end);
        }
      }
      try {
        ok.add(
          CompiledTocPattern(
            raw,
            RegExp(
              body,
              multiLine: multiLine,
              caseSensitive: caseSensitive,
              dotAll: dotAll,
              unicode: unicode,
            ),
          ),
        );
      } catch (e) {
        failed.add(raw);
        LogHelper.warning(
          '[TxtParser] 目录规则无法编译，已跳过（规则会失效，请检查写法）: '
          '"${raw.length > 80 ? '${raw.substring(0, 80)}…' : raw}"',
          error: e,
        );
      }
    }
    return (ok, failed);
  }

  static bool _matchesExtraPattern(
    String line,
    List<CompiledTocPattern> compiledRules,
  ) {
    for (final rule in compiledRules) {
      if (rule.regex.hasMatch(line)) return true;
    }
    return false;
  }

  /// 章节标题判定（正则优先）。
  ///
  /// 职责边界：识别层只服从规则。用户正则命中即接受，**不经过任何
  /// 标题语义过滤**——标点、长度、关键词、省略号都不构成对用户正则
  /// 结果的否决；防误报约束由规则文本自身承担（尾锚、黏连排除等）。
  /// 规则过宽导致正文混入时应修正规则本身，而不是在这里加隐藏过滤。
  static bool _isChapterTitle(
    String line, {
    List<CompiledTocPattern> extraPatterns = const [],
  }) {
    final normalized = line.trim();
    if (normalized.isEmpty) return false;

    // 用户规则命中即接受
    if (extraPatterns.isNotEmpty) {
      if (_matchesExtraPattern(normalized, extraPatterns)) return true;
      // 用户规则未命中时，用基础内置规则兜底（确保基本格式能被识别）；
      // 兜底规则属于内置识别器，防误报约束由其正则文本承担。
      return _basicChapterPatterns.any((p) => p.hasMatch(normalized));
    }

    // 没有用户规则时，使用完整内置规则
    return _chapterPatterns.any((p) => p.hasMatch(normalized));
  }

  /// 基础章节规则（用户规则未匹配时的兜底，确保基本格式能被识别）。
  /// 防误报约束由正则文本自身承担：序号限长、"章/卷"后黏连动词字排除、
  /// 省略号结尾排除、尾锚限长、分隔符后排除数字列举与句读。
  static final _basicChapterPatterns = [
    RegExp(
      r'^第[零一二三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟０-９\d]{1,8}[章节回卷集部篇](?![的着了是在地和与把就又])[^…]{0,30}$',
    ), // 第X章、第X卷
    RegExp(r'^Chapter\s+\d+', caseSensitive: false), // Chapter X
    RegExp(r'^\d{1,5}[\.、]\s*[^…\d][^…]{0,24}$'), // 数字序号
    RegExp(r'^【.+?】$'), // 书名号标题
    RegExp(r'^卷[零一二三四五六七八九十百千万０-９\d]+(?![的着了是在地和与把就又])[^…]{0,25}$'), // 卷X
    RegExp(r'^序章|^序言|^前言|^引子|^楔子|^尾声|^后记|^番外'), // 特殊章节
    RegExp(r'^={3,6}.{1,40}?={1,6}$'), // 等号包裹标题（===第X章===）
  ];

  static final _volumePatterns = [
    RegExp(r'^第[零一二三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟０-９\d]+卷'),
    RegExp(r'^卷[零一二三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟０-９\d]+'),
    RegExp(r'^[　\s]{0,4}第\s{0,4}[\d０-９〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}卷'),
    RegExp(r'^[　\s]{0,4}卷\s{0,4}[\d０-９〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+'),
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
    bool? isFallback,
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
      isFallback: isFallback ?? offset.isFallback,
    );
  }

  /// 快速扫描：只读前 [scanBytes] 字节，找首个标题或其前面的正文。
  /// [extraPatterns] 是用户自定义的正则规则，优先级低于内置规则
  static Future<ChapterOffset?> quickScanFirstChapter(
    String filePath, {
    int scanBytes = 2000,
    List<String> extraPatterns = const [],
  }) async {
    final file = File(filePath);
    if (!await file.exists()) return null;

    // 规则编译一次供全部行复用；无法编译的规则在 compileTocPatterns
    // 里告警并跳过，不会静默失效。
    final (compiledRules, _) = compileTocPatterns(extraPatterns);

    final fileSize = await file.length();
    final raf = await file.open(mode: FileMode.read);
    try {
      final readSize = min(scanBytes, fileSize);
      await raf.setPosition(0);
      final sampleBytes = await raf.read(readSize);
      final encoding = detectEncoding(sampleBytes);

      // 生成 (行文本, 行起始字节) 序列。UTF-16 必须按字符串切行——
      // 字节级找 0x0A 会在码元中间错位（与 _fullScanUtf16Lines 同因）。
      final isUtf16 =
          encoding == TextEncodingType.utf16le ||
          encoding == TextEncodingType.utf16be;
      final entries = <(String, int)>[];
      if (isUtf16) {
        var offset = 0;
        var bomBytes = 0;
        if (sampleBytes.length >= 2 &&
            ((encoding == TextEncodingType.utf16le &&
                    sampleBytes[0] == 0xFF &&
                    sampleBytes[1] == 0xFE) ||
                (encoding == TextEncodingType.utf16be &&
                    sampleBytes[0] == 0xFE &&
                    sampleBytes[1] == 0xFF))) {
          bomBytes = 2;
        }
        for (final line in encoding.decode(sampleBytes).split('\n')) {
          entries.add((line, offset));
          offset += line.length * 2 + 2 + bomBytes;
          bomBytes = 0;
        }
      } else {
        var lineStart = 0;
        for (var i = 0; i < sampleBytes.length; i++) {
          if (sampleBytes[i] == 0x0A) {
            final lineBytes = i > lineStart
                ? sampleBytes.sublist(lineStart, i)
                : <int>[];
            final lineStartByte = lineStart;
            lineStart = i + 1;
            if (lineBytes.isNotEmpty) {
              entries.add((encoding.decode(lineBytes), lineStartByte));
            }
          }
        }
        if (lineStart < sampleBytes.length) {
          entries.add((
            encoding.decode(sampleBytes.sublist(lineStart)),
            lineStart,
          ));
        }
      }

      var hasLeadingText = false;
      for (final (line, lineStartByte) in entries) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) continue;
        final isVol = _isVolumeTitle(trimmed);
        final matchedExtra =
            !isVol && _matchesExtraPattern(trimmed, compiledRules);
        final isCh =
            !isVol && _isChapterTitle(trimmed, extraPatterns: compiledRules);
        if (isVol || isCh) {
          if (hasLeadingText) return _prefaceOffset(lineStartByte);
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
        hasLeadingText = true;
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
      // 规则编译一次供全部行复用；无法编译的规则在 compileTocPatterns
      // 里告警并跳过，不会静默失效。
      final (compiledRules, _) = compileTocPatterns(extraPatterns);

      if (encoding == null) {
        // 64KB 采样：GBK 等双字节编码的文件可能以较长的 ASCII 头开始
        //（书名、网站水印等），采样过短会让编码判定缺少证据。
        final sampleSize = min(65536, fileSize);
        final sampleBytes = await raf.read(sampleSize);
        encoding = detectEncoding(sampleBytes);
      }
      await raf.setPosition(0);

      final List<ChapterOffset> scanned;
      if (encoding == TextEncodingType.utf16le ||
          encoding == TextEncodingType.utf16be) {
        scanned = await _fullScanUtf16Lines(
          raf,
          filePath,
          fileSize,
          encoding,
          compiledRules,
        );
      } else {
        scanned = await _fullScanByteLines(
          raf,
          filePath,
          fileSize,
          encoding,
          compiledRules,
        );
      }
      return await _finalizeScan(filePath, fileSize, encoding, scanned);
    } finally {
      await raf.close();
    }
  }

  /// 单字节系编码（UTF-8/GBK/GB18030/Latin1）的流式扫描：
  /// 按字节找 0x0A 切行，行字节偏移直接可得。
  static Future<List<ChapterOffset>> _fullScanByteLines(
    RandomAccessFile raf,
    String filePath,
    int fileSize,
    TextEncodingType encoding,
    List<CompiledTocPattern> extraPatterns,
  ) async {
    var offsets = <ChapterOffset>[];
    var filePosition = 0;
    var lineStartByte = 0;
    var remainderBytes = <int>[];
    String? currentVolumeUrl;
    var hasLeadingText = false;

    while (filePosition < fileSize) {
      final readSize = min(65536, fileSize - filePosition);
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
            hasLeadingText = _consumeScannedLine(
              line: line,
              lineStartByte: lineAbsoluteStart,
              filePath: filePath,
              fileSize: fileSize,
              extraPatterns: extraPatterns,
              offsets: offsets,
              currentVolumeUrlRef: (url) => currentVolumeUrl = url,
              currentVolumeUrl: currentVolumeUrl,
              hasLeadingText: hasLeadingText,
            );
          }
        }
      }

      if (lineDataStart < combined.length) {
        remainderBytes = combined.sublist(lineDataStart);
      }
    }

    if (remainderBytes.isNotEmpty) {
      final line = encoding.decode(remainderBytes);
      hasLeadingText = _consumeScannedLine(
        line: line,
        lineStartByte: lineStartByte,
        filePath: filePath,
        fileSize: fileSize,
        extraPatterns: extraPatterns,
        offsets: offsets,
        currentVolumeUrlRef: (url) => currentVolumeUrl = url,
        currentVolumeUrl: currentVolumeUrl,
        hasLeadingText: hasLeadingText,
      );
    }

    return offsets;
  }

  /// UTF-16 系编码的流式扫描：按原始双字节换行切行，再解码完整行。
  ///
  /// 不能沿用字节路径：UTF-16 的换行是 2 字节（LE 为 0A 00），按单字节找
  /// 0x0A 会让后续行从半个码元开始，奇偶错位后全部解码成乱码，导致整本
  /// 书只剩首章。未完成行保留原字节，避免代理对被读取边界拆开后丢弃；
  /// 坐标按实际消耗的字节推进，不依赖可能剥掉 BOM/孤立代理的解码长度。
  static Future<List<ChapterOffset>> _fullScanUtf16Lines(
    RandomAccessFile raf,
    String filePath,
    int fileSize,
    TextEncodingType encoding,
    List<CompiledTocPattern> extraPatterns,
  ) async {
    var offsets = <ChapterOffset>[];
    var filePosition = 0;
    var lineStartByte = 0;
    var remainderBytes = <int>[];
    String? currentVolumeUrl;
    var hasLeadingText = false;
    final littleEndian = encoding == TextEncodingType.utf16le;

    while (filePosition < fileSize) {
      final readSize = min(65536, fileSize - filePosition);
      final buffer = await raf.read(readSize);
      if (buffer.isEmpty) break;
      filePosition += buffer.length;

      final combined = remainderBytes.isEmpty
          ? buffer
          : [...remainderBytes, ...buffer];
      var lineDataStart = 0;
      for (var i = 0; i + 1 < combined.length; i += 2) {
        final isNewline = littleEndian
            ? combined[i] == 0x0A && combined[i + 1] == 0
            : combined[i] == 0 && combined[i + 1] == 0x0A;
        if (!isNewline) continue;
        hasLeadingText = _consumeScannedLine(
          line: encoding.decode(combined.sublist(lineDataStart, i)),
          lineStartByte: lineStartByte,
          filePath: filePath,
          fileSize: fileSize,
          extraPatterns: extraPatterns,
          offsets: offsets,
          currentVolumeUrlRef: (url) => currentVolumeUrl = url,
          currentVolumeUrl: currentVolumeUrl,
          hasLeadingText: hasLeadingText,
        );
        lineStartByte += i + 2 - lineDataStart;
        lineDataStart = i + 2;
      }
      remainderBytes = combined.sublist(lineDataStart);
    }

    if (remainderBytes.isNotEmpty) {
      hasLeadingText = _consumeScannedLine(
        line: encoding.decode(remainderBytes),
        lineStartByte: lineStartByte,
        filePath: filePath,
        fileSize: fileSize,
        extraPatterns: extraPatterns,
        offsets: offsets,
        currentVolumeUrlRef: (url) => currentVolumeUrl = url,
        currentVolumeUrl: currentVolumeUrl,
        hasLeadingText: hasLeadingText,
      );
    }

    return offsets;
  }

  // 前言独立为可读章节，不能并入可能被导航/搜索跳过的首个卷标题。
  static ChapterOffset _prefaceOffset(int endByte) =>
      ChapterOffset(title: '前言', startByte: 0, endByte: endByte);

  /// 扫描循环共用的行处理，返回首个标题前是否存在非空正文。
  /// 没有匹配标题时不添加条目，继续使用既有等长兜底。
  static bool _consumeScannedLine({
    required String line,
    required int lineStartByte,
    required String filePath,
    required int fileSize,
    required List<CompiledTocPattern> extraPatterns,
    required List<ChapterOffset> offsets,
    required void Function(String url) currentVolumeUrlRef,
    required String? currentVolumeUrl,
    required bool hasLeadingText,
  }) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return hasLeadingText;

    final isVolume = _isVolumeTitle(trimmed);
    final matchedExtra =
        !isVolume && _matchesExtraPattern(trimmed, extraPatterns);
    final isChapter =
        !isVolume && _isChapterTitle(trimmed, extraPatterns: extraPatterns);

    if (trimmed.contains('第') &&
        (trimmed.contains('章') || trimmed.contains('卷'))) {
      LogHelper.debug(
        '[TxtParser] 匹配详情: "$trimmed" -> isVolume=$isVolume, isChapter=$isChapter',
      );
    }

    if (isVolume || isChapter) {
      if (offsets.isEmpty && hasLeadingText) {
        offsets.add(_prefaceOffset(lineStartByte));
      }
      if (offsets.isNotEmpty) {
        final last = offsets.last;
        offsets[offsets.length - 1] = _copyOffset(last, endByte: lineStartByte);
      }
      final url = '$filePath#$lineStartByte';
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
      LogHelper.debug(
        '[TxtParser] 添加条目: "$displayTitle" (isVolume=$isVolume, startByte=$lineStartByte)',
      );
      if (isVolume) {
        currentVolumeUrlRef(url);
      }
    }
    return hasLeadingText || offsets.isEmpty;
  }

  /// 扫描收尾：近距合并 → 巨型章节拆分 → 兜底切分 → 摘要日志。
  static Future<List<ChapterOffset>> _finalizeScan(
    String filePath,
    int fileSize,
    TextEncodingType encoding,
    List<ChapterOffset> offsets,
  ) async {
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
      offsets = await splitOversizeChapters(filePath, offsets, encoding);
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

    // 等长兜底：规则未命中任何章节行。这不是识别成功——条目带
    // isFallback 标记持久化，日志明确说明，避免伪装成正则识别结果。
    LogHelper.warning('[TxtParser] 章节规则未命中任何行，按等长切分临时目录（fileSize=$fileSize）');
    return splitByFixedLengthForFile(filePath, encoding);
  }

  /// Turn size estimates into actual character boundaries. Shared by the
  /// initial worker and full scan; existing saved chapter offsets are not migrated.
  static Future<List<ChapterOffset>> splitByFixedLengthForFile(
    String filePath,
    TextEncodingType encoding,
  ) async {
    final offsets = splitByFixedLength(await File(filePath).length());
    if (offsets.length < 2) return offsets;
    final ends = await _alignByteBoundaries(
      filePath,
      offsets.take(offsets.length - 1).map((o) => o.endByte).toList(),
      encoding,
    );
    return [
      for (var i = 0; i < offsets.length; i++)
        _copyOffset(
          offsets[i],
          startByte: i == 0 ? 0 : ends[i - 1],
          endByte: i < ends.length ? ends[i] : offsets.last.endByte,
        ),
    ];
  }

  /// Scan from a known boundary, at most once per byte. GBK trail bytes may
  /// look like lead bytes, so guessing from a small backwards window is unsafe.
  static Future<List<int>> _alignByteBoundaries(
    String filePath,
    List<int> targets,
    TextEncodingType encoding, {
    int startByte = 0,
  }) async {
    final raf = await File(filePath).open();
    try {
      final size = await raf.length();
      var position = startByte;
      final result = <int>[];
      for (final target in targets) {
        while (position < target) {
          await raf.setPosition(position);
          // Three lookahead bytes keep a four-byte scalar intact at a chunk edge.
          final bytes = await raf.read(min(65536 + 4, size - position));
          if (bytes.isEmpty) break;
          var i = 0;
          while (i < bytes.length &&
              position + i < target &&
              (i < bytes.length - 3 || position + bytes.length == size)) {
            int at(int n) => i + n < bytes.length ? bytes[i + n] : -1;
            var length = 1;
            final first = at(0);
            switch (encoding) {
              case TextEncodingType.utf8:
                final n = first >= 0xc2 && first <= 0xdf
                    ? 2
                    : first >= 0xe0 && first <= 0xef
                    ? 3
                    : first >= 0xf0 && first <= 0xf4
                    ? 4
                    : 1;
                var valid = true;
                for (var k = 1; k < n; k++) {
                  if (at(k) < 0x80 || at(k) > 0xbf) valid = false;
                }
                if (valid) length = n;
              case TextEncodingType.utf16le:
              case TextEncodingType.utf16be:
                int unit(int n) => encoding == TextEncodingType.utf16le
                    ? at(n) | (at(n + 1) << 8)
                    : (at(n) << 8) | at(n + 1);
                length = at(1) < 0 ? 1 : 2;
                if (at(3) >= 0 &&
                    unit(0) >= 0xd800 &&
                    unit(0) <= 0xdbff &&
                    unit(2) >= 0xdc00 &&
                    unit(2) <= 0xdfff) {
                  length = 4;
                }
              case TextEncodingType.gbk:
              case TextEncodingType.gb18030:
                if (first >= 0x81 && first <= 0xfe) {
                  if (encoding == TextEncodingType.gb18030 &&
                      at(1) >= 0x30 &&
                      at(1) <= 0x39 &&
                      at(2) >= 0x81 &&
                      at(2) <= 0xfe &&
                      at(3) >= 0x30 &&
                      at(3) <= 0x39) {
                    length = 4;
                  } else if (at(1) >= 0x40 && at(1) <= 0xfe && at(1) != 0x7f) {
                    length = 2;
                  }
                }
              case TextEncodingType.latin1:
                break;
            }
            i += length;
          }
          position += i;
        }
        result.add(position.clamp(0, size));
      }
      return result;
    } finally {
      await raf.close();
    }
  }

  /// 等长兜底切分：正常章节识别失败时提供临时阅读能力。
  /// 产物条目 [ChapterOffset.isFallback] 为 true，不冒充识别结果。
  static List<ChapterOffset> splitByFixedLength(
    int fileSize, {
    bool isFallback = true,
  }) {
    if (fileSize == 0) {
      return [ChapterOffset(title: '全文', startByte: 0, endByte: 0)];
    }
    const int charsPerChapter = 5000;
    final estimatedChars = fileSize ~/ 3;
    final chapterCount = max(1, (estimatedChars / charsPerChapter).ceil());

    if (chapterCount <= 1) {
      return [
        ChapterOffset(
          title: '全文',
          startByte: 0,
          endByte: fileSize,
          isFallback: isFallback,
        ),
      ];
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
          isFallback: isFallback,
        ),
      );
    }

    return chapters;
  }

  /// 单个章节的最大字节数。超过时拆成虚拟分段。
  ///
  /// 巨型章节（编码/规则与文本不匹配时整本书并入一章）会在主 isolate
  /// 上做秒级分页冻结界面；按行界拆分后，单章的分页耗时被限制在亚秒级
  ///（实测分页速率约 117 万字/秒，1.5MB ≈ 50 万字 ≈ 0.45 秒）。
  static const int maxChapterBytes = 1500000;

  /// 非卷章节超过 [maxChapterBytes] 时按最近的换行位置拆成虚拟分段，
  /// 标题加「（续n）」。卷标题不拆（保持层级结构）。
  ///
  /// 结构整理层职责：只处理**已识别**的异常大章节的边界，不参与
  /// 判断标题是否有效。quickInit 与 fullScan 共用本方法，保证
  /// 首开与重扫的结构整理结果一致。
  static Future<List<ChapterOffset>> splitOversizeChapters(
    String filePath,
    List<ChapterOffset> offsets,
    TextEncodingType encoding,
  ) async {
    final hasOversize = offsets.any(
      (o) => !o.isVolume && o.length > maxChapterBytes,
    );
    if (!hasOversize) return offsets;

    final result = <ChapterOffset>[];
    for (final offset in offsets) {
      if (offset.isVolume || offset.length <= maxChapterBytes) {
        result.add(offset);
        continue;
      }
      final boundaries = await _findSplitPoints(filePath, offset, encoding);
      var partStart = offset.startByte;
      for (var i = 0; i < boundaries.length; i++) {
        result.add(
          _copyOffset(
            offset,
            title: i == 0 ? offset.title : '${offset.title}（续${i + 1}）',
            startByte: partStart,
            endByte: boundaries[i],
          ),
        );
        partStart = boundaries[i];
      }
      result.add(
        _copyOffset(
          offset,
          title: '${offset.title}（续${boundaries.length + 1}）',
          startByte: partStart,
          endByte: offset.endByte,
        ),
      );
    }
    return result;
  }

  /// 在章节内按 [maxChapterBytes] 步长找拆分点（换行后的下一行起点）。
  static Future<List<int>> _findSplitPoints(
    String filePath,
    ChapterOffset offset,
    TextEncodingType encoding,
  ) async {
    final points = <int>[];
    final tailReserve = maxChapterBytes ~/ 4;
    var target = offset.startByte + maxChapterBytes;
    while (target < offset.endByte - tailReserve) {
      var next = await _nearestLineBoundary(filePath, target, offset, encoding);
      next ??= (await _alignByteBoundaries(
        filePath,
        [target],
        encoding,
        startByte: points.isEmpty ? offset.startByte : points.last,
      )).single;
      if (points.isNotEmpty && next <= points.last) break;
      points.add(next);
      target = next + maxChapterBytes;
    }
    return points;
  }

  /// 在 target 附近 ±4KB 窗口内找最近的换行位置，返回下一行起点。
  /// UTF-16 的换行是 2 字节对（LE: 0A 00 / BE: 00 0A），且必须落在
  /// 码元边界（相对章节起点的偶偏移）。
  static Future<int?> _nearestLineBoundary(
    String filePath,
    int target,
    ChapterOffset offset,
    TextEncodingType encoding,
  ) async {
    const window = 8192;
    final from = max(offset.startByte, target - window ~/ 2);
    final to = min(offset.endByte, target + window ~/ 2);
    if (to <= from) return null;

    final isUtf16 =
        encoding == TextEncodingType.utf16le ||
        encoding == TextEncodingType.utf16be;
    final raf = await File(filePath).open(mode: FileMode.read);
    try {
      await raf.setPosition(from);
      final bytes = await raf.read(to - from);
      int? best;
      var bestDistance = 1 << 62;
      if (isUtf16) {
        for (var i = 0; i + 1 < bytes.length; i++) {
          final absolute = from + i;
          if ((absolute - offset.startByte).isOdd) continue;
          final isNewline = encoding == TextEncodingType.utf16le
              ? (bytes[i] == 0x0A && bytes[i + 1] == 0x00)
              : (bytes[i] == 0x00 && bytes[i + 1] == 0x0A);
          if (!isNewline) continue;
          final distance = (absolute - target).abs();
          if (distance < bestDistance) {
            bestDistance = distance;
            best = absolute + 2;
          }
        }
      } else {
        for (var i = 0; i < bytes.length; i++) {
          if (bytes[i] != 0x0A) continue;
          final absolute = from + i;
          final distance = (absolute - target).abs();
          if (distance < bestDistance) {
            bestDistance = distance;
            best = absolute + 1;
          }
        }
      }
      return best;
    } catch (_) {
      return null;
    } finally {
      await raf.close();
    }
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
