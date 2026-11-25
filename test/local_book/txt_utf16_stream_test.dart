import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/config/app_constants.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/model/local_book/txt_parser.dart';
import 'package:legado_windows/model/text_search_service.dart';

import '../fixtures/utf16_stream_fixture.dart';

void main() {
  late Directory dir;
  setUp(
    () async => dir = await Directory.systemTemp.createTemp('utf16-stream-'),
  );
  tearDown(() async => dir.delete(recursive: true));

  Future<void> checkFixture(
    Utf16StreamFixture fixture, {
    bool roundTrip = true,
    bool oddTail = false,
  }) async {
    final bytes = [...fixture.bytes, if (oddTail) 0x7f];
    final file = await File('${dir.path}/stream.txt').writeAsBytes(bytes);
    final offsets = await TxtParser.fullScanChapters(
      file.path,
      encoding: fixture.encoding,
    );
    expect(offsets.map((c) => c.title), fixture.titles);
    expect(offsets.map((c) => c.startByte), fixture.starts);
    expect(offsets.last.endByte, bytes.length);
    for (var i = 0; i < offsets.length; i++) {
      final chapter = offsets[i];
      expect(chapter.isFallback, isFalse);
      expect(chapter.isVolume, isFalse);
      if (i + 1 < offsets.length) {
        expect(chapter.endByte, fixture.starts[i + 1]);
      }
      if (roundTrip) {
        expect(
          await TxtParser.readChapterContent(
            file.path,
            chapter,
            encoding: fixture.encoding,
          ),
          fixture.parts[i],
        );
      }
    }
  }

  for (final encoding in [TextEncodingType.utf16le, TextEncodingType.utf16be]) {
    for (final bom in [false, true]) {
      for (final newline in ['\n', '\r\n']) {
        final format = '$encoding bom=$bom CRLF=${newline.length == 2}';
        for (final pairStart in [65532, 65534, 65536]) {
          test('body pair at byte $pairStart preserves raw ranges $format', () {
            return checkFixture(
              Utf16StreamFixture.bodyBoundary(
                encoding: encoding,
                bom: bom,
                newline: newline,
                pairByteStarts: [pairStart],
              ),
            );
          });
        }
        test('title pair across 64KiB remains intact $format', () {
          return checkFixture(
            Utf16StreamFixture.titleBoundary(
              encoding: encoding,
              bom: bom,
              newline: newline,
            ),
          );
        });
        test('consecutive chunk boundaries retain both chapters $format', () {
          return checkFixture(
            Utf16StreamFixture.bodyBoundary(
              encoding: encoding,
              bom: bom,
              newline: newline,
              pairByteStarts: [65534, 131070],
            ),
          );
        });
      }
    }

    for (final boundaryText in [String.fromCharCode(0xd800), '\ufeff']) {
      test('filtered code unit does not shift raw offsets $encoding '
          'unit=${boundaryText.codeUnitAt(0)}', () {
        return checkFixture(
          Utf16StreamFixture.bodyBoundary(
            encoding: encoding,
            bom: true,
            newline: '\n',
            pairByteStarts: const [65536],
            boundaryText: boundaryText,
          ),
          // Existing malformed-surrogate/BOM decoding policy is unchanged.
          // This control asserts raw coordinates, not new decoder semantics.
          roundTrip: false,
        );
      });
    }

    test(
      'EOF without newline and odd trailing byte keeps file end $encoding',
      () {
        final fixture = Utf16StreamFixture.bodyBoundary(
          encoding: encoding,
          bom: true,
          newline: '\n',
        );
        return checkFixture(
          Utf16StreamFixture(encoding, true, [
            fixture.parts.first,
            fixture.parts.last.trimRight(),
          ], fixture.titles),
          oddTail: true,
        );
      },
    );

    test(
      'persisted directory reads and search keep UTF16 coordinates $encoding',
      () async {
        final fixture = Utf16StreamFixture.bodyBoundary(
          encoding: encoding,
          bom: true,
          newline: '\r\n',
          pairByteStarts: const [65534, 131070],
        );
        final file = await File(
          '${dir.path}/saved.txt',
        ).writeAsBytes(fixture.bytes);
        final book = Book(
          bookUrl: '${AppConstants.localScheme}${file.path}',
          origin: AppConstants.localOrigin,
          name: 'UTF16流式边界回归',
        );
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        try {
          final scanned = await TxtParser.fullScanChapters(
            file.path,
            encoding: encoding,
          );
          await LocalBookReaderService(db).saveChaptersToDb(book.bookUrl, [
            for (final c in scanned)
              ChapterInfo(
                title: c.title,
                startByte: c.startByte,
                endByte: c.endByte,
                isVolume: c.isVolume,
                level: c.level,
                parentId: c.parentId,
                isFallback: c.isFallback,
              ),
          ]);
          final reader = LocalBookReaderService(db);
          final stored = await reader.getChaptersFromDb(book);
          expect(stored.map((c) => c.startByte), fixture.starts);
          final parts = [
            for (final c in stored)
              await reader.readChapterContent(book, c, encoding: encoding),
          ];
          expect(parts, fixture.parts);
          expect(parts.join(), fixture.text);
          const keyword = '章内唯一标记2😀';
          final hits = TextSearchService.searchInChapters(
            chapterContents: parts,
            chapterTitles: stored.map((c) => c.title).toList(),
            keyword: keyword,
          );
          expect(hits, hasLength(1));
          expect(hits.single.chapterIndex, 2);
          expect(hits.single.startOffset, fixture.parts[2].indexOf(keyword));
          expect(
            hits.single.endOffset,
            fixture.parts[2].indexOf(keyword) + keyword.length,
          );
        } finally {
          await db.close();
        }
      },
    );
  }
}
