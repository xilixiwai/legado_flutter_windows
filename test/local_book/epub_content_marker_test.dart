import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';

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
}
