import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/page_entities/text_line.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';
import 'package:legado_windows/ui/reader/painter/text_page_painter.dart';

void main() {
  test('正文段落最后一行不参与两端对齐', () {
    final provider = PageProvider(
      config: const ReadConfig(enableIndent: false, paragraphSpacing: 0),
      pageWidth: 180,
      pageHeight: 800,
    );

    final pages = provider.paginate(
      content: '这是一段需要换行显示的中文正文内容，用来验证中间行和末行的标记。\n\n下一段正文。',
      chapterIndex: 0,
      chapterTitle: '',
    );
    final bodyLines = pages
        .expand((page) => page.lines)
        .where((line) => !line.isTitle)
        .toList();
    final paragraphEndIndexes = [
      for (var i = 0; i < bodyLines.length; i++)
        if (bodyLines[i].isParagraphEnd) i,
    ];

    expect(bodyLines.length, greaterThan(2));
    expect(paragraphEndIndexes, hasLength(2));
    expect(paragraphEndIndexes.first, greaterThan(0));
    expect(bodyLines[paragraphEndIndexes.first - 1].isParagraphEnd, isFalse);
    expect(bodyLines[paragraphEndIndexes.first].isParagraphEnd, isTrue);
    expect(bodyLines[paragraphEndIndexes.last].isParagraphEnd, isTrue);
  });

  test('长章节标题按正文区域宽度换行', () {
    final provider = PageProvider(
      config: const ReadConfig(enableIndent: false, paragraphSpacing: 0),
      pageWidth: 180,
      pageHeight: 800,
    );
    final pages = provider.paginate(
      content: '正文',
      chapterIndex: 0,
      chapterTitle: '这是一个很长很长的章节标题，用来验证标题不会溢出页面',
    );
    final titleLines = pages
        .expand((page) => page.lines)
        .where((line) => line.isTitle)
        .toList();

    expect(titleLines.length, greaterThan(1));
    expect(
      titleLines.every(
        (line) => line.lineWidth <= provider.contentWidth + 0.001,
      ),
      isTrue,
    );
  });

  test('正文编号列表不会被误判为章节标题', () {
    final provider = PageProvider(
      config: const ReadConfig(enableIndent: false, paragraphSpacing: 0),
      pageWidth: 420,
      pageHeight: 800,
    );
    final pages = provider.paginate(
      content: '1. 较短的学习目标。\n2. 这是长度不同的第二条学习目标内容。\n第3节不是当前章节标题。',
      chapterIndex: 0,
      chapterTitle: '真正的章节标题',
    );
    final lines = pages.expand((page) => page.lines).toList();
    final titleLines = lines.where((line) => line.isTitle).toList();
    final bodyLines = lines.where((line) => !line.isTitle).toList();

    expect(titleLines.map((line) => line.lineText).join(), '真正的章节标题');
    expect(
      bodyLines.map((line) => line.lineText).join(),
      contains('1. 较短的学习目标。'),
    );
    expect(
      bodyLines.map((line) => line.lineText).join(),
      contains('第3节不是当前章节标题。'),
    );
  });

  test('EPUB 段落对齐标记会传递到分页行', () {
    final provider = PageProvider(
      config: const ReadConfig(enableIndent: false, paragraphSpacing: 0),
      pageWidth: 420,
      pageHeight: 800,
    );
    final pages = provider.paginate(
      content: [
        EpubParagraphMarker.encode('right', '右对齐段落'),
        EpubParagraphMarker.encode('center', '居中段落'),
        EpubParagraphMarker.encode('justify', '两端对齐段落'),
      ].join('\n'),
      chapterIndex: 0,
    );
    final lines = pages.expand((page) => page.lines).toList();

    expect(lines[0].alignment, TextLineAlignment.right);
    expect(lines[1].alignment, TextLineAlignment.center);
    expect(lines[2].alignment, TextLineAlignment.justify);
    expect(
      lines.map((line) => line.lineText).join(),
      isNot(contains('LEGADO_EPUB')),
    );
  });

  test('EPUB 脚注标记与正文同行并保留内部跳转锚点', () {
    const target = 'OEBPS/chapter1.xhtml#fn1';
    final provider = PageProvider(
      config: const ReadConfig(
        enableIndent: false,
        enableTextStyles: false,
        paragraphSpacing: 0,
      ),
      pageWidth: 420,
      pageHeight: 800,
    );
    final pages = provider.paginate(
      content: [
        EpubParagraphMarker.encode(
          'left',
          '正文内容${EpubLinkMarker.encodeOpen(target, superscript: true)}注${EpubLinkMarker.close}',
        ),
        EpubParagraphMarker.encode(
          'left',
          '${EpubAnchorMarker.encode('fn1', documentPath: 'OEBPS/chapter1.xhtml')}脚注正文',
        ),
      ].join('\n'),
      chapterIndex: 0,
    );
    final lines = pages.expand((page) => page.lines).toList();
    final noteLine = lines.firstWhere((line) => line.lineText.contains('正文内容'));
    final noteChar = noteLine.chars.firstWhere((char) => char.char == '注');

    expect(noteLine.lineText, contains('正文内容注'));
    expect(noteChar.isLink, isTrue);
    expect(noteChar.isSuperscript, isTrue);
    expect(noteChar.linkTarget, target);
    expect(pages.any((page) => page.anchorIds.contains(target)), isTrue);
    expect(
      lines.map((line) => line.lineText).join(),
      isNot(contains('LEGADO_EPUB')),
    );
  });

  test('EPUB 行内锚点会保留到目标段落所在页面', () {
    const target = 'OEBPS/chapter1.xhtml#inline-note';
    final provider = PageProvider(
      config: const ReadConfig(enableIndent: false, paragraphSpacing: 0),
      pageWidth: 420,
      pageHeight: 800,
    );
    final pages = provider.paginate(
      content: EpubParagraphMarker.encode(
        'left',
        '脚注前缀${EpubAnchorMarker.encode('inline-note', documentPath: 'OEBPS/chapter1.xhtml')}脚注正文',
      ),
      chapterIndex: 0,
    );

    expect(pages.any((page) => page.anchorIds.contains(target)), isTrue);
    expect(
      pages.expand((page) => page.lines).map((line) => line.lineText).join(),
      '脚注前缀脚注正文',
    );
  });

  test('EPUB 连续锚点不会丢失前一个 body 锚点', () {
    const bodyTarget = 'OEBPS/chapter.xhtml#body-root';
    const pageTarget = 'OEBPS/chapter.xhtml#page-1';
    final provider = PageProvider(
      config: const ReadConfig(enableIndent: false, paragraphSpacing: 0),
      pageWidth: 420,
      pageHeight: 800,
    );
    final pages = provider.paginate(
      content: [
        EpubParagraphMarker.encode(
          'left',
          EpubAnchorMarker.encode(
            'body-root',
            documentPath: 'OEBPS/chapter.xhtml',
          ),
        ),
        EpubParagraphMarker.encode(
          'center',
          '${EpubAnchorMarker.encode('page-1', documentPath: 'OEBPS/chapter.xhtml')}目标章节标题',
        ),
      ].join('\n'),
      chapterIndex: 0,
    );

    expect(pages.any((page) => page.anchorIds.contains(bodyTarget)), isTrue);
    expect(pages.any((page) => page.anchorIds.contains(pageTarget)), isTrue);
  });

  test('EPUB 脚注注号为后续正文预留间隔', () {
    final provider = PageProvider(
      config: const ReadConfig(enableIndent: false, paragraphSpacing: 0),
      pageWidth: 420,
      pageHeight: 800,
    );
    final pages = provider.paginate(
      content: EpubParagraphMarker.encode(
        'left',
        '前文${EpubLinkMarker.encodeOpen('OEBPS/chapter.xhtml#fn10', superscript: true)}10${EpubLinkMarker.close}后文',
      ),
      chapterIndex: 0,
    );

    final line = pages.single.lines.single;
    final markerRun = collectSuperscriptLinkRuns(line.chars).single;
    // 注号 run 的布局宽度应包含圆形标记和前后留白，而不是只使用
    // 隐藏上标字符本身的宽度。
    expect(markerRun.width, greaterThanOrEqualTo(19 * 0.72 + 1 + 2.5 + 3.5));
  });
}
