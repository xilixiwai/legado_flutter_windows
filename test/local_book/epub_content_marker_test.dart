import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';

void main() {
  test('剥离 EPUB 排版标记后保留可见正文和换行', () {
    final content = [
      EpubParagraphMarker.encode(
        'left',
        '前文${EpubLinkMarker.encodeOpen('chapter.xhtml#fn1', superscript: true)}注${EpubLinkMarker.close}',
      ),
      EpubParagraphMarker.encode(
        'right',
        '${EpubAnchorMarker.encode('fn1', documentPath: 'chapter.xhtml')}脚注正文',
      ),
    ].join('\n');

    expect(EpubContentMarker.stripForDisplay(content), '前文注\n脚注正文');
  });

  test('搜索文本与分页文本保持相同的链接和锚点偏移', () {
    final content = [
      EpubParagraphMarker.encode(
        'left',
        '前文${EpubLinkMarker.encodeOpen('chapter.xhtml#fn1')}注${EpubLinkMarker.close}',
      ),
      EpubParagraphMarker.encode(
        'left',
        '${EpubAnchorMarker.encode('fn1', documentPath: 'chapter.xhtml')}约束正文',
      ),
    ].join('\n');

    expect(
      displayTextForSearch(content),
      '${EpubParagraphMarker.encode('left', '前文注')}\n'
      '${EpubParagraphMarker.encode('left', '约束正文')}',
    );
  });

  test('锚点路径允许包根目录前缀差异', () {
    expect(
      EpubAnchorMarker.matchesTarget(
        'OPS/text/part0004.html#3Q280-abc',
        'text/part0004.html#3Q280-abc',
      ),
      isTrue,
    );
  });
}
