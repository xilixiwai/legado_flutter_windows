import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/painter/text_page_painter.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';
import 'package:legado_windows/ui/reader/read_view.dart';

void main() {
  const small = EpubHeadingTypography(
    fontSize: EpubHeadingLength(em: .75),
    weight: 400,
  );
  const large = EpubHeadingTypography(
    fontSize: EpubHeadingLength(em: 1.5),
    weight: 800,
  );
  const heading = EpubHeading(
    level: 3,
    attributes: {'id': 'h'},
    document: 'a.xhtml',
    typography: large,
    marginTop: EpubHeadingLength(px: 12),
    marginBottom: EpubHeadingLength(px: 18),
  );
  const config = ReadConfig(
    fontSize: 20,
    pagePaddingHorizontal: 20,
    pagePaddingVertical: 20,
    fontBold: true,
    fontItalic: true,
    enableIndent: false,
  );
  for (final alignment in ['left', 'center', 'right', 'justify']) {
    testWidgets(
      'heading $alignment uses the same painted, selected and linked character bounds',
      (tester) async {
        final raw = EpubParagraphMarker.encode(
          alignment,
          EpubHeadingRunMarker.encode(small, 'abc ') +
              EpubLinkMarker.encodeOpen('a.xhtml#target') +
              EpubHeadingRunMarker.encode(large, 'DEFG') +
              EpubLinkMarker.close +
              EpubHeadingRunMarker.encode(
                small,
                alignment == 'justify'
                    ? ' xyz more words for a second line'
                    : ' xyz',
              ),
          heading: heading,
        );
        final page =
            PageProvider(config: config, pageWidth: 400, pageHeight: 300)
                .paginate(
                  content: raw,
                  chapterIndex: 0,
                  chapterTitle: 'Synthetic',
                )
                .single;
        final line = page.lines.first;
        if (alignment == 'justify') expect(line.isParagraphEnd, isFalse);
        final positions = line.characterLefts(360);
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

        // Compare the real heading Painter with independently measured glyphs.
        await tester.runAsync(() async {
          final recorder = ui.PictureRecorder();
          TextPagePainter(
            page: page,
            config: config,
          ).paint(Canvas(recorder), const Size(400, 300));
          final actualPicture = recorder.endRecording();
          final actual = await actualPicture.toImage(400, 300);
          final pixels = (await actual.toByteData())!;
          for (var i = 0; i < line.chars.length; i++) {
            final char = line.chars[i];
            final tp = TextPainter(
              text: TextSpan(
                text: char.char,
                style: TextStyle(
                  fontSize: char.headingFontSize,
                  fontWeight: FontWeight.values[char.headingWeight! ~/ 100 - 1],
                  letterSpacing: config.letterSpacing,
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();
            expect(char.width, closeTo(tp.width, 1e-6));
            expect(char.height, closeTo(tp.height, 1e-6));
            expect(
              char.headingBaseline,
              closeTo(
                tp.computeDistanceToActualBaseline(TextBaseline.alphabetic),
                1e-6,
              ),
            );
            tp.dispose();
          }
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
}
