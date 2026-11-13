import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_document_context.dart';
import 'package:legado_windows/model/local_book/epub_style_resolver.dart';

void main() {
  test('共享ZIP索引保留相对CSS路径和每个文档的层叠、内联及计算值隔离', () {
    final archive = Archive()
      ..addFile(
        ArchiveFile.string(
          'a/style.css',
          '@import "../common.css"; p {text-align:right}',
        ),
      )
      ..addFile(
        ArchiveFile.string(
          'b/style.css',
          'p {text-align:center;font-weight:400}',
        ),
      )
      ..addFile(ArchiveFile.string('common.css', 'p {font-weight:700}'));
    final index = EpubResourceIndex(archive);
    for (final (path, css, expected) in [
      ('a/book.xhtml', '', ('right', 700)),
      ('b/book.xhtml', '', ('center', 400)),
      ('a/another.xhtml', 'style="text-align:left"', ('left', 700)),
    ]) {
      final context = EpubDocumentContext(
        path,
        '<html><head><link rel="stylesheet" href="style.css"/></head>'
        '<body><p id="x" $css>text</p></body></html>',
      );
      final ordinary = EpubStyleResolver(context, archive);
      final shared = EpubStyleResolver(context, archive, resourceIndex: index);
      final node = context.document.getElementById('x')!;
      final a = ordinary.computedStyleFor(node);
      final b = shared.computedStyleFor(node);
      expect((b.textAlign, b.emphasis.weight), expected);
      expect(
        (b.textAlign, b.emphasis.weight),
        (a.textAlign, a.emphasis.weight),
      );
      expect(shared.loadedSources, ordinary.loadedSources);
      expect(shared.diagnostics, ordinary.diagnostics);
    }
  });

  test('共享索引仍拒绝规范化后歧义路径且不能用于其他archive', () {
    final archive = Archive()
      ..addFile(ArchiveFile.string('a/style.css', 'p{text-align:right}'))
      ..addFile(ArchiveFile.string('a/../a/style.css', 'p{text-align:center}'));
    final context = EpubDocumentContext(
      'a/book.xhtml',
      '<html><head><link rel="stylesheet" href="style.css"/></head>'
          '<body><p id="x">text</p></body></html>',
    );
    final index = EpubResourceIndex(archive);
    final ordinary = EpubStyleResolver(context, archive);
    final shared = EpubStyleResolver(context, archive, resourceIndex: index);
    expect(shared.loadedSources, isEmpty);
    expect(shared.diagnostics, ordinary.diagnostics);
    expect(shared.diagnostics.single, contains('ambiguous'));
    expect(
      () => EpubStyleResolver(context, Archive(), resourceIndex: index),
      throwsArgumentError,
    );
  });
}
