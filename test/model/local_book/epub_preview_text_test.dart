import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_open_worker.dart';

void main() {
  test('EPUB预览截断不会拆开UTF-16代理对', () {
    final prefix = 'a' * (epubPreviewMaxUnits - 1);
    final text = '$prefix😀尾部';

    final preview = truncateEpubPreview(text);

    expect(preview, prefix);
    expect(preview.length, epubPreviewMaxUnits - 1);
  });

  test('EPUB预览截断不会保留不完整的内部标记', () {
    final prefix = 'x' * (epubPreviewMaxUnits - 8);
    final marker = '[[LEGADO_EPUB_ANCHOR|Text/chapter.xhtml#target]]';

    final preview = truncateEpubPreview('$prefix$marker正文尾部');

    expect(preview, prefix);
    expect(preview, isNot(contains('[[LEGADO_EPUB_')));
  });

  test('短正文与未跨截断边界的完整标记不改变', () {
    const shortText = '正文[[LEGADO_EPUB_ANCHOR|chapter.xhtml#target]]尾部';
    final preview = truncateEpubPreview(shortText);

    expect(preview, shortText);
    expect(
      truncateEpubPreview('z' * (epubPreviewMaxUnits + 1)).length,
      epubPreviewMaxUnits,
    );
  });
}
