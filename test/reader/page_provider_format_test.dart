import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';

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

  test('长章节标题按正文区域宽度换行并保持左对齐数据', () {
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
}
