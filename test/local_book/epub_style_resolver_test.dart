import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_document_context.dart';
import 'package:legado_windows/model/local_book/epub_style_resolver.dart';

EpubStyleResolver resolve(String body, String css, {String head = ''}) =>
    EpubStyleResolver(
      EpubDocumentContext(
        'Text/a.xhtml',
        '<html><head><style>$css</style>$head</head><body>$body</body></html>',
      ),
      Archive(),
    );
String align(EpubStyleResolver r, String id) =>
    r.computedStyleFor(r.context.document.getElementById(id)!).markerAlignment;

void main() {
  group('limited display block identity', () {
    bool block(EpubStyleResolver r, String id) =>
        r.computedStyleFor(r.context.document.getElementById(id)!).isBlock;

    test('tag defaults survive and display does not inherit implicitly', () {
      final r = resolve(
        '<div id="parent"><span id="plain">x</span>'
            '<span id="block" class="block"><span id="child">y</span></span>'
            '<p id="p">z</p></div>',
        '.block{display:block;text-align:center}',
      );
      expect(block(r, 'parent'), isTrue);
      expect(block(r, 'p'), isTrue);
      expect(block(r, 'plain'), isFalse);
      expect(block(r, 'block'), isTrue);
      expect(block(r, 'child'), isFalse);
      expect(align(r, 'block'), 'center');
      expect(align(r, 'child'), 'center');
    });

    test('inline, initial, unset and explicit inherit override tag defaults', () {
      final r = resolve(
        '<div><span id="inherit" style="display:inherit">a</span>'
            '<p id="initial" style="display:initial">b</p>'
            '<p id="unset" style="display:unset">c</p>'
            '<p id="inline" style="display:inline">d</p></div>'
            '<span><span id="inheritInline" style="display:inherit">e</span></span>',
        '',
      );
      expect(block(r, 'inherit'), isTrue);
      for (final id in ['initial', 'unset', 'inline', 'inheritInline']) {
        expect(block(r, id), isFalse, reason: id);
      }
    });

    test('display uses important, specificity, inline and declaration order', () {
      final r = resolve(
        '<span id="specific" class="b">a</span>'
            '<span id="important" class="b" style="display:inline">b</span>'
            '<span id="inline" class="b" style="display:inline!important">c</span>'
            '<span id="ordered" class="ordered">d</span>',
        '#specific{display:inline}.b{display:block}'
            '#important,#inline{display:block!important}'
            '.ordered{display:block;display:inline;display:bl/**/ock}',
      );
      expect(block(r, 'specific'), isFalse);
      expect(block(r, 'important'), isTrue);
      expect(block(r, 'inline'), isFalse);
      expect(block(r, 'ordered'), isFalse);
    });

    test(
      'display resolves document imports without changing other properties',
      () {
        final archive = Archive()
          ..addFile(ArchiveFile.string('Text/block.css', '.x{display:block}'));
        final r = EpubStyleResolver(
          EpubDocumentContext(
            'Text/a.xhtml',
            '<style>@import "block.css"; .x{text-align:right}</style>'
                '<span class="x" id="x">a</span>',
          ),
          archive,
        );
        expect(block(r, 'x'), isTrue);
        expect(align(r, 'x'), 'right');
        final other = EpubStyleResolver(
          EpubDocumentContext(
            'Text/b.xhtml',
            '<span class="x" id="x">b</span>',
          ),
          archive,
        );
        expect(block(other, 'x'), isFalse);
      },
    );

    for (final value in ['flex', 'grid', 'table', 'inline-block', 'none']) {
      test('unsupported display $value keeps the existing tag fallback', () {
        final r = resolve('<span id="x">x</span>', 'span{display:$value}');
        expect(block(r, 'x'), isFalse);
        expect(r.diagnostics, contains(contains('unsupported-display:')));
      });
    }
  });

  test('comments do not join invalid value tokens into a valid alignment', () {
    final r = resolve(
      '<p id="x">x</p>',
      'p{text-align:center; text-align:ri/**/ght}',
    );
    expect(align(r, 'x'), 'center');
    expect(
      align(resolve('<p id="x">x</p>', 'p{text-align:/**/right/**/}'), 'x'),
      'right',
    );
  });
  test('missing and ambiguous resources do not borrow another stylesheet', () {
    final archive = Archive()
      ..addFile(ArchiveFile.string('a.css', 'p{text-align:right}'))
      ..addFile(ArchiveFile.string('nested/../a.css', 'p{text-align:center}'));
    final r = EpubStyleResolver(
      EpubDocumentContext(
        'book.xhtml',
        '<link rel="stylesheet" href="missing.css">'
            '<link rel="stylesheet" href="a.css"><p id="x">x</p>',
      ),
      archive,
    );
    expect(align(r, 'x'), 'left');
    expect(
      r.diagnostics.where((d) => d.startsWith('missing-or-ambiguous')).length,
      2,
    );
  });

  test('import conditions and stylesheet media preserve complete predicates', () {
    final archive = Archive()
      ..addFile(ArchiveFile.string('a.css', 'p{text-align:right}'));
    final r = EpubStyleResolver(
      EpubDocumentContext(
        'book.xhtml',
        '<style>@import "a.css" print; p{text-align:center}</style>'
            '<link rel="stylesheet" media="screen and (min-width:1px)" href="a.css">'
            '<p id="x">x</p>',
      ),
      archive,
    );
    expect(align(r, 'x'), 'center');
    expect(r.loadedSources, ['book.xhtml']);
    final active = EpubStyleResolver(
      EpubDocumentContext(
        'book.xhtml',
        '<style>@import "a.css" print, screen;</style><p id="x">x</p>',
      ),
      archive,
    );
    expect(align(active, 'x'), 'right');
  });

  test('unsupported charset is not decoded or matched as UTF8 author CSS', () {
    final r = resolve(
      '<p id="x">x</p>',
      '@charset "shift-jis"; p{text-align:right}',
    );
    expect(align(r, 'x'), 'left');
    expect(r.diagnostics, contains('unsupported-charset: Text/a.xhtml'));
  });
  test(
    'document sources and imports retain order, bases and repeated occurrences',
    () {
      final archive = Archive()
        ..addFile(
          ArchiveFile.string(
            'Styles/a.css',
            '@import "nested/b.css"; p{text-align:right}',
          ),
        )
        ..addFile(
          ArchiveFile.string(
            'Styles/nested/b.css',
            '@import "../a.css"; p{text-align:center}',
          ),
        )
        ..addFile(
          ArchiveFile.string('Styles/last.css', 'p{text-align:justify}'),
        )
        ..addFile(
          ArchiveFile.string('rogue.css', 'p{text-align:left!important}'),
        );
      final r = EpubStyleResolver(
        EpubDocumentContext(
          'Text/a.xhtml',
          '<link rel="stylesheet" href="../Styles/a.css">'
              '<style>p{text-align:left}</style>'
              '<link rel="stylesheet" href="../Styles/last.css">'
              '<link rel="stylesheet" href="../Styles/a.css"><p id="x">text</p>',
        ),
        archive,
      );
      expect(align(r, 'x'), 'right');
      expect(r.loadedSources, [
        'Styles/a.css',
        'Styles/nested/b.css',
        'Text/a.xhtml',
        'Styles/last.css',
        'Styles/a.css',
        'Styles/nested/b.css',
      ]);
      expect(r.diagnostics.any((x) => x.startsWith('import-cycle')), isTrue);
    },
  );

  test('B and C isolate same selectors and ignore unreferenced sheets', () {
    final a = Archive()
      ..addFile(ArchiveFile.string('b.css', '.scope{text-align:center}'))
      ..addFile(ArchiveFile.string('c.css', '.scope{text-align:right}'));
    EpubStyleResolver doc(String name) => EpubStyleResolver(
      EpubDocumentContext(
        '$name.xhtml',
        '<link rel="stylesheet" href="$name.css"><p id="x" class="scope">text</p>',
      ),
      a,
    );
    expect(align(doc('c'), 'x'), 'right');
    expect(align(doc('b'), 'x'), 'center');
  });

  test(
    'cascade uses lexicographic specificity, important and declaration order',
    () {
      final classes = List.generate(11, (i) => 'c$i');
      final r = resolve(
        '<p id="x" class="${classes.join(' ')}" style="text-align:center">x</p>',
        '#x{text-align:right!important} ${classes.map((c) => '.$c').join()}{text-align:left!important}',
      );
      expect(align(r, 'x'), 'right');
      expect(
        align(
          resolve(
            '<p id="x" style="text-align:center!important">x</p>',
            '#x{text-align:right!important}',
          ),
          'x',
        ),
        'center',
      );
      expect(
        align(
          resolve(
            '<p id="x">x</p>',
            'p{text-align:center;text-align:right;text-align:bogus}',
          ),
          'x',
        ),
        'right',
      );
      expect(
        align(
          resolve(
            '<p id="x" class="a">x</p>',
            '#absent,.a{text-align:right} p.a{text-align:center}',
          ),
          'x',
        ),
        'center',
      );
    },
  );

  test('inheritance transfers value only; initial and unset are evaluated', () {
    final r = resolve(
      '<div style="text-align:right!important"><p id="a">a</p>'
          '<p id="b" style="text-align:center">b</p><p id="c" style="text-align:initial">c</p>'
          '<p id="d" style="text-align:unset">d</p><p id="e" style="text-align:inherit">e</p></div>',
      '',
    );
    expect(
      [
        for (final id in ['a', 'b', 'c', 'd', 'e']) align(r, id),
      ],
      ['right', 'center', 'left', 'right', 'right'],
    );
  });

  test(
    'compound descendants backtrack; child does not match grandchildren',
    () {
      final r = resolve(
        '<section class="a"><div class="b"><div class="b">'
            '<p id="x" class="t">x</p></div></div></section>',
        '.a > .b .t{text-align:right} .a > .t{text-align:center}',
      );
      expect(align(r, 'x'), 'right');
    },
  );

  for (final selector in [
    '[data-x]',
    '[data-x="ab cd"]',
    '[data-x~="cd"]',
    '[data-x^="ab"]',
    r'[data-x$="cd"]',
    '[data-x*="b c"]',
    'p.t#x',
    '*#x',
  ]) {
    test('supported selector $selector', () {
      final r = resolve(
        '<p id="x" class="t" data-x="ab cd">x</p><p id="y">y</p>',
        '$selector{text-align:right}',
      );
      expect(align(r, 'x'), 'right');
      expect(align(r, 'y'), 'left');
    });
  }
  test('attribute token CSS whitespace, dash match and empty substring', () {
    expect(
      align(
        resolve(
          '<p id="x" data-x="ab\tcd">x</p>',
          '[data-x~="cd"]{text-align:right}',
        ),
        'x',
      ),
      'right',
    );
    expect(
      align(
        resolve(
          '<p id="x" data-x="en-US">x</p>',
          '[data-x|="en"]{text-align:right}',
        ),
        'x',
      ),
      'right',
    );
    for (final op in ['^=', '\$=', '*=', '~=']) {
      expect(
        align(
          resolve(
            '<p id="x" data-x="abc">x</p>',
            '[data-x$op""]{text-align:right}',
          ),
          'x',
        ),
        'left',
      );
    }
  });

  for (final selector in [
    'p:unknown',
    'p:not(.x)',
    'p::before',
    'div+p',
    'div~p',
    '[dir="ltr"]',
    '[data-x="a" i]',
    'svg|p',
    r'.\78',
    'p, p:unknown',
  ]) {
    test('unsupported selector cannot broaden: $selector', () {
      final r = resolve(
        '<div></div><p id="x" dir="ltr" data-x="a">x</p>',
        '$selector{text-align:right}',
      );
      expect(align(r, 'x'), 'left');
      expect(r.diagnostics, isNotEmpty);
    });
  }

  test('structural pseudoclasses use original nodes including whitespace', () {
    final r = resolve(
      '<section><p id="a"></p><!--c--><p id="b"> </p></section>'
          '<div><p id="c"></p></div>',
      ':root{text-align:justify} p:first-child{text-align:right}'
          'p:last-child{text-align:center} p:empty{text-align:left} p:only-child{text-align:right}',
    );
    expect(
      [align(r, 'a'), align(r, 'b'), align(r, 'c')],
      ['left', 'center', 'right'],
    );
  });

  test(
    'media, late imports, malformed CSS and inline escape remain inactive',
    () {
      final r = resolve(
        '<p id="x" style="text-align:right;} p{ text-align:right">x</p>',
        '@media print{p{text-align:right}} @media screen and (min-width:1px){p{text-align:right}}'
            '@media screen{p{text-align:center}} @import "late.css";',
      );
      expect(align(r, 'x'), 'center');
      expect(r.diagnostics.length, greaterThanOrEqualTo(3));
      expect(
        align(resolve('<p id="x">x</p>', 'p{text-align:right; bad }'), 'x'),
        'left',
      );
    },
  );

  test(
    'presentation hint is below author CSS and logical alignment is bounded',
    () {
      expect(
        align(
          resolve('<p id="x" align="right">x</p>', 'p{text-align:center}'),
          'x',
        ),
        'center',
      );
      expect(
        align(resolve('<p id="x" align="middle">x</p>', ''), 'x'),
        'center',
      );
      expect(
        align(resolve('<p id="x">x</p>', 'p{text-align:end}'), 'x'),
        'right',
      );
      final r = resolve(
        '<div dir="rtl"><p id="x">x</p></div>',
        'p{text-align:end}',
      );
      expect(
        r
            .computedStyleFor(r.context.document.getElementById('x')!)
            .horizontalLtr,
        isFalse,
      );
      expect(r.diagnostics, contains('unsupported-layout: Text/a.xhtml'));
    },
  );

  test('CSS path identity and unsupported bases are not approximated', () {
    expect(
      EpubStyleResolver.resolveResource(
        'Text/a.xhtml',
        '../Styles/a%23b.css?v=1#f',
      ),
      'Styles/a#b.css',
    );
    expect(
      EpubStyleResolver.resolveResource('Text/a.xhtml', '/Styles/a.css'),
      'Styles/a.css',
    );
    for (final ref in [
      '../../escape.css',
      'https://x/a.css',
      'a%2fb.css',
      'a%5cb.css',
      'file:///a.css',
    ]) {
      expect(EpubStyleResolver.resolveResource('Text/a.xhtml', ref), isNull);
    }
    final r = resolve(
      '<p id="x">x</p>',
      'p{text-align:right}',
      head: '<base href="elsewhere/">',
    );
    expect(align(r, 'x'), 'left');
    expect(r.diagnostics, isNotEmpty);
  });
}
