import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/page_entities/text_page.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';
import 'package:legado_windows/utils/path_utils.dart';
import '../local_book/epub_html_link_compatibility_test.dart' show makeEpub;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'source list scope spans styled paragraphs and pages but stops before sibling',
    () async {
      final dir = await Directory.systemTemp.createTemp('reference-range-');
      final previous = Directory.current;
      try {
        Directory.current = dir;
        PathUtils.init();
      } finally {
        Directory.current = previous;
      }
      final file = await makeEpub(
        dir,
        extraDocuments: {
          'Text/part0023.xhtml':
              '<body><p>读者<a href="references.xhtml#note">1</a>'
              '<a href="references.xhtml#note">同一目标</a></p></body>',
          'Text/references.xhtml':
              '<body><ol><li id="note"><p id="first">'
              '<span>编号和<strong>目标正文</strong>分属节点。</span></p>'
              '<p><em>后续说明含有斜体。</em>这一段必须继续着色，'
              '并且保留原有字符位置、换行与段落边界。</p></li>'
              '<li id="next"><p>相邻条目不能着色。</p></li></ol></body>',
        },
      );
      try {
        final parser = EpubParser();
        final parsed = await parser.parse(file);
        final chapter = parsed.chapters.last;
        final raw = parsed.fullContent.substring(
          chapter.startIndex,
          chapter.endIndex,
        );
        final original = PageProvider(
          config: const ReadConfig(fontSize: 20, enableIndent: false),
          pageWidth: 210,
          pageHeight: 120,
        ).paginate(content: raw, chapterIndex: 1, chapterTitle: '');
        const target = 'OEBPS/Text/references.xhtml#note';
        final listId = await parser.listItemForAnchor(file, target);
        expect(listId, 'OEBPS/Text/references.xhtml#li0');
        final pages = TextPage.withReferenceHighlight(
          original,
          target,
          listItemId: listId,
        );
        final painted = [
          for (final p in pages)
            if (p.highlightRangeForTarget(target) case final r?)
              ...p.lines.sublist(r.start, r.end),
        ];
        final expected = [
          for (final p in original)
            for (final l in p.lines)
              if (l.listItem?.id == listId) l,
        ];
        expect(painted, orderedEquals(expected));
        expect(
          pages.where((p) => p.anchorHighlightRanges.isNotEmpty).length,
          greaterThan(1),
        );
        expect(
          pages.where((p) => p.anchorLineForTarget(target) != null).length,
          1,
        );
        expect(painted.first.listMarker, isNotNull);
        for (var i = 0; i < pages.length; i++) {
          expect(identical(pages[i].lines, original[i].lines), isTrue);
          expect(pages[i].startOffset, original[i].startOffset);
        }
        // An id on the first paragraph is not an id on the containing li.
        const paragraphTarget = 'OEBPS/Text/references.xhtml#first';
        expect(await parser.listItemForAnchor(file, paragraphTarget), isNull);
        final normal = TextPage.withReferenceHighlight(
          original,
          paragraphTarget,
        );
        final normalLines = [
          for (final p in normal)
            if (p.highlightRangeForTarget(paragraphTarget) case final r?)
              ...p.lines.sublist(r.start, r.end),
        ];
        expect(normalLines.last.isParagraphEnd, isTrue);
        expect(
          normalLines.map((l) => l.lineText).join(),
          isNot(contains('后续说明')),
        );
        expect(normalLines.length, lessThan(painted.length));
        expect(
          await parser.listItemForAnchor(
            file,
            'OEBPS/Text/references.xhtml#missing',
          ),
          isNull,
        );
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
}
