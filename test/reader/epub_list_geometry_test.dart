import 'dart:io';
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
  for (final alignment in ['left', 'center', 'right', 'justify']) {
    testWidgets(
      'list $alignment marker is decoration; paint, search, drag copy and links share body geometry',
      (tester) async {
        await tester.runAsync(() async {
          await (FontLoader('list-test')..addFont(
                File(
                  r'C:\Windows\Fonts\msyh.ttc',
                ).readAsBytes().then(ByteData.sublistView),
              ))
              .load();
        });
        const config = ReadConfig(
          fontFamily: 'list-test',
          fontSize: 20,
          pagePaddingHorizontal: 20,
          pagePaddingVertical: 20,
          paragraphSpacing: 0,
          indentSource: ParagraphStyleSource.automatic,
        );
        final raw = EpubParagraphMarker.encode(
          alignment,
          '${EpubLinkMarker.encodeOpen('a#target')}ABCD${EpubLinkMarker.close}',
          paragraph: const EpubParagraphStyle(
            left: EpubParagraphLength(px: 10),
            listItem: EpubListItem(
              id: 'li',
              groups: ['g'],
              type: 'decimal',
              ordinal: 12,
            ),
          ),
        );
        final page = PageProvider(
          config: config,
          pageWidth: 400,
          pageHeight: 200,
        ).paginate(content: raw, chapterIndex: 0).single;
        final line = page.lines.single;
        expect(line.lineText, 'ABCD');
        expect(page.pageText, 'ABCD');
        expect(line.listMarker!.text, '12.');
        final search = displayTextForSearch(raw);
        expect(search, isNot(contains('12.')));
        expect(search.indexOf('ABCD'), line.startOffset);
        final markerRect = line.listMarkerRect(400, 20, 20)!;
        final positions = line.characterLefts(360);
        final left = line.leftInPage(400, 20);
        final bodyRects = [
          for (var i = 0; i < 4; i++)
            line.characterRect(i, positions).shift(Offset(left, 20)),
        ];
        expect(markerRect.right, lessThan(left));
        await tester.runAsync(() async {
          Future<ByteData> raster({bool highlight = false}) async {
            final recorder = ui.PictureRecorder();
            TextPagePainter(
              page: page,
              config: config,
              selectionStartLine: 0,
              selectionEndLine: 0,
              selectionStartChar: 0,
              selectionEndChar: 4,
              selectionColor: highlight ? Colors.green : null,
              searchKeyword: highlight ? 'ABCD' : null,
            ).paint(Canvas(recorder), const Size(400, 200));
            final picture = recorder.endRecording(),
                image = await picture.toImage(400, 200);
            final bytes = (await image.toByteData())!;
            image.dispose();
            picture.dispose();
            return bytes;
          }

          final normal = await raster(),
              highlight = await raster(highlight: true);
          final tp = TextPainter(
            textDirection: TextDirection.ltr,
            text: TextSpan(
              text: '12.',
              style: TextStyle(
                fontFamily: 'list-test',
                fontSize: 20,
                letterSpacing: config.letterSpacing,
                color: config.effectiveTextColor,
              ),
            ),
          )..layout();
          expect(tp.width, closeTo(markerRect.width, 1e-6));
          expect(tp.height, closeTo(markerRect.height, 1e-6));
          expect(
            markerRect.top +
                tp.computeDistanceToActualBaseline(TextBaseline.alphabetic),
            closeTo(20 + line.bodyBaseline!, 1e-6),
          );
          final recorder = ui.PictureRecorder(), canvas = Canvas(recorder);
          canvas.drawRect(
            const Rect.fromLTWH(0, 0, 400, 200),
            Paint()..color = config.effectiveBackgroundColor,
          );
          tp.paint(canvas, markerRect.topLeft);
          tp.dispose();
          final picture = recorder.endRecording(),
              image = await picture.toImage(400, 200);
          final expected = (await image.toByteData())!;
          var ink = 0, changed = 0;
          for (var y = 0; y < 200; y++) {
            for (var x = 0; x < 400; x++) {
              final at = (y * 400 + x) * 4;
              if (markerRect
                  .inflate(1)
                  .contains(Offset(x.toDouble(), y.toDouble()))) {
                expect(normal.getUint32(at), expected.getUint32(at));
                if (normal.getUint32(at) != normal.getUint32(0)) ink++;
              }
              if (normal.getUint32(at) != highlight.getUint32(at)) {
                changed++;
                expect(
                  bodyRects.any(
                    (r) => r
                        .inflate(1)
                        .contains(Offset(x.toDouble(), y.toDouble())),
                  ),
                  isTrue,
                );
              }
            }
          }
          expect(ink, greaterThan(0));
          expect(changed, greaterThan(0));
          image.dispose();
          picture.dispose();
        });
        String? target, copied;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 400,
                  height: 200,
                  child: ReadView(
                    page: page,
                    config: config,
                    onLinkTap: (s) => target = s,
                  ),
                ),
              ),
            ),
          ),
        );
        final origin = tester.getTopLeft(find.byType(ReadView));
        await tester.tapAt(origin + bodyRects.first.center);
        expect(target, 'a#target');
        target = null;
        await tester.tapAt(origin + markerRect.center);
        expect(target, isNull);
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
          origin + Offset(bodyRects.first.left + 1, bodyRects.first.center.dy),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 280)),
        );
        await tester.pump();
        await gesture.moveTo(
          origin + Offset(bodyRects.last.right - 1, bodyRects.last.center.dy),
        );
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.moveBy(const Offset(1, 1));
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.up();
        await tester.pump();
        await tester.tap(find.byIcon(Icons.copy));
        await tester.pump();
        expect(copied, 'ABCD');
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
