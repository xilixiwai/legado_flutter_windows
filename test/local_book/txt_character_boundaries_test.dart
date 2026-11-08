import 'dart:convert';
import 'dart:io';
import 'package:charset/charset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/txt_parser.dart';

void main() {
  for (final encoding in [
    TextEncodingType.utf8,
    TextEncodingType.utf16le,
    TextEncodingType.utf16be,
    TextEncodingType.gbk,
  ]) {
    test(
      'fallback $encoding preserves every decoded character at chapter cuts',
      () async {
        final dir = await Directory.systemTemp.createTemp('txt-safe-cut-');
        // Distinct code points for correctness; not a throughput benchmark.
        final text = String.fromCharCodes(
          List.generate(10001, (i) => 0x4e00 + i),
        );
        final bytes = switch (encoding) {
          TextEncodingType.utf8 => utf8.encode(text),
          TextEncodingType.gbk => GbkCodec(allowMalformed: true).encode(text),
          _ => [
            for (final c in text.codeUnits)
              ...(encoding == TextEncodingType.utf16le
                  ? [c & 255, c >> 8]
                  : [c >> 8, c & 255]),
          ],
        };
        final file = File('${dir.path}/sample.txt');
        await file.writeAsBytes(bytes);
        try {
          final offsets = await TxtParser.fullScanChapters(
            file.path,
            encoding: encoding,
          );
          expect(offsets.length, greaterThan(1));
          final parts = [
            for (final c in offsets)
              await TxtParser.readChapterContent(
                file.path,
                c,
                encoding: encoding,
              ),
          ];
          expect(parts.join(), encoding.decode(bytes));
          expect(offsets.first.startByte, 0);
          expect(offsets.last.endByte, bytes.length);
          for (var i = 1; i < offsets.length; i++) {
            expect(offsets[i].startByte, offsets[i - 1].endByte);
          }
        } finally {
          await dir.delete(recursive: true);
        }
      },
    );
  }
  test(
    'oversized chapter without newline cuts between UTF8 scalar values',
    () async {
      final dir = await Directory.systemTemp.createTemp('txt-long-cut-');
      final text =
          'abc${String.fromCharCodes(List.generate(500001, (i) => 0x10000 + i))}';
      final bytes = utf8.encode(text);
      final file = File('${dir.path}/long.txt');
      await file.writeAsBytes(bytes);
      try {
        final offsets = await TxtParser.splitOversizeChapters(file.path, [
          ChapterOffset(title: '长章', startByte: 0, endByte: bytes.length),
        ], TextEncodingType.utf8);
        expect(offsets.length, greaterThan(1));
        expect(
          [
            for (final c in offsets)
              await TxtParser.readChapterContent(
                file.path,
                c,
                encoding: TextEncodingType.utf8,
              ),
          ].join(),
          text,
        );
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
  for (final littleEndian in [true, false]) {
    test(
      'UTF16 surrogate pairs stay together, littleEndian=$littleEndian',
      () async {
        final dir = await Directory.systemTemp.createTemp('txt-utf16-pairs-');
        final text =
            '前${String.fromCharCodes(List.generate(10001, (i) => 0x10000 + i))}';
        final bytes = [
          for (final c in text.codeUnits)
            ...(littleEndian ? [c & 255, c >> 8] : [c >> 8, c & 255]),
        ];
        final encoding = littleEndian
            ? TextEncodingType.utf16le
            : TextEncodingType.utf16be;
        final file = await File('${dir.path}/pairs.txt').writeAsBytes(bytes);
        try {
          final offsets = await TxtParser.fullScanChapters(
            file.path,
            encoding: encoding,
          );
          expect(offsets.length, greaterThan(1));
          expect(
            [
              for (final c in offsets)
                await TxtParser.readChapterContent(
                  file.path,
                  c,
                  encoding: encoding,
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
