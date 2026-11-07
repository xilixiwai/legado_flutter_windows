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
  pagePaddingHorizontal: 20,
  pagePaddingVertical: 20,
  paragraphSpacing: 0,
);
Future<ui.Image> sourceImage(int height) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, 100, height / 2),
    Paint()..color = Colors.red,
  );
  canvas.drawRect(
    Rect.fromLTWH(0, height / 2, 100, height / 2),
    Paint()..color = Colors.blue,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(100, height);
  picture.dispose();
  return image;
}

Future<ByteData> paintPage(TextPage page, ui.Image image, Size size) async {
  final recorder = ui.PictureRecorder();
  TextPagePainter(
    page: page,
    config: config,
    inlineImages: {'test-image': image},
  ).paint(Canvas(recorder), size);
  final picture = recorder.endRecording();
  final output = await picture.toImage(size.width.toInt(), size.height.toInt());
  final bytes = (await output.toByteData())!;
  output.dispose();
  picture.dispose();
  return bytes;
}

void main() {
  for (final alignment in ['left', 'center', 'right', 'justify']) {
    testWidgets(
      'inline image $alignment uses shared painted, selected and clicked geometry',
      (tester) async {
        final cfg = config.copyWith(enableIndent: false);
        final marker = EpubImageMarker.encodeInline(
          const EpubImageMarker(
            path: 'test-image',
            width: 74,
            height: 61,
            style: EpubImageStyle(width: EpubHeadingLength(px: 17)),
          ),
        );
        final raw = EpubParagraphMarker.encode(
          alignment,
          'A B${EpubLinkMarker.encodeOpen('a#inline')}$marker${EpubLinkMarker.close} C D',
        );
        final original = PageProvider(
          config: cfg,
          pageWidth: 400,
          pageHeight: 200,
        ).paginate(content: raw, chapterIndex: 0).single;
        final line = original.lines.single.copyWith(isParagraphEnd: false);
        final page = original.copyWith(lines: [line]);
        final index = line.chars.indexWhere((c) => c.inlineImage != null);
        final positions = line.characterLefts(360);
        final originInPage = Offset(
          line.leftInPage(400, 20),
          20 + line.topSpacing,
        );
        final rect = line.characterRect(index, positions).shift(originInPage);
        expect(rect.size.width, 17);
        expect(rect.height, closeTo(17 * 61 / 74, 1e-9));
        expect(
          rect.bottom,
          closeTo(originInPage.dy + line.bodyBaseline!, 1e-9),
        );
        expect(line.plainTextRange(index, index + 1), '');
        expect(page.pageText, 'A B C D');
        expect(displayTextForSearch(raw), contains('A B\u2060 C D'));
        expect(displayTextForSearch(raw), isNot(contains('test-image')));
        final source = (await tester.runAsync(() => sourceImage(82)))!;
        await tester.runAsync(() async {
          Future<ByteData> render({
            bool missing = false,
            bool highlight = false,
          }) async {
            final recorder = ui.PictureRecorder();
            TextPagePainter(
              page: page,
              config: cfg,
              inlineImages: missing ? {} : {'test-image': source},
              searchKeyword: highlight ? 'C D' : null,
            ).paint(Canvas(recorder), const Size(400, 200));
            final picture = recorder.endRecording(),
                image = await picture.toImage(400, 200);
            final bytes = (await image.toByteData())!;
            image.dispose();
            picture.dispose();
            return bytes;
          }

          final painted = await render(),
              missing = await render(missing: true),
              highlighted = await render(highlight: true);
          int rgb(ByteData b, int x, int y) =>
              b.getUint32((y * 400 + x) * 4) >> 8;
          expect(
            rgb(painted, rect.center.dx.floor(), (rect.top + 2).ceil()),
            0xF44336,
          );
          expect(
            rgb(painted, rect.center.dx.floor(), (rect.bottom - 2).floor()),
            0x2196F3,
          );
          var imagePixels = 0, highlightPixels = 0;
          final searchRects = [
            for (var i = index + 2; i < line.chars.length; i++)
              line.characterRect(i, positions).shift(originInPage),
          ];
          for (var y = 0; y < 200; y++) {
            for (var x = 0; x < 400; x++) {
              final point = Offset(x.toDouble(), y.toDouble());
              if (rgb(painted, x, y) != rgb(missing, x, y)) {
                imagePixels++;
                expect(rect.inflate(1).contains(point), isTrue);
              }
              if (rgb(painted, x, y) != rgb(highlighted, x, y)) {
                highlightPixels++;
                expect(
                  searchRects.any((r) => r.inflate(1).contains(point)),
                  isTrue,
                );
              }
            }
          }
          expect(imagePixels, greaterThan(0));
          expect(highlightPixels, greaterThan(0));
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
                    config: cfg,
                    inlineImages: {'test-image': source},
                    onLinkTap: (s) => target = s,
                  ),
                ),
              ),
            ),
          ),
        );
        final origin = tester.getTopLeft(find.byType(ReadView));
        for (final point in [
          rect.center,
          rect.topLeft + const Offset(.5, .5),
          rect.bottomRight - const Offset(.5, .5),
        ]) {
          target = null;
          await tester.tapAt(origin + point);
          expect(target, 'a#inline');
        }
        for (final point in [
          Offset(rect.left - .5, rect.center.dy),
          Offset(rect.right + .5, rect.center.dy),
          Offset(rect.center.dx, rect.top - .5),
        ]) {
          target = null;
          await tester.tapAt(origin + point);
          expect(target, isNull);
        }
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String;
            }
            return null;
          },
        );
        final first = line.characterRect(0, positions).shift(originInPage);
        final last = line
            .characterRect(line.chars.length - 1, positions)
            .shift(originInPage);
        final gesture = await tester.startGesture(
          origin + Offset(first.left + 1, first.center.dy),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 280)),
        );
        await tester.pump();
        await gesture.moveTo(origin + Offset(last.right - 1, last.center.dy));
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.moveBy(const Offset(1, 1));
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.up();
        await tester.pump();
        await tester.tap(find.byIcon(Icons.copy));
        await tester.pump();
        expect(copied, 'A B C D');
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
        await tester.pumpWidget(const SizedBox());
        source.dispose();
      },
    );
  }
  for (final (alignment, x) in [
    ('left', 60.0),
    ('center', 130.0),
    ('right', 200.0),
  ]) {
    testWidgets(
      'block image $alignment measurement, pixels and pointer bounds agree inside paragraph region',
      (tester) async {
        final marker = EpubParagraphMarker.encode(
          alignment,
          EpubImageMarker.encode(
            path: 'test-image',
            width: 100,
            height: 200,
            style: const EpubImageStyle(width: EpubHeadingLength(px: 60)),
          ),
          paragraph: const EpubParagraphStyle(
            left: EpubParagraphLength(em: 2),
            right: EpubParagraphLength(em: 1),
            before: [EpubParagraphLength(px: 10)],
          ),
        );
        final raw =
            '${EpubLinkMarker.encodeOpen('a.xhtml#target')}$marker${EpubLinkMarker.close}';
        final page = PageProvider(
          config: config,
          pageWidth: 300,
          pageHeight: 200,
        ).paginate(content: raw, chapterIndex: 0).single;
        final line = page.lines.single;
        expect(line.imageRect(300, 20, 30), Rect.fromLTWH(x, 30, 60, 120));
        expect(line.lineHeight, 120);
        expect(line.imageLinkTarget, 'a.xhtml#target');
        final image = await tester.runAsync(() => sourceImage(200));
        final bytes = (await tester.runAsync(
          () => paintPage(page, image!, const Size(300, 200)),
        ))!;
        int rgb(int px, int py) => bytes.getUint32((py * 300 + px) * 4) >> 8;
        expect(rgb(x.toInt() + 30, 50), 0xF44336);
        expect(rgb(x.toInt() + 30, 130), 0x2196F3);
        expect(rgb(x.toInt() - 1, 50), isNot(0xF44336));
        expect(rgb(x.toInt() + 60, 50), isNot(0xF44336));
        String? target;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 300,
                  height: 200,
                  child: ReadView(
                    page: page,
                    config: config,
                    inlineImages: {'test-image': image!},
                    onLinkTap: (s) => target = s,
                  ),
                ),
              ),
            ),
          ),
        );
        final origin = tester.getTopLeft(find.byType(ReadView));
        for (final p in [
          Offset(x + .5, 30.5),
          Offset(x + 59.5, 149.5),
          Offset(x + 30, 90),
        ]) {
          target = null;
          await tester.tapAt(origin + p);
          expect(target, 'a.xhtml#target');
        }
        for (final p in [
          Offset(x - .5, 60),
          Offset(x + 60.5, 60),
          Offset(x + 30, 29),
          Offset(x + 30, 151),
        ]) {
          target = null;
          await tester.tapAt(origin + p);
          expect(target, isNull);
        }
        expect(displayTextForSearch(raw).contains('test-image'), isFalse);
        await tester.pumpWidget(const SizedBox());
        image.dispose();
      },
    );
  }
  testWidgets(
    'scaled long-image fragments retain source sequence, last pixels and link target',
    (tester) async {
      final raw =
          '${EpubLinkMarker.encodeOpen('a#long')}${EpubParagraphMarker.encode(
            'center',
            EpubImageMarker.encode(
              path: 'test-image',
              width: 100,
              height: 601,
              style: const EpubImageStyle(width: EpubHeadingLength(px: 50)),
            ),
            paragraph: const EpubParagraphStyle(before: [EpubParagraphLength(px: 10)]),
          )}${EpubLinkMarker.close}';
      final pages = PageProvider(
        config: config,
        pageWidth: 300,
        pageHeight: 160,
      ).paginate(content: raw, chapterIndex: 0);
      expect(pages, hasLength(3));
      final lines = pages.expand((p) => p.lines).toList();
      expect(lines.map((l) => l.imageHeight), [110, 120, 70.5]);
      expect(lines.map((l) => l.imageLinkTarget), everyElement('a#long'));
      var end = 0.0;
      for (final l in lines) {
        expect(l.imageSourceTop, closeTo(end, 1e-12));
        end += l.imageSourceHeight;
      }
      expect(end, 1);
      final image = await tester.runAsync(() => sourceImage(601));
      final first = (await tester.runAsync(
        () => paintPage(pages.first, image!, const Size(300, 160)),
      ))!;
      final last = (await tester.runAsync(
        () => paintPage(pages.last, image!, const Size(300, 160)),
      ))!;
      expect(first.getUint32((35 * 300 + 150) * 4) >> 8, 0xF44336);
      expect(last.getUint32((89 * 300 + 150) * 4) >> 8, 0x2196F3);
      image!.dispose();
    },
  );
}
