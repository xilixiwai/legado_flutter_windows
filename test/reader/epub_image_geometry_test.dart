import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:flutter/material.dart';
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
