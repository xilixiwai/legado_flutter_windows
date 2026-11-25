import 'dart:convert';
import 'dart:io';

import 'package:charset/charset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/txt_parser.dart';

void main() {
  late Directory dir;
  setUp(
    () async => dir = await Directory.systemTemp.createTemp('txt-preface-'),
  );
  tearDown(() async => dir.delete(recursive: true));

  List<int> encode(String text, TextEncodingType encoding, bool bom) {
    return switch (encoding) {
      TextEncodingType.utf8 => [
        ...(bom ? [0xef, 0xbb, 0xbf] : <int>[]),
        ...utf8.encode(text),
      ],
      TextEncodingType.gbk => GbkCodec(allowMalformed: true).encode(text),
      _ => [
        if (bom)
          ...(encoding == TextEncodingType.utf16le
              ? [0xff, 0xfe]
              : [0xfe, 0xff]),
        for (final unit in text.codeUnits)
          ...(encoding == TextEncodingType.utf16le
              ? [unit & 255, unit >> 8]
              : [unit >> 8, unit & 255]),
      ],
    };
  }

  Future<String> readAll(
    File file,
    List<ChapterOffset> offsets,
    TextEncodingType encoding,
  ) async => [
    for (final offset in offsets)
      await TxtParser.readChapterContent(file.path, offset, encoding: encoding),
  ].join();

  final formats = [
    (TextEncodingType.utf8, false),
    (TextEncodingType.utf8, true),
    (TextEncodingType.utf16le, false),
    (TextEncodingType.utf16le, true),
    (TextEncodingType.utf16be, false),
    (TextEncodingType.utf16be, true),
    (TextEncodingType.gbk, false),
  ];
  for (final (encoding, bom) in formats) {
    for (final newline in ['\n', '\r\n']) {
      test(
        'preface preserves exact bytes $encoding bom=$bom CRLF=${newline.length == 2}',
        () async {
          final unicode = encoding == TextEncodingType.gbk ? '' : '𠀀😀';
          final prefix = '未命名开篇唯一标记$unicode。$newline$newline';
          final text = '$prefix第1章 正式开始$newline章节正文。$newline';
          final bytes = encode(text, encoding, bom);
          final file = await File('${dir.path}/book.txt').writeAsBytes(bytes);
          final full = await TxtParser.fullScanChapters(
            file.path,
            encoding: encoding,
          );
          expect(full, hasLength(2));
          final first = full.first;
          expect(first.title, '前言');
          expect(first.startByte, 0);
          expect(first.endByte, encode(prefix, encoding, bom).length);
          expect(first.isVolume, isFalse);
          expect(first.isFallback, isFalse);
          expect(first.level, 1);
          expect(first.parentId, isNull);
          expect(full[1].startByte, first.endByte);
          expect(full[1].title, '第1章 正式开始');
          expect(full.last.endByte, bytes.length);
          expect(await readAll(file, full, encoding), encoding.decode(bytes));
          final automatic = await TxtParser.fullScanChapters(file.path);
          expect(
            automatic.map((c) => (c.title, c.startByte, c.endByte)),
            full.map((c) => (c.title, c.startByte, c.endByte)),
          );
          final quick = await TxtParser.quickScanFirstChapter(file.path);
          expect(quick, isNotNull);
          expect(
            (quick!.startByte, quick.endByte, quick.title),
            (first.startByte, first.endByte, first.title),
          );
          expect(
            await TxtParser.readChapterContent(
              file.path,
              quick,
              encoding: encoding,
            ),
            prefix,
          );
        },
      );
    }

    test(
      'BOM and whitespace do not create an empty preface $encoding bom=$bom',
      () async {
        const prefix = ' \t\r\n\r\n';
        final bytes = encode('$prefix第1章 正文\n实际内容。\n', encoding, bom);
        final file = await File('${dir.path}/blank.txt').writeAsBytes(bytes);
        final full = await TxtParser.fullScanChapters(
          file.path,
          encoding: encoding,
        );
        expect(full, hasLength(1));
        expect(full.single.title, '第1章 正文');
        expect(full.single.startByte, encode(prefix, encoding, bom).length);
        final automatic = await TxtParser.fullScanChapters(file.path);
        expect(automatic.single.title, full.single.title);
        expect(automatic.single.startByte, full.single.startByte);
        final quick = await TxtParser.quickScanFirstChapter(file.path);
        expect(quick!.startByte, full.single.startByte);
      },
    );
  }

  for (final encoding in [TextEncodingType.utf16le, TextEncodingType.utf16be]) {
    test('UTF16 BOM first-line title starts at zero $encoding', () async {
      final file = await File(
        '${dir.path}/first-line.txt',
      ).writeAsBytes(encode('第1章 开始\r\n章节正文。\r\n', encoding, true));
      final full = await TxtParser.fullScanChapters(
        file.path,
        encoding: encoding,
      );
      final quick = await TxtParser.quickScanFirstChapter(file.path);
      expect(full.single.startByte, 0);
      expect(quick!.startByte, 0);
      expect(quick.title, full.single.title);
    });
  }

  test(
    'a prefix before a volume remains readable and keeps volume parent identity',
    () async {
      const prefix = '卷标题之前的独立内容。\n';
      final text = '$prefix第一卷 风起\n第1章 开始\n章节正文。\n';
      final file = await File('${dir.path}/volume.txt').writeAsString(text);
      final full = await TxtParser.fullScanChapters(file.path);
      expect(full.map((c) => c.title), ['前言', '第一卷 风起', '第1章 开始']);
      expect(full.first.isVolume, isFalse);
      expect(full[1].isVolume, isTrue);
      expect(full[1].startByte, utf8.encode(prefix).length);
      expect(full[2].parentId, '${file.path}#${full[1].startByte}');
      final quick = await TxtParser.quickScanFirstChapter(file.path);
      expect(quick!.title, '前言');
      expect(quick.isVolume, isFalse);
      expect(quick.endByte, full.first.endByte);
      expect(
        await TxtParser.readChapterContent(
          file.path,
          full.first,
          encoding: TextEncodingType.utf8,
        ),
        prefix,
      );
    },
  );

  test('explicit preface headings are not duplicated', () async {
    final file = await File(
      '${dir.path}/named.txt',
    ).writeAsString('前言\n原有开篇正文。\n第1章 开始\n正式正文。\n');
    final full = await TxtParser.fullScanChapters(file.path);
    expect(full.map((c) => c.title), ['前言', '第1章 开始']);
    expect(full.first.startByte, 0);
  });

  test(
    'no headings keeps fixed-length fallback rather than treating all text as a preface',
    () async {
      final text = '没有目录标题的普通正文。\n' * 400;
      final file = await File('${dir.path}/none.txt').writeAsString(text);
      final full = await TxtParser.fullScanChapters(file.path);
      expect(full.every((c) => c.isFallback), isTrue);
      expect(await TxtParser.quickScanFirstChapter(file.path), isNull);
      expect(await readAll(file, full, TextEncodingType.utf8), text);
    },
  );

  test(
    'a title beyond the quick sample still retains all leading text after full scan',
    () async {
      final prefix = '没有标题的开篇文字。\n' * 150;
      final text = '$prefix第1章 开始\n章节正文。\n';
      final file = await File('${dir.path}/beyond.txt').writeAsString(text);
      expect(utf8.encode(prefix).length, greaterThan(2000));
      expect(await TxtParser.quickScanFirstChapter(file.path), isNull);
      final full = await TxtParser.fullScanChapters(file.path);
      expect(full.first.title, '前言');
      expect(full.first.endByte, utf8.encode(prefix).length);
      expect(await readAll(file, full, TextEncodingType.utf8), text);
    },
  );

  test('custom first heading retains rule metadata and byte offset', () async {
    const prefix = '自定义标题前的内容。\n';
    final file = await File(
      '${dir.path}/custom.txt',
    ).writeAsString('${prefix}CUSTOM-001 开始\n正式正文。\n');
    const patterns = [r'^CUSTOM-\d+ .+$'];
    final full = await TxtParser.fullScanChapters(
      file.path,
      extraPatterns: patterns,
    );
    final quick = await TxtParser.quickScanFirstChapter(
      file.path,
      extraPatterns: patterns,
    );
    expect(full.map((c) => c.title), ['前言', 'CUSTOM-001 开始']);
    expect(full[1].fromExtraPattern, isTrue);
    expect(full[1].startByte, utf8.encode(prefix).length);
    expect(quick!.title, '前言');
  });

  test(
    'an oversized preface uses existing safe splitting without losing text',
    () async {
      final prefix = '没有目录标题的开篇正文𠀀😀。\n' * 70000;
      final text = '$prefix第1章 正文\n结束。\n';
      final file = await File('${dir.path}/large.txt').writeAsString(text);
      expect(
        utf8.encode(prefix).length,
        greaterThan(TxtParser.maxChapterBytes),
      );
      final full = await TxtParser.fullScanChapters(
        file.path,
        encoding: TextEncodingType.utf8,
      );
      expect(
        full.where((c) => c.title.startsWith('前言')).length,
        greaterThan(1),
      );
      expect(full.last.title, '第1章 正文');
      for (var i = 1; i < full.length; i++) {
        expect(full[i].startByte, full[i - 1].endByte);
      }
      expect(await readAll(file, full, TextEncodingType.utf8), text);
    },
  );
}
