import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/page_entities/text_page.dart';
import 'package:legado_windows/ui/reader/painter/text_page_painter.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';
import 'package:legado_windows/ui/reader/read_view.dart';

const config = ReadConfig(
  fontSize: 20,
  fontFamily: 'Ahem',
  pagePaddingHorizontal: 20,
  pagePaddingVertical: 20,
  enableIndent: false,
  enableJustify: false,
  paragraphSpacing: 0,
);
List<TextPage> pages(
  String text, {
  double width = 140,
  double height = 300,
  ReadConfig cfg = config,
}) => PageProvider(
  config: cfg,
  pageWidth: width,
  pageHeight: height,
).paginate(content: text, chapterIndex: 0);
String epub(String text) => EpubParagraphMarker.encode('left', text);
void boundedAndComplete(List<TextPage> result, String source) {
  final lines = result.expand((p) => p.lines).toList();
  expect(lines.map((l) => l.lineText).join(), source);
  for (final page in result) {
    for (final line in page.lines) {
      expect(
        line.lineWidth,
        lessThanOrEqualTo((line.layoutWidth ?? page.pageWidth - 40) + 1e-6),
      );
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final format in ['txt', 'online', 'epub']) {
    String wrap(String s) => format == 'epub'
        ? epub(s)
        : format == 'online'
        ? '<b>$s</b>'
        : s;
    test('$format moves a whole word off a partly occupied line', () {
      const text = '中文 abcd';
      final result = pages(wrap(text));
      boundedAndComplete(result, text);
      expect(result.first.lines.map((l) => l.lineText), ['中文 ', 'abcd']);
      final search = displayTextForSearch(wrap(text));
      for (final l in result.expand((p) => p.lines)) {
        expect(
          search.substring(l.startOffset, l.startOffset + l.lineText.length),
          l.lineText,
        );
      }
    });
    test(
      '$format preserves exact-width words and splits oversized runs across pages',
      () {
        for (final word in [
          'abcd',
          'abcde',
          'abcdef',
          'A' * 81,
          '1234567890' * 9,
        ]) {
          final result = pages(wrap(word), height: 120);
          boundedAndComplete(result, word);
          if (word.length <= 5) expect(result.single.lines.length, 1);
          if (word.length > 20) expect(result.length, greaterThan(1));
        }
      },
    );
  }
  test('URL separators are ordinary characters, without creating links', () {
    const text =
        '中文 https://www.who.int/news/item/29-04-2019-new-report-calls-for-urgent-action 尾文';
    final result = pages(epub(text), height: 120);
    boundedAndComplete(result, text);
    expect(
      result.expand((p) => p.lines).expand((l) => l.chars).any((c) => c.isLink),
      isFalse,
    );
  });
  test(
    'Chinese breaks and punctuation retain legal boundaries when possible',
    () {
      const text = '甲乙丙丁戊己庚辛壬癸';
      expect(pages(text).single.lines.map((l) => l.lineText), [
        '甲乙丙丁戊',
        '己庚辛壬癸',
      ]);
      for (final mixed in [
        '甲乙丙丁戊，己庚',
        '甲乙丙丁（abc）尾',
        '甲乙 abcde，尾',
        '，，，，，，，，，，',
      ]) {
        final result = pages(epub(mixed));
        boundedAndComplete(result, mixed);
        if (mixed != '，，，，，，，，，，') {
          for (final l in result.expand((p) => p.lines)) {
            expect(l.lineText.startsWith('，'), isFalse);
            expect(l.lineText.endsWith('（'), isFalse);
          }
        }
      }
    },
  );
  test(
    'indentation is applied once, including narrower hanging continuation lines',
    () {
      final plain = pages(
        'abcdefghijk',
        cfg: config.copyWith(enableIndent: true),
      );
      boundedAndComplete(plain, '　　abcdefghijk');
      expect(
        plain
            .expand((p) => p.lines)
            .skip(1)
            .any((l) => l.lineText.startsWith('　')),
        isFalse,
      );
      final raw = EpubParagraphMarker.encode(
        'right',
        '甲abcdefghijk尾',
        paragraph: const EpubParagraphStyle(
          left: EpubParagraphLength(em: 1),
          indent: EpubParagraphLength(em: -1),
        ),
      );
      final result = pages(
        raw,
        cfg: config.copyWith(indentSource: ParagraphStyleSource.automatic),
      );
      boundedAndComplete(result, '甲abcdefghijk尾');
      expect(result.first.lines.first.leftInset, 0);
      expect(result.first.lines[1].leftInset, 20);
    },
  );
  test('reflow retains bold italic scripts and link styles across a word', () {
    const script = EpubScript(
      fontSize: EpubHeadingLength(em: .75),
      shift: EpubBaselineShift(em: .35),
    );
    final raw = epub(
      '甲乙 ${EpubLinkMarker.encodeOpen('a#x')}'
      '${EpubEmphasisMarker.encode(const EpubEmphasis(weight: 800, italic: true), 'AB')}'
      '${EpubScriptMarker.encode(script, 'CDEFGHIJKLMNOP')}${EpubLinkMarker.close}尾',
    );
    final result = pages(raw, height: 120);
    boundedAndComplete(result, '甲乙 ABCDEFGHIJKLMNOP尾');
    final chars = result.expand((p) => p.lines).expand((l) => l.chars).toList();
    expect(chars.where((c) => c.linkTarget == 'a#x').length, 16);
    expect(chars.firstWhere((c) => c.char == 'A').epubEmphasis!.weight, 800);
    expect(chars.firstWhere((c) => c.char == 'B').epubEmphasis!.italic, isTrue);
    expect(chars.firstWhere((c) => c.char == 'C').baselineShift, 7);
    expect(chars.firstWhere((c) => c.char == 'C').bodyFontSize, 15);
  });
  test(
    'a search hit spanning pages highlights every visible continuation',
    () async {
      final word = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ' * 3;
      for (final format in ['txt', 'online', 'epub']) {
        final text = '甲 $word 尾';
        final raw = format == 'epub'
            ? epub(text)
            : format == 'online'
            ? '<b>$text</b>'
            : text;
        // Ahem fills its glyph box. Spacing leaves visible background pixels
        // so the raster comparison can check each highlighted character.
        final cfg = config.copyWith(
          enableJustify: true,
          enableIndent: true,
          letterSpacing: 2,
        );
        final result = pages(raw, width: 200, height: 120, cfg: cfg);
        boundedAndComplete(result, '　　$text');
        expect(result.length, greaterThan(2));
        final at = displayTextForSearch(raw).indexOf(word);
        for (final page in result) {
          final rects = <Rect>[];
          var top = 20.0;
          for (final line in page.lines) {
            top += line.topSpacing;
            final indent = line.lineText.startsWith('　　') ? 2 : 0;
            final xs = line.characterLefts(160, justify: !line.isEpubStyled);
            for (var i = indent; i < line.chars.length; i++) {
              final offset = line.startOffset + i - indent;
              if (offset >= at && offset < at + word.length) {
                rects.add(line.characterRect(i, xs).shift(Offset(20, top)));
              }
            }
            top += line.lineHeight;
          }
          Future<ByteData> paint(bool highlight) async {
            final recorder = ui.PictureRecorder();
            TextPagePainter(
              page: page,
              config: cfg,
              searchKeyword: highlight ? word : null,
              searchHitStartOffset: highlight ? at : null,
              searchHitEndOffset: highlight ? at + word.length : null,
            ).paint(Canvas(recorder), const Size(200, 120));
            final picture = recorder.endRecording();
            final image = await picture.toImage(200, 120);
            final bytes = (await image.toByteData())!;
            image.dispose();
            picture.dispose();
            return bytes;
          }

          final before = await paint(false), after = await paint(true);
          final touched = <int>{};
          for (var y = 0; y < 120; y++) {
            for (var x = 0; x < 200; x++) {
              final n = (y * 200 + x) * 4;
              if (before.getUint32(n) == after.getUint32(n)) continue;
              final index = rects.indexWhere(
                (r) =>
                    r.inflate(1).contains(Offset(x.toDouble(), y.toDouble())),
              );
              expect(index, greaterThanOrEqualTo(0));
              touched.add(index);
            }
          }
          expect(
            touched.length,
            rects.length,
            reason: '$format page ${page.pageIndex}',
          );
        }
      }
    },
  );
  for (final alignment in [
    'left',
    'center',
    'right',
    'justify',
    'txt',
    'online',
  ]) {
    testWidgets(
      'wrapped $alignment links, highlights and drag copy use final geometry',
      (tester) async {
        const word = 'XY ABCDEFGHIJKLMNO';
        final plain = alignment == 'txt' || alignment == 'online';
        final cfg = config.copyWith(enableJustify: plain);
        final raw = plain
            ? '${alignment == 'online' ? '<b>甲乙</b>' : '甲乙'} '
                  '${EpubLinkMarker.encodeOpen('a#word')}$word${EpubLinkMarker.close} 尾文'
            : EpubParagraphMarker.encode(
                alignment,
                '甲乙 ${EpubLinkMarker.encodeOpen('a#word')}'
                '${EpubEmphasisMarker.encode(const EpubEmphasis(weight: 700, italic: true), word)}'
                '${EpubLinkMarker.close} 尾文',
              );
        const size = Size(200, 300);
        final page = pages(raw, width: size.width, cfg: cfg).single;
        boundedAndComplete([page], '甲乙 $word 尾文');
        String? target;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: size.width,
                  height: size.height,
                  child: ReadView(
                    page: page,
                    config: cfg,
                    onLinkTap: (s) => target = s,
                  ),
                ),
              ),
            ),
          ),
        );
        final origin = tester.getTopLeft(find.byType(ReadView));
        final rects = <Rect>[];
        var top = 20.0;
        for (final line in page.lines) {
          top += line.topSpacing;
          // Independently compute plain justification, including expanded spaces.
          var cursor = 0.0;
          final spaces = line.chars.where((c) => c.isSpace).length;
          final extra = plain && !line.isParagraphEnd && spaces > 0
              ? (160 - line.lineWidth) / spaces
              : 0.0;
          final xs = plain
              ? [
                  for (final c in line.chars)
                    (() {
                      final x = cursor;
                      cursor += c.width + (c.isSpace ? extra : 0);
                      return x;
                    })(),
                ]
              : line.characterLefts(160);
          final left = line.leftInPage(200, 20);
          for (var i = 0; i < line.chars.length; i++) {
            if (line.chars[i].linkTarget != 'a#word') continue;
            final rect = line.characterRect(i, xs).shift(Offset(left, top));
            rects.add(rect);
            target = null;
            await tester.tapAt(origin + rect.center);
            expect(target, 'a#word');
          }
          top += line.lineHeight;
        }
        final search = displayTextForSearch(raw),
            at = displayTextForSearch(raw).indexOf(word);
        expect(search.substring(at, at + word.length), word);
        await tester.runAsync(() async {
          Future<ByteData> paint(bool highlight) async {
            final recorder = ui.PictureRecorder();
            TextPagePainter(
              page: page,
              config: cfg,
              searchKeyword: highlight ? word : null,
              searchHitStartOffset: highlight ? at : null,
              searchHitEndOffset: highlight ? at + word.length : null,
            ).paint(Canvas(recorder), size);
            final picture = recorder.endRecording();
            final image = await picture.toImage(200, 300);
            final bytes = (await image.toByteData())!;
            image.dispose();
            picture.dispose();
            return bytes;
          }

          final before = await paint(false), after = await paint(true);
          var changed = 0;
          for (var y = 0; y < 300; y++) {
            for (var x = 0; x < 200; x++) {
              final n = (y * 200 + x) * 4;
              if (before.getUint32(n) == after.getUint32(n)) continue;
              changed++;
              expect(
                rects.any(
                  (r) =>
                      r.inflate(1).contains(Offset(x.toDouble(), y.toDouble())),
                ),
                isTrue,
              );
            }
          }
          expect(changed, greaterThan(0));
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
        final drag = await tester.startGesture(
          origin + Offset(rects.first.left + 1, rects.first.center.dy),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 280)),
        );
        await tester.pump();
        await drag.moveTo(
          origin + Offset(rects.last.right - 1, rects.last.center.dy),
        );
        await tester.pump(const Duration(milliseconds: 16));
        await drag.moveBy(const Offset(1, 1));
        await tester.pump(const Duration(milliseconds: 16));
        await drag.up();
        await tester.pump();
        expect(find.byIcon(Icons.copy), findsOneWidget);
        await tester.tap(find.byIcon(Icons.copy));
        await tester.pump();
        expect(copied?.replaceAll('\n', ''), word);
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
