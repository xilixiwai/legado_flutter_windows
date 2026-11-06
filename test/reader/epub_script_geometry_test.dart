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

const up = EpubScript(
  fontSize: EpubHeadingLength(em: .6),
  shift: EpubBaselineShift(em: .9),
);
const down = EpubScript(
  fontSize: EpubHeadingLength(em: 1.2),
  shift: EpubBaselineShift(em: -.6),
);
const emphasis = EpubEmphasis(weight: 800, italic: true);
String scripts(String text, EpubScript style) =>
    EpubScriptMarker.encode(style, EpubEmphasisMarker.encode(emphasis, text));
const config = ReadConfig(
  fontFamily: 'epub-script-test',
  fontSize: 20,
  lineHeight: 1.1,
  pagePaddingHorizontal: 20,
  pagePaddingVertical: 20,
  enableIndent: false,
  paragraphSpacing: 0,
);

void main() {
  setUpAll(() async {
    if (Platform.environment['EPUB_SCRIPT_VALIDATION_ROOT'] != null) {
      await (FontLoader('epub-script-test')..addFont(
            File(
              r'C:\Windows\Fonts\msyh.ttc',
            ).readAsBytes().then(ByteData.sublistView),
          ))
          .load();
    }
  });
  for (final align in ['left', 'center', 'right', 'justify']) {
    testWidgets(
      'scripts $align share measured, painted, highlighted, selected and clicked rectangles',
      (tester) async {
        final raw = EpubParagraphMarker.encode(
          align,
          'aa ${EpubLinkMarker.encodeOpen('a.xhtml#target')}${scripts('UP', up)}${scripts('dn', down)}${EpubLinkMarker.close} xx ${'甲乙丙丁戊己庚辛' * 5}',
        );
        final page = PageProvider(
          config: config,
          pageWidth: 403,
          pageHeight: 400,
        ).paginate(content: raw, chapterIndex: 0).first;
        final line = page.lines.first,
            positions = page.lines.first.characterLefts(363);
        expect(line.isParagraphEnd, isFalse);
        final left = line.leftInPage(403, 20), top = 20 + line.topSpacing;
        final first = line.chars.indexWhere((c) => c.char == 'U');
        final last = first + 3;
        expect(line.chars[first].bodyFontSize, 12);
        expect(line.chars[first].baselineShift, 18);
        expect(line.chars[last].bodyFontSize, 24);
        expect(line.chars[last].baselineShift, -12);
        if (align == 'justify') {
          expect(positions[3] - positions[2], greaterThan(line.chars[2].width));
        }
        var linked = '';
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 403,
                  height: 400,
                  child: ReadView(
                    page: page,
                    config: config,
                    onLinkTap: (v) => linked = v,
                  ),
                ),
              ),
            ),
          ),
        );
        final origin = tester.getTopLeft(find.byType(ReadView));
        for (final index in [first, last]) {
          final rect = line
              .characterRect(index, positions)
              .shift(Offset(left, top));
          expect(rect.top, greaterThanOrEqualTo(top));
          expect(rect.bottom, lessThanOrEqualTo(top + line.lineHeight + 1e-6));
          for (final y in [rect.top + .5, rect.center.dy, rect.bottom - .5]) {
            linked = '';
            await tester.tapAt(origin + Offset(rect.center.dx, y));
            expect(linked, 'a.xhtml#target');
          }
        }
        // A click below the raised glyph and above the lowered glyph must not
        // accidentally hit the link just because x lies in its column.
        linked = '';
        final raisedRect = line
            .characterRect(first, positions)
            .shift(Offset(left, top));
        await tester.tapAt(
          origin + Offset(raisedRect.center.dx, raisedRect.bottom + 2),
        );
        expect(linked, isEmpty);

        await tester.runAsync(() async {
          Future<ByteData> raster({
            bool selection = false,
            bool search = false,
          }) async {
            final recorder = ui.PictureRecorder();
            TextPagePainter(
              page: page,
              config: config,
              selectionStartLine: 0,
              selectionEndLine: 0,
              selectionStartChar: first,
              selectionEndChar: last + 1,
              selectionColor: selection ? Colors.green : null,
              searchKeyword: search ? 'UPdn' : null,
            ).paint(Canvas(recorder), const Size(403, 400));
            final picture = recorder.endRecording(),
                image = await picture.toImage(403, 400);
            final data = (await image.toByteData())!;
            image.dispose();
            picture.dispose();
            return data;
          }

          final plain = await raster();
          final recorder = ui.PictureRecorder(), canvas = Canvas(recorder);
          canvas.drawRect(
            const Rect.fromLTWH(0, 0, 403, 400),
            Paint()..color = config.effectiveBackgroundColor,
          );
          var ascent = 0.0, descent = 0.0;
          for (var i = 0; i < line.chars.length; i++) {
            final c = line.chars[i];
            final tp = TextPainter(
              textDirection: TextDirection.ltr,
              text: TextSpan(
                text: c.char,
                style: TextStyle(
                  fontFamily: config.fontFamily,
                  fontSize: c.bodyFontSize ?? 20,
                  fontWeight: c.bodyFontSize == null
                      ? FontWeight.w400
                      : FontWeight.w800,
                  fontStyle: c.bodyFontSize == null
                      ? FontStyle.normal
                      : FontStyle.italic,
                  color: c.isLink
                      ? const Color(0xFFFF6B22)
                      : config.effectiveTextColor,
                  decoration: c.isLink ? TextDecoration.underline : null,
                  letterSpacing: config.letterSpacing,
                ),
              ),
            )..layout();
            final baseline = tp.computeDistanceToActualBaseline(
              TextBaseline.alphabetic,
            );
            expect(c.width, closeTo(tp.width, 1e-6));
            expect(c.height, closeTo(tp.height, 1e-6));
            expect(c.bodyBaseline, closeTo(baseline, 1e-6));
            final a = baseline + c.baselineShift,
                d = tp.height - baseline - c.baselineShift;
            if (a > ascent) ascent = a;
            if (d > descent) descent = d;
            tp.paint(
              canvas,
              Offset(
                left + positions[i],
                top + line.bodyBaseline! - baseline - c.baselineShift,
              ),
            );
            tp.dispose();
          }
          expect(line.bodyBaseline, closeTo(ascent, 1e-6));
          expect(line.lineHeight, closeTo(ascent + descent, 1e-6));
          final picture = recorder.endRecording(),
              image = await picture.toImage(403, 400);
          final expected = (await image.toByteData())!;
          for (var y = top.floor(); y < (top + line.lineHeight).floor(); y++) {
            for (var x = 0; x < 403; x++) {
              final at = (y * 403 + x) * 4;
              expect(plain.getUint32(at), expected.getUint32(at));
            }
          }
          image.dispose();
          picture.dispose();
          for (final highlighted in [
            await raster(selection: true),
            await raster(search: true),
          ]) {
            var changed = 0;
            final rects = [
              for (var i = first; i <= last; i++)
                line
                    .characterRect(i, positions)
                    .shift(Offset(left, top))
                    .inflate(1),
            ];
            for (var y = 0; y < 400; y++) {
              for (var x = 0; x < 403; x++) {
                final at = (y * 403 + x) * 4;
                if (plain.getUint32(at) != highlighted.getUint32(at)) {
                  changed++;
                  expect(
                    rects.any(
                      (r) => r.contains(Offset(x.toDouble(), y.toDouble())),
                    ),
                    isTrue,
                    reason: 'Highlight must follow displaced glyph geometry',
                  );
                }
              }
            }
            expect(changed, greaterThan(0));
          }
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
        final begin = line
            .characterRect(first, positions)
            .shift(Offset(left, top));
        final end = line
            .characterRect(last, positions)
            .shift(Offset(left, top));
        final gesture = await tester.startGesture(
          origin + Offset(begin.left + 1, begin.center.dy),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 280)),
        );
        await tester.pump();
        await gesture.moveTo(origin + Offset(end.right - 1, end.center.dy));
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.moveBy(const Offset(1, 1));
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.up();
        await tester.pump();
        expect(find.byIcon(Icons.copy), findsOneWidget);
        await tester.tap(find.byIcon(Icons.copy));
        await tester.pump();
        expect(copied, 'UPdn');
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      },
    );
  }
  test(
    'shifted glyphs stay inside page-edge line extents over wraps and blocks',
    () {
      final raw = List.generate(
        8,
        (i) => EpubParagraphMarker.encode(
          'justify',
          'normal ${scripts('UP' * 20, up)} ${scripts('dn' * 20, down)} after',
        ),
      ).join('\n');
      final pages = PageProvider(
        config: config,
        pageWidth: 200,
        pageHeight: 160,
      ).paginate(content: raw, chapterIndex: 0);
      expect(pages.length, greaterThan(1));
      final search = displayTextForSearch(raw);
      for (final page in pages) {
        var y = 20.0;
        for (final line in page.lines) {
          y += line.topSpacing;
          final positions = line.characterLefts(160);
          for (var i = 0; i < line.chars.length; i++) {
            final rect = line.characterRect(i, positions);
            expect(rect.top, greaterThanOrEqualTo(-1e-6));
            expect(rect.bottom, lessThanOrEqualTo(line.lineHeight + 1e-6));
            expect(y + rect.bottom, lessThanOrEqualTo(140 + 1e-6));
          }
          expect(
            search.substring(
              line.startOffset,
              line.startOffset + line.charCount,
            ),
            line.lineText,
          );
          y += line.lineHeight;
        }
      }
    },
  );
}
