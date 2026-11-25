import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/providers/tts_provider.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';
import 'package:legado_windows/ui/reader/painter/text_page_painter.dart';
import 'package:legado_windows/ui/reader/read_view.dart';
import 'package:legado_windows/utils/text_sanitizer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final styled in [false, true]) {
    test('分页和复制保留完整Unicode字符 styled=$styled', () {
      final text = '开𠀀😀English𠮷🧪单词，结尾。' * 9;
      final raw = styled ? EpubParagraphMarker.encode('justify', text) : text;
      final provider = PageProvider(
        config: const ReadConfig(
          fontSize: 20,
          enableIndent: false,
          paragraphSpacing: 0,
          pagePaddingHorizontal: 10,
          pagePaddingVertical: 10,
        ),
        pageWidth: 113,
        pageHeight: 110,
      );
      final pages = provider.paginate(content: raw, chapterIndex: 0);
      final lines = pages.expand((page) => page.lines).toList();
      expect(pages.length, greaterThan(2));
      expect(lines.map((line) => line.plainText).join(), text);
      final visible = displayTextForSearch(raw);
      for (final line in lines) {
        var utf16Offset = 0;
        for (var i = 0; i < line.chars.length; i++) {
          final char = line.chars[i];
          expect(TextSanitizer.wellFormedUtf16(char.char), char.char);
          expect(line.plainTextRange(i, i + 1), char.char);
          expect(line.utf16OffsetForChar(i), utf16Offset);
          expect(line.charIndexForUtf16(utf16Offset), i);
          if (char.char.length == 2) {
            expect(line.charIndexForUtf16(utf16Offset + 1), i);
            expect(
              line.charIndexForUtf16(utf16Offset + 1, roundUp: true),
              i + 1,
            );
          }
          utf16Offset += char.char.length;
        }
        expect(line.utf16OffsetForChar(line.charCount), line.lineText.length);
        expect(
          visible.substring(
            line.startOffset,
            line.startOffset + line.lineText.length,
          ),
          line.lineText,
        );
        expect(line.lineWidth, lessThanOrEqualTo(provider.contentWidth + .001));
      }
    });
  }

  test('章节标题换行不拆扩展汉字和emoji', () {
    const title = '𠀀😀𠮷🧪𠀀😀𠮷🧪章节标题';
    final lines =
        PageProvider(
              config: const ReadConfig(enableIndent: false),
              pageWidth: 150,
              pageHeight: 500,
            )
            .paginate(content: '正文', chapterIndex: 0, chapterTitle: title)
            .expand((page) => page.lines)
            .where((line) => line.isTitle)
            .toList();
    expect(lines.map((line) => line.lineText).join(), title);
    for (final char in lines.expand((line) => line.chars)) {
      expect(TextSanitizer.wellFormedUtf16(char.char), char.char);
    }
  });

  test('在线听书长句分段不切开代理对', () {
    final text = '${'文' * 199}𠀀😀${'字' * 219}𠮷🧪${'尾' * 80}';
    final segments = TtsProvider.splitOnlineTtsSegmentsForTesting(text);
    expect(segments.length, greaterThan(2));
    expect(segments.join(), text);
    for (final segment in segments) {
      expect(TextSanitizer.wellFormedUtf16(segment), segment);
      expect(segment.length, lessThanOrEqualTo(220));
    }
  });

  test('Unicode脚注及后续正文保持样式和UTF16坐标', () {
    const target = 'chapter.xhtml#note';
    final raw = EpubParagraphMarker.encode(
      'left',
      '甲𠀀${EpubLinkMarker.encodeOpen(target, superscript: true)}'
          '𠮷😀${EpubLinkMarker.close}乙🧪尾',
    );
    final lines = PageProvider(
      config: const ReadConfig(enableIndent: false),
      pageWidth: 350,
      pageHeight: 300,
    ).paginate(content: raw, chapterIndex: 0).expand((p) => p.lines).toList();
    expect(lines.map((line) => line.lineText).join(), '甲𠀀𠮷😀乙🧪尾');
    final notes = lines
        .expand((line) => line.chars)
        .where((char) => char.isSuperscript);
    expect(notes.map((char) => char.char).join(), '𠮷😀');
    expect(notes.every((char) => char.linkTarget == target), isTrue);
  });

  for (final mode in ['plain', 'styled', 'justify']) {
    testWidgets('Unicode之后的搜索高亮和复制范围正确 mode=$mode', (tester) async {
      final styled = mode == 'styled';
      final justify = mode == 'justify';
      final text =
          'A𠀀😀B C𠮷🧪D${justify ? ' following words cross several lines' * 3 : ''}';
      final config = ReadConfig(
        fontSize: 20,
        enableIndent: false,
        enableJustify: justify,
        pagePaddingHorizontal: 20,
        pagePaddingVertical: 20,
      );
      final raw = styled ? EpubParagraphMarker.encode('left', text) : text;
      final page = PageProvider(
        config: config,
        pageWidth: 400,
        pageHeight: 200,
      ).paginate(content: raw, chapterIndex: 0).first;
      final line = page.lines.first;
      if (justify) expect(line.isParagraphEnd, isFalse);
      final keywordOffset = displayTextForSearch(raw).indexOf('B C');
      final xs = line.characterLefts(360, justify: justify);
      final left = line.leftInPage(400, 20);
      final top = 20 + line.topSpacing;
      await tester.runAsync(() async {
        Future<ByteData> paint(bool highlight) async {
          final recorder = ui.PictureRecorder();
          TextPagePainter(
            page: page,
            config: config,
            searchKeyword: highlight ? 'B C' : null,
            searchHitStartOffset: highlight ? keywordOffset : null,
            searchHitEndOffset: highlight ? keywordOffset + 3 : null,
          ).paint(Canvas(recorder), const Size(400, 200));
          final picture = recorder.endRecording();
          final image = await picture.toImage(400, 200);
          final data = (await image.toByteData())!;
          image.dispose();
          picture.dispose();
          return data;
        }

        final before = await paint(false), after = await paint(true);
        var changed = 0;
        for (var y = 0; y < 200; y++) {
          for (var x = 0; x < 400; x++) {
            final at = (y * 400 + x) * 4;
            if (before.getUint32(at) == after.getUint32(at)) continue;
            changed++;
            expect(x, greaterThanOrEqualTo((left + xs[3]).floor() - 1));
            expect(
              x,
              lessThanOrEqualTo((left + line.characterRight(5, xs)).ceil() + 1),
            );
            expect(y, greaterThanOrEqualTo(top.floor()));
            expect(y, lessThanOrEqualTo((top + line.lineHeight).ceil()));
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
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 400,
                height: 200,
                child: ReadView(page: page, config: config),
              ),
            ),
          ),
        ),
      );
      final origin = tester.getTopLeft(find.byType(ReadView));
      final gesture = await tester.startGesture(
        origin + Offset(left + xs[1] + 1, top + line.lineHeight / 2),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 280)),
      );
      await tester.pump();
      await gesture.moveTo(
        origin +
            Offset(
              left + line.characterRight(5, xs) - 1,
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
      expect(copied, '𠀀😀B C');
    });
  }
}
