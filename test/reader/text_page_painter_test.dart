import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/page_entities/text_char.dart';
import 'package:legado_windows/ui/reader/painter/text_page_painter.dart';

void main() {
  test('连续多位脚注编号合并为一个绘制单元', () {
    const target = 'OEBPS/chapter.xhtml#fn33';
    final runs = collectSuperscriptLinkRuns([
      TextChar.fromChar('。', width: 20, height: 20),
      TextChar.fromChar(
        '3',
        width: 10,
        height: 14,
        isLink: true,
        linkTarget: target,
        isSuperscript: true,
      ),
      TextChar.fromChar(
        '3',
        width: 10,
        height: 14,
        isLink: true,
        linkTarget: target,
        isSuperscript: true,
      ),
    ]);

    expect(runs, hasLength(1));
    expect(runs.single.text, '33');
    expect(runs.single.startX, 20);
    expect(runs.single.width, 20);
  });
}
