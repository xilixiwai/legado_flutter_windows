import 'dart:convert';

import 'package:charset/charset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/txt_parser.dart';

void main() {
  const opening = '未命名开篇唯一标记。';
  List<int> bytes(String text, {bool littleEndian = false}) => [
    for (final unit in text.codeUnits)
      ...(littleEndian ? [unit & 255, unit >> 8] : [unit >> 8, unit & 255]),
  ];

  group('无BOM UTF16只用完整对齐换行消歧', () {
    for (final littleEndian in [false, true]) {
      for (final newline in ['\n', '\r\n']) {
        test(
          '短中文端序 littleEndian=$littleEndian CRLF=${newline.length == 2}',
          () {
            final sample = bytes(
              '$opening$newline$newline第1章 正式开始$newline章节正文。$newline',
              littleEndian: littleEndian,
            );
            // Both decodings satisfy the existing weak Chinese-text check.
            for (final type in [
              TextEncodingType.utf16le,
              TextEncodingType.utf16be,
            ]) {
              expect(
                RegExp(r'[\u4e00-\u9fa5]').hasMatch(type.decode(sample)),
                isTrue,
              );
            }
            expect(
              TxtParser.detectEncoding(sample),
              littleEndian
                  ? TextEncodingType.utf16le
                  : TextEncodingType.utf16be,
            );
          },
        );
      }
    }

    test('ASCII书名头后中文和完整LF仍识别BE', () {
      expect(
        TxtParser.detectEncoding(bytes('BOOK\n$opening\n第1章 正式开始\n正文。\n')),
        TextEncodingType.utf16be,
      );
    });

    test('无换行纯中文LE保留原回退', () {
      expect(
        TxtParser.detectEncoding(
          bytes('第一章初入江湖${'山有木兮木有枝' * 100}', littleEndian: true),
        ),
        TextEncodingType.utf16le,
      );
    });

    test('合法UTF8含NUL和LF仍优先UTF8', () {
      expect(
        TxtParser.detectEncoding(utf8.encode('$opening\u0000\n正文。')),
        TextEncodingType.utf8,
      );
    });

    test('GBK书名头和中文换行保持GB18030', () {
      expect(
        TxtParser.detectEncoding(gbk.encode('BOOK\n$opening\n正文。\n')),
        TextEncodingType.gb18030,
      );
    });

    test('BOM优先于相反端序换行证据', () {
      expect(
        TxtParser.detectEncoding([0xfe, 0xff, ...bytes('$opening\u0a00')]),
        TextEncodingType.utf16be,
      );
    });

    test('半个BE LF不能投票', () {
      expect(
        TxtParser.detectEncoding([...bytes(opening), 0]),
        TextEncodingType.utf16le,
      );
    });

    for (final tail in ['\r', '\r\n']) {
      test('只有CR或CR加半个LF不能投票 ${tail.length}', () {
        final sample = bytes('$opening$tail');
        if (tail.endsWith('\n')) sample.removeLast();
        expect(TxtParser.detectEncoding(sample), TextEncodingType.utf16le);
      });
    }

    test('完整BE LF后有奇数残尾仍有效', () {
      expect(
        TxtParser.detectEncoding([...bytes('$opening\n正文。'), 0x4e]),
        TextEncodingType.utf16be,
      );
    });

    test('奇数索引跨码元的00 0A不能投票', () {
      expect(
        TxtParser.detectEncoding(bytes('$opening\u0100\u0a01')),
        TextEncodingType.utf16le,
      );
    });

    test('双方有LF证据即保留回退不按2比1多数猜测', () {
      expect(
        TxtParser.detectEncoding(bytes('$opening\n正文。\n\u0a00')),
        TextEncodingType.utf16le,
      );
    });
  });
}
