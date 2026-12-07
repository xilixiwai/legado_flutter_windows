import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:charset/charset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/txt_parser.dart';

const _block = 65536;
const _rules = [r'^Chapter \d+.*$'];

Uint8List _encode(String text, TextEncodingType encoding, {bool bom = false}) {
  return Uint8List.fromList(switch (encoding) {
    TextEncodingType.utf8 => [
      if (bom) ...[0xef, 0xbb, 0xbf],
      ...utf8.encode(text),
    ],
    TextEncodingType.gbk => GbkCodec().encode(text),
    _ => [
      if (bom)
        ...(encoding == TextEncodingType.utf16le ? [0xff, 0xfe] : [0xfe, 0xff]),
      for (final unit in text.codeUnits)
        ...(encoding == TextEncodingType.utf16le
            ? [unit & 255, unit >> 8]
            : [unit >> 8, unit & 255]),
    ],
  });
}

Map<String, Object?> _metadata(ChapterOffset c) => {
  'title': c.title,
  'start': c.startByte,
  'end': c.endByte,
  'volume': c.isVolume,
  'level': c.level,
  'parent': c.parentId?.substring(c.parentId!.lastIndexOf('#')),
  'priority': c.matchPriority,
  'extra': c.fromExtraPattern,
  'fallback': c.isFallback,
};

// Inject real short reads without exposing parser internals or a test-only API.
// All data still comes from the synthetic file's RandomAccessFile.
class _ShortFile implements File {
  final File file;
  final List<int> sizes;
  _ShortFile(this.file, this.sizes);

  @override
  Future<bool> exists() => file.exists();
  @override
  Future<int> length() => file.length();
  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) async =>
      _ShortReader(await file.open(mode: mode), sizes);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ShortReader implements RandomAccessFile {
  final RandomAccessFile file;
  final List<int> sizes;
  var next = 0;
  _ShortReader(this.file, this.sizes);

  @override
  Future<Uint8List> read(int count) =>
      file.read(min(count, sizes[next++ % sizes.length]));
  @override
  Future<RandomAccessFile> setPosition(int position) async {
    await file.setPosition(position);
    return this;
  }

  @override
  Future<int> length() => file.length();
  @override
  Future<void> close() => file.close();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory dir;
  final snapshots = <String, Object?>{};
  setUp(() async => dir = await Directory.systemTemp.createTemp('txt-lines-'));
  tearDown(() async => dir.delete(recursive: true));
  tearDownAll(() async {
    // Optional before/after evidence, including complete decoded chapter text.
    final path = Platform.environment['TXT_SCAN_SNAPSHOT'];
    if (path != null) await File(path).writeAsString(jsonEncode(snapshots));
  });

  Future<List<Map<String, Object?>>> scan(
    File file,
    TextEncodingType encoding, {
    List<int>? chunks,
  }) async {
    final offsets = chunks == null
        ? await TxtParser.fullScanChapters(
            file.path,
            encoding: encoding,
            extraPatterns: _rules,
          )
        : await IOOverrides.runZoned(
            () => TxtParser.fullScanChapters(
              file.path,
              encoding: encoding,
              extraPatterns: _rules,
            ),
            createFile: (path) {
              expect(path, file.path);
              return _ShortFile(file, chunks);
            },
          );
    return [
      for (final c in offsets)
        {
          ..._metadata(c),
          'content': await TxtParser.readChapterContent(
            file.path,
            c,
            encoding: encoding,
          ),
        },
    ];
  }

  final formats = [
    (TextEncodingType.utf8, false),
    (TextEncodingType.utf8, true),
    (TextEncodingType.gbk, false),
    (TextEncodingType.utf16le, false),
    (TextEncodingType.utf16le, true),
    (TextEncodingType.utf16be, false),
    (TextEncodingType.utf16be, true),
  ];
  final random = Random(734);
  final schedules = [
    [1, 1, 65533, 1, 1, 1, 65535, 3, 65536],
    List.generate(31, (_) => 1 + random.nextInt(_block)),
  ];
  final shortReads = Platform.environment['TXT_SCAN_NORMAL_ONLY'] != '1';

  for (final (encoding, bom) in formats) {
    final format = '${encoding.name}-bom=$bom';
    final unit =
        encoding == TextEncodingType.utf16le ||
            encoding == TextEncodingType.utf16be
        ? 2
        : 1;
    final unicode = encoding == TextEncodingType.gbk ? '汉字' : '汉😀字';
    final cases = <String, List<String>>{
      'ordinary': [
        '开篇正文。\r\n\n',
        '第一卷 风起\r\n',
        'Chapter 1\r\n正文$unicode。\n\r\n',
        'Chapter 2\n末尾$unicode',
      ],
      'long-line': [
        '开篇正文。\n',
        '第一卷 风起\r\n',
        'Chapter 1\r\n${'x$unicode' * 40000}\r\n\n',
        'Chapter 2\n${'y$unicode' * 40000}',
      ],
    };
    // CR is the final byte/code unit of one 64KiB block, LF starts the next.
    final header = 'Chapter 1\r\n';
    final padding =
        (_block - unit - _encode(header, encoding, bom: bom).length) ~/ unit;
    cases['crlf-edge'] = [
      '$header${'x' * padding}\r\n',
      'Chapter 2\r\n尾部$unicode',
    ];
    // UTF8/GBK scalar or UTF16 surrogate pair straddles the block boundary.
    final scalar = encoding == TextEncodingType.gbk ? '汉' : '😀';
    final scalarStart = _block - unit;
    final scalarPadding =
        (scalarStart - _encode(header, encoding, bom: bom).length) ~/ unit;
    cases['scalar-edge'] = [
      '$header${'x' * scalarPadding}$scalar\u0a41\u410a\u0d41\u410d\r\n',
      'Chapter 2\n末尾$unicode\n',
    ];
    // These code points have LF-like bytes at the wrong UTF16 alignment/order.
    if (encoding == TextEncodingType.gbk) {
      cases['scalar-edge'] = [
        '$header${'x' * scalarPadding}$scalar\r\n',
        'Chapter 2\n末尾$unicode\n',
      ];
    }

    for (final entry in cases.entries) {
      test(
        '${entry.key} $format: exact catalog, ranges and decoded text',
        () async {
          final parts = entry.value;
          final bytes = _encode(parts.join(), encoding, bom: bom);
          final file = await File('${dir.path}/book.txt').writeAsBytes(bytes);
          final normal = await scan(file, encoding);
          snapshots['${entry.key} $format'] = normal;
          final hasVolume = parts.length == 4;
          expect(
            normal.map((c) => c['title']),
            hasVolume
                ? ['前言', '第一卷 风起', 'Chapter 1', 'Chapter 2']
                : ['Chapter 1', 'Chapter 2'],
          );
          var start = 0;
          for (var i = 0; i < parts.length; i++) {
            final end =
                start + _encode(parts[i], encoding, bom: i == 0 && bom).length;
            expect(normal[i]['start'], start);
            expect(normal[i]['end'], end);
            expect(normal[i]['content'], parts[i]);
            expect(normal[i]['volume'], hasVolume && i == 1);
            expect(normal[i]['level'], hasVolume && i == 1 ? 0 : 1);
            expect(normal[i]['extra'], hasVolume ? i >= 2 : true);
            expect(normal[i]['fallback'], isFalse);
            expect(
              normal[i]['parent'],
              hasVolume && i >= 2 ? '#${normal[1]['start']}' : null,
            );
            start = end;
          }
          expect(start, bytes.length);
          if (entry.key == 'crlf-edge') {
            expect(normal[1]['start'], _block + unit);
          }
          if (shortReads) {
            for (final schedule in schedules) {
              expect(
                await scan(file, encoding, chunks: schedule),
                normal,
                reason: 'read sizes=$schedule',
              );
            }
          }
        },
      );
    }

    for (final text in ['', '\n\r\n\n', 'Chapter 1', 'Chapter 1\r\n\n']) {
      test('empty/blank/EOF ${jsonEncode(text)} $format', () async {
        final bytes = _encode(text, encoding, bom: bom);
        final file = await File('${dir.path}/empty.txt').writeAsBytes(bytes);
        final normal = await scan(file, encoding);
        snapshots['${jsonEncode(text)} $format'] = normal;
        expect(normal, hasLength(1));
        expect(normal.single['start'], 0);
        expect(normal.single['end'], bytes.length);
        expect(
          normal.single['title'],
          text.startsWith('Chapter') ? 'Chapter 1' : '全文',
        );
        expect(normal.single['content'], text);
        if (shortReads) {
          expect(await scan(file, encoding, chunks: [1, 3, 2]), normal);
        }
      });
    }

    if (unit == 2) {
      test('odd EOF byte $format', () async {
        final bytes = [
          ..._encode('Chapter 1\r\n正文😀', encoding, bom: bom),
          0x0a,
        ];
        final file = await File('${dir.path}/odd.txt').writeAsBytes(bytes);
        final normal = await scan(file, encoding);
        snapshots['odd $format'] = normal;
        expect(normal.single['start'], 0);
        expect(normal.single['end'], bytes.length);
        expect(normal.single['content'], 'Chapter 1\r\n正文😀');
        if (shortReads) {
          expect(await scan(file, encoding, chunks: [1, 7, 3]), normal);
        }
      });
    }

    if (!bom) {
      test('oversize single line keeps continuation ranges $format', () async {
        final first = 'Chapter 1\n${'x' * (2 * 1024 * 1024 ~/ unit)}\n';
        const last = 'Chapter 2\n尾部正文';
        final bytes = _encode('$first$last', encoding);
        final file = await File('${dir.path}/oversize.txt').writeAsBytes(bytes);
        final normal = await scan(file, encoding);
        snapshots['oversize $format'] = normal;
        final secondStart = _encode(first, encoding).length;
        expect(normal.map((c) => c['title']), [
          'Chapter 1',
          'Chapter 1（续2）',
          'Chapter 2',
        ]);
        expect(normal.map((c) => c['start']), [0, 1500000, secondStart]);
        expect(normal.map((c) => c['end']), [
          1500000,
          secondStart,
          bytes.length,
        ]);
        expect(normal.map((c) => c['content']).join(), '$first$last');
        expect(
          normal.every((c) => c['extra'] == true && c['fallback'] == false),
          isTrue,
        );
      });
    }
  }
}
