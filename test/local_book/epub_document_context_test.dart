import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_document_context.dart';

void main() {
  test('TOC view retains ancestors and excludes end and ancestor anchors', () {
    final context = EpubDocumentContext(
      'a.xhtml',
      '<html class="root"><body id="body" class="book" style="text-align:justify">'
          '<section id="ancestor" class="outer"><p id="a">same</p>'
          '<p id="b">same</p><p id="c">end</p></section></body></html>',
    );
    final doc = context.document;
    final b = doc.getElementById('b')!;
    final range = context.range(startId: 'b', endId: 'c');
    expect(range.includes(b), isTrue);
    expect(range.includes(b.nodes.single), isTrue);
    expect(range.includes(doc.getElementById('a')!), isFalse);
    expect(range.includes(doc.getElementById('c')!), isFalse);
    expect(range.includes(b.parent!), isFalse);
    expect(range.intersects(b.parent!), isTrue);
    expect(b.parent!.classes, contains('outer'));
    expect(doc.body!.classes, contains('book'));
    expect(doc.body!.attributes['style'], 'text-align:justify');
    expect(doc.documentElement!.classes, contains('root'));
  });

  test('body boundaries, named anchors and malformed ranges are explicit', () {
    final context = EpubDocumentContext(
      'a',
      '<body id="root"><a name="first"></a><p id="last">text</p></body>',
    );
    expect(context.range(endId: 'root').isEmpty, isTrue);
    expect(
      context.range(startId: 'root').includes(context.document.body!),
      isTrue,
    );
    expect(context.range(startId: 'first', endId: 'last').isEmpty, isFalse);
    expect(context.range(startId: 'last', endId: 'last').isEmpty, isTrue);
    expect(() => context.range(startId: 'absent'), throwsFormatException);
    expect(
      () => context.range(startId: 'last', endId: 'first'),
      throwsFormatException,
    );
  });

  test('duplicate ids choose first and document trees never share nodes', () {
    final a = EpubDocumentContext('a', '<p id="x">one</p><p id="x">two</p>');
    final b = EpubDocumentContext('b', '<p id="x">three</p>');
    expect(a.diagnostics, contains('duplicate-anchor: x'));
    expect(
      a.range(startId: 'x').includes(a.document.querySelector('p')!),
      isTrue,
    );
    expect(a.range().includes(b.document.body!), isFalse);
  });
}
