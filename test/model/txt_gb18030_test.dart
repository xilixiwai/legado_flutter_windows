import 'dart:io';
import 'dart:isolate';

import 'package:charset/charset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/txt_parser.dart';

import '../fixtures/gb18030_fixture.dart';

void main() {
  test('GB18030 fixed BMP and supplementary four-byte vectors', () {
    const expected = '\u0080¥\uffff𐀀😀𠀀\u{10ffff}';
    expect(
      TextEncodingType.gb18030.decode(gb18030FixtureBytes(expected)),
      expected,
    );
  });

  test(
    'GB18030 mixed ASCII, NUL, GBK and four-byte scalars in an isolate',
    () async {
      const bytes = [
        0x41,
        0,
        0xd6,
        0xd0,
        0x95,
        0x32,
        0x82,
        0x36,
        0x94,
        0x39,
        0xfc,
        0x36,
        0x42,
      ];
      expect(
        await Isolate.run(() => TextEncodingType.gb18030.decode(bytes)),
        'A\u0000中𠀀😀B',
      );
      final legacy = gbk.encode('普通中文 A8BC：\ue7c7，A6D9：\ue78d');
      expect(TextEncodingType.gb18030.decode(legacy), gbk.decode(legacy));
      expect(
        TextEncodingType.gbk.decode(bytes),
        GbkCodec(allowMalformed: true).decode(bytes),
      );
    },
  );

  for (final (bytes, expected) in <(List<int>, String)>[
    ([0x81], '\ufffd'),
    ([0x81, 0x30], '\ufffd0'),
    ([0x81, 0x30, 0x81], '\ufffd0\ufffd'),
    ([0x81, 0x20, 0x41], '\ufffd A'),
    ([0x81, 0x30, 0x81, 0x20, 0x41], '\ufffd0\ufffd A'),
    ([0x84, 0x31, 0xa5, 0x30], '\ufffd1\ufffd0'),
    ([0xfe, 0x39, 0xfe, 0x39, 0x41], '\ufffd9\ufffd9A'),
  ]) {
    test('GB18030 invalid/truncated bytes resynchronize: $bytes', () {
      expect(TextEncodingType.gb18030.decode(bytes), expected);
    });
  }

  test('GB18030 detection accepts mixed and supplementary-only text', () {
    for (final text in ['第一章 𠀀\n中文😀正文。' * 10, '𠀀' * 50, '¥' * 50]) {
      expect(
        TxtParser.detectEncoding(gb18030FixtureBytes(text)),
        TextEncodingType.gb18030,
      );
    }
  });

  for (var tail = 1; tail <= 3; tail++) {
    test(
      'GB18030 sample retains encoding with $tail trailing scalar bytes',
      () {
        final bytes = gb18030FixtureBytes('第一章 𠀀\n中文😀正文。' * 10);
        bytes.addAll([0x95, 0x32, 0x82].take(tail));
        expect(TxtParser.detectEncoding(bytes), TextEncodingType.gb18030);
      },
    );
  }

  test('GB18030 reserved pointer in the middle is not detection evidence', () {
    final bytes = [
      ...gbk.encode('普通中文开篇。'),
      0xfe,
      0x39,
      0xfe,
      0x39,
      ...gbk.encode('普通中文结尾。' * 20),
    ];
    expect(TxtParser.detectEncoding(bytes), isNot(TextEncodingType.gb18030));
  });

  for (final newline in ['\n', '\r\n']) {
    test(
      'GB18030 quick/full scan and byte ranges round trip: ${newline.codeUnits}',
      () async {
        final dir = await Directory.systemTemp.createTemp('gb18030-scan-');
        final parts = [
          '第1章 𠀀开篇$newline${'中文😀正文。' * 80}$newline',
          '第2章 😀继续$newline${'后章𠀀正文。' * 60}$newline',
        ];
        final encoded = parts.map(gb18030FixtureBytes).toList();
        final bytes = encoded.expand((b) => b).toList();
        final file = await File('${dir.path}/sample.txt').writeAsBytes(bytes);
        try {
          final quick = await TxtParser.quickScanFirstChapter(file.path);
          expect(quick?.title, '第1章 𠀀开篇');
          expect(quick?.startByte, 0);
          for (final encoding in <TextEncodingType?>[
            null,
            TextEncodingType.gb18030,
          ]) {
            final chapters = await TxtParser.fullScanChapters(
              file.path,
              encoding: encoding,
            );
            expect(chapters.map((c) => c.title), ['第1章 𠀀开篇', '第2章 😀继续']);
            expect(chapters.map((c) => c.startByte), [0, encoded[0].length]);
            expect(chapters.map((c) => c.endByte), [
              encoded[0].length,
              bytes.length,
            ]);
            expect(chapters.every((c) => !c.isFallback && !c.isVolume), isTrue);
            expect([
              for (final chapter in chapters)
                await TxtParser.readChapterContent(
                  file.path,
                  chapter,
                  encoding: encoding ?? TxtParser.detectEncoding(bytes),
                ),
            ], parts);
          }
        } finally {
          await dir.delete(recursive: true);
        }
      },
    );
  }

  for (var phase = 1; phase <= 3; phase++) {
    test(
      'GB18030 fallback cut phase $phase preserves scalar and independent text',
      () async {
        final dir = await Directory.systemTemp.createTemp('gb18030-cut-');
        final start = 15000 - phase;
        final text = '${'a' * start}𠀀${'b' * (30000 - start - 4)}';
        final bytes = gb18030FixtureBytes(text);
        final file = await File('${dir.path}/sample.txt').writeAsBytes(bytes);
        try {
          final chapters = await TxtParser.fullScanChapters(
            file.path,
            encoding: TextEncodingType.gb18030,
          );
          expect(chapters, hasLength(2));
          expect(chapters.first.startByte, 0);
          expect(chapters.first.endByte, start + 4);
          expect(chapters.last.startByte, start + 4);
          expect(chapters.last.endByte, 30000);
          expect(
            [
              for (final chapter in chapters)
                await TxtParser.readChapterContent(
                  file.path,
                  chapter,
                  encoding: TextEncodingType.gb18030,
                ),
            ].join(),
            text,
          );
        } finally {
          await dir.delete(recursive: true);
        }
      },
    );
  }
}
