import 'dart:ui' as ui;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/painter/text_page_painter.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';
import 'package:legado_windows/ui/reader/read_view.dart';

void main() {
  setUpAll(() async {
    if (Platform.environment['EPUB_EMPHASIS_VALIDATION_ROOT'] != null) {
      await (FontLoader('epub-emphasis-test')..addFont(
            File(
              r'C:\Windows\Fonts\msyh.ttc',
            ).readAsBytes().then(ByteData.sublistView),
          ))
          .load();
    }
  });
  const small = EpubEmphasis(weight: 400, italic: false);
  const large = EpubEmphasis(weight: 800, italic: true);
  const config = ReadConfig(
    fontFamily: 'epub-emphasis-test',
    fontSize: 20,
    pagePaddingHorizontal: 20,
    pagePaddingVertical: 20,
    fontBold: false,
    fontItalic: false,
    enableIndent: false,
  );
  for (final alignment in ['left', 'center', 'right', 'justify']) {
    testWidgets(
      'body emphasis $alignment uses the same painted, selected and linked character bounds',
      (tester) async {
        final raw = EpubParagraphMarker.encode(
          alignment,
          EpubEmphasisMarker.encode(small, 'abc ') +
              EpubLinkMarker.encodeOpen('a.xhtml#target') +
              EpubEmphasisMarker.encode(large, 'DEFG') +
              EpubLinkMarker.close +
              EpubEmphasisMarker.encode(
                small,
                // Keep measurable slack after whole-word wrapping, including
                // with Ahem, where a Chinese-only suffix fills the line exactly.
                alignment == 'justify' ? ' xyz ABCDEFGHIJ 甲乙丙丁戊己庚辛壬癸' : ' xyz',
              ),
        );
        final page = PageProvider(
          config: config,
          pageWidth: 400,
          pageHeight: 300,
        ).paginate(content: raw, chapterIndex: 0, chapterTitle: '').single;
        final line = page.lines.first;
        if (alignment == 'justify') expect(line.isParagraphEnd, isFalse);
        final positions = line.characterLefts(360);
        if (alignment == 'justify') {
          expect(
            positions[4],
            greaterThan(
              line.chars.take(4).fold<double>(0, (sum, c) => sum + c.width),
            ),
          );
        }
        var linked = '';
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 400,
                  height: 300,
                  child: ReadView(
                    page: page,
                    config: config,
                    onLinkTap: (target) => linked = target,
                  ),
                ),
              ),
            ),
          ),
        );
        final origin = tester.getTopLeft(find.byType(ReadView));
        final left = line.leftInPage(400, 20), top = 20 + line.topSpacing;
        await tester.tapAt(
          origin +
              Offset(
                left + positions[5] + line.chars[5].width / 2,
                top + line.lineHeight / 2,
              ),
        );
        expect(linked, 'a.xhtml#target');
        linked = '';
        await tester.tapAt(
          origin +
              Offset(
                left + positions[1] + line.chars[1].width / 2,
                top + line.lineHeight / 2,
              ),
        );
        expect(linked, isEmpty);

        // Compare real body paint with independently measured glyph metrics.
        await tester.runAsync(() async {
          final recorder = ui.PictureRecorder();
          TextPagePainter(
            page: page,
            config: config,
          ).paint(Canvas(recorder), const Size(400, 300));
          final actualPicture = recorder.endRecording();
          final actual = await actualPicture.toImage(400, 300);
          final pixels = (await actual.toByteData())!;
          final expectedRecorder = ui.PictureRecorder();
          final expectedCanvas = Canvas(expectedRecorder);
          expectedCanvas.drawRect(
            const Rect.fromLTWH(0, 0, 400, 300),
            Paint()..color = config.effectiveBackgroundColor,
          );
          for (var i = 0; i < line.chars.length; i++) {
            final char = line.chars[i];
            final tp = TextPainter(
              text: TextSpan(
                text: char.char,
                style: TextStyle(
                  fontSize: config.fontSize,
                  fontFamily: config.fontFamily,
                  color: char.isLink
                      ? const Color(0xFFFF6B22)
                      : config.effectiveTextColor,
                  decoration: char.isLink ? TextDecoration.underline : null,
                  fontWeight: FontWeight
                      .values[(char.epubEmphasis?.weight ?? 400) ~/ 100 - 1],
                  fontStyle: char.epubEmphasis?.italic == true
                      ? FontStyle.italic
                      : FontStyle.normal,
                  letterSpacing: config.letterSpacing,
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();
            expect(char.width, closeTo(tp.width, 1e-6));
            expect(char.height, closeTo(tp.height, 1e-6));
            expect(
              char.bodyBaseline!,
              closeTo(
                tp.computeDistanceToActualBaseline(TextBaseline.alphabetic),
                1e-6,
              ),
            );
            tp.paint(
              expectedCanvas,
              Offset(
                left + positions[i],
                top + line.bodyBaseline! - char.bodyBaseline!,
              ),
            );
            tp.dispose();
          }
          final expectedPicture = expectedRecorder.endRecording();
          final expectedImage = await expectedPicture.toImage(400, 300);
          final expectedPixels = (await expectedImage.toByteData())!;
          // Check the complete first line; subsequent lines are tested by the
          // same geometry and must not be included in this reference raster.
          for (var y = top.floor(); y < (top + line.lineHeight).floor(); y++) {
            for (var x = 0; x < 400; x++) {
              final at = (y * 400 + x) * 4;
              expect(pixels.getUint32(at), expectedPixels.getUint32(at));
            }
          }
          expectedImage.dispose();
          expectedPicture.dispose();
          final highlightedRecorder = ui.PictureRecorder();
          TextPagePainter(
            page: page,
            config: config,
            selectionStartLine: 0,
            selectionEndLine: 0,
            selectionStartChar: 3,
            selectionEndChar: 8,
            selectionColor: Colors.green,
          ).paint(Canvas(highlightedRecorder), const Size(400, 300));
          final highlightedPicture = highlightedRecorder.endRecording();
          final highlighted = await highlightedPicture.toImage(400, 300);
          final selected = (await highlighted.toByteData())!;
          var changed = 0;
          for (var y = 0; y < 300; y++) {
            for (var x = 0; x < 400; x++) {
              final offset = (y * 400 + x) * 4;
              if (pixels.getUint32(offset) != selected.getUint32(offset)) {
                changed++;
                expect(x, greaterThanOrEqualTo((left + positions[3]).floor()));
                expect(
                  x,
                  lessThanOrEqualTo(
                    (left + positions[7] + line.chars[7].width).ceil(),
                  ),
                );
                expect(y, greaterThanOrEqualTo(top.floor()));
                expect(y, lessThanOrEqualTo((top + line.lineHeight).ceil()));
              }
            }
          }
          expect(changed, greaterThan(0));
          actual.dispose();
          actualPicture.dispose();
          highlighted.dispose();
          highlightedPicture.dispose();
        });

        String? copied;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String;
            }
            return null;
          },
        );
        final gesture = await tester.startGesture(
          origin + Offset(left + positions[4] + 1, top + line.lineHeight / 2),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 280)),
        );
        await tester.pump();
        await gesture.moveTo(
          origin +
              Offset(
                left + positions[7] + line.chars[7].width - 1,
                top + line.lineHeight / 2,
              ),
        );
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.moveBy(const Offset(1, 1));
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.up();
        await tester.pump();
        expect(find.byIcon(Icons.copy), findsOneWidget);
        await tester.tap(find.byIcon(Icons.copy));
        await tester.pump();
        expect(copied, 'DEFG');
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      },
    );
  }
  testWidgets(
    'styled numeric footnote stays together and its digits, bubble and following text share hit geometry',
    (tester) async {
      String content(int length) => EpubParagraphMarker.encode(
        'justify',
        '${EpubEmphasisMarker.encode(large, 'x' * length)} '
            '${EpubLinkMarker.encodeOpen('a.xhtml#note', superscript: true)}'
            '${EpubEmphasisMarker.encode(large, '12')}${EpubLinkMarker.close}'
            ' following words that wrap across several lines',
      );
      // Exercise every boundary around the two-digit marker, not only a roomy line.
      for (var n = 1; n <= 14; n++) {
        final lines = PageProvider(
          config: config,
          pageWidth: 180,
          pageHeight: 300,
        ).paginate(content: content(n), chapterIndex: 0).expand((p) => p.lines);
        final withNote = lines
            .where((l) => l.chars.any((c) => c.isSuperscript))
            .toList();
        expect(withNote.length, 1);
        expect(
          withNote.single.chars
              .where((c) => c.isSuperscript)
              .map((c) => c.char)
              .join(),
          '12',
        );
      }
      final page = PageProvider(
        config: config,
        pageWidth: 400,
        pageHeight: 300,
      ).paginate(content: content(4), chapterIndex: 0).first;
      final line = page.lines.first;
      final positions = line.characterLefts(360);
      final first = line.chars.indexWhere((c) => c.isSuperscript);
      final last = first + 1;
      final left = line.leftInPage(400, 20);
      final top = 20 + line.topSpacing;
      String? linked;
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 400,
              height: 300,
              child: ReadView(
                page: page,
                config: config,
                onLinkTap: (target) => linked = target,
              ),
            ),
          ),
        ),
      );
      final origin = tester.getTopLeft(find.byType(ReadView));
      for (final n in [first, last]) {
        linked = null;
        await tester.tapAt(
          origin +
              Offset(
                left + positions[n] + line.chars[n].width / 2,
                top + line.lineHeight / 2,
              ),
        );
        expect(linked, 'a.xhtml#note');
      }
      linked = null;
      await tester.tapAt(
        origin +
            Offset(
              left + positions[last] + line.chars[last].width - 1,
              top + line.lineHeight / 2,
            ),
      );
      expect(linked, 'a.xhtml#note');
      linked = null;
      await tester.tapAt(
        origin +
            Offset(
              left + positions[last + 2] + line.chars[last + 2].width / 2,
              top + line.lineHeight / 2,
            ),
      );
      expect(linked, isNull);
      await tester.runAsync(() async {
        Future<ByteData> raster(bool selected) async {
          final recorder = ui.PictureRecorder();
          TextPagePainter(
            page: page,
            config: config,
            selectionStartLine: 0,
            selectionEndLine: 0,
            selectionStartChar: last,
            selectionEndChar: last + 1,
            selectionColor: selected ? Colors.green : null,
          ).paint(Canvas(recorder), const Size(400, 300));
          final picture = recorder.endRecording();
          final image = await picture.toImage(400, 300);
          final data = (await image.toByteData())!;
          image.dispose();
          picture.dispose();
          return data;
        }

        final plain = await raster(false), selected = await raster(true);
        var changed = 0;
        for (var y = 0; y < 300; y++) {
          for (var x = 0; x < 400; x++) {
            final at = (y * 400 + x) * 4;
            if (plain.getUint32(at) != selected.getUint32(at)) {
              changed++;
              expect(x, greaterThanOrEqualTo((left + positions[last]).floor()));
              expect(
                x,
                lessThanOrEqualTo(
                  (left + positions[last] + line.chars[last].width).ceil(),
                ),
              );
            }
          }
        }
        expect(
          changed,
          greaterThan(0),
          reason: 'The second digit must receive its own selection highlight',
        );
      });
    },
  );
  testWidgets('justified link spaces keep their expanded clickable area', (
    tester,
  ) async {
    final raw = EpubParagraphMarker.encode(
      'justify',
      '${EpubLinkMarker.encodeOpen('a.xhtml#space')}${EpubEmphasisMarker.encode(large, 'AA BB')}${EpubLinkMarker.close} '
          '甲乙丙丁戊己庚辛壬癸甲乙丙丁戊己庚辛壬癸',
    );
    final page = PageProvider(
      config: config,
      pageWidth: 210,
      pageHeight: 300,
    ).paginate(content: raw, chapterIndex: 0).first;
    final line = page.lines.first,
        positions = page.lines.first.characterLefts(170);
    expect(line.isParagraphEnd, isFalse);
    expect(positions[3] - positions[2], greaterThan(line.chars[2].width));
    String? linked;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 210,
            height: 300,
            child: ReadView(
              page: page,
              config: config,
              onLinkTap: (target) => linked = target,
            ),
          ),
        ),
      ),
    );
    final gapStart = positions[2] + line.chars[2].width;
    await tester.tapAt(
      tester.getTopLeft(find.byType(ReadView)) +
          Offset(
            20 + (gapStart + positions[3]) / 2,
            20 + line.topSpacing + line.lineHeight / 2,
          ),
    );
    expect(linked, 'a.xhtml#space');
  });
}
