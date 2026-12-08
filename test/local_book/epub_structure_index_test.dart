import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/dom.dart' as dom;
import 'package:legado_windows/model/local_book/epub_document_context.dart';
import 'package:legado_windows/model/local_book/epub_style_resolver.dart';

EpubStyleResolver _resolver(EpubDocumentContext context) =>
    EpubStyleResolver(context, Archive());

String _alignment(EpubStyleResolver resolver, String id) => resolver
    .computedStyleFor(resolver.context.document.getElementById(id)!)
    .textAlign;

void _emitEquivalence(
  String fixture,
  EpubStyleResolver resolver, {
  Iterable<dom.Element> additionalElements = const [],
}) {
  if (Platform.environment['EPUB_SCAN_EQUIVALENCE'] != '1') return;
  final elements = [
    ...resolver.context.document.querySelectorAll('*'),
    ...additionalElements,
  ];
  final styles = elements.map((element) {
    final style = resolver.computedStyleFor(element);
    return {
      'tag': element.localName,
      'id': element.id,
      'textAlign': style.textAlign,
      'markerAlignment': style.markerAlignment,
      'source': style.source,
      'horizontalLtr': style.horizontalLtr,
      'isBlock': style.isBlock,
      'isHidden': style.isHidden,
      'listStyleType': style.listStyleType,
      'image': style.image.encode(),
      'textIndent': style.textIndent?.toJson(),
      'marginLeft': style.marginLeft.toJson(),
      'marginRight': style.marginRight.toJson(),
      'hasAuthorLineHeight': style.hasAuthorLineHeight,
      'hasMarginTop': style.hasMarginTop,
      'hasMarginBottom': style.hasMarginBottom,
      'headingTypography': style.headingTypography.toJson(),
      'headingMarginTop': style.headingMarginTop.toJson(),
      'headingMarginBottom': style.headingMarginBottom.toJson(),
      'emphasis': {
        'weight': style.emphasis.weight,
        'italic': style.emphasis.italic,
      },
      'script': style.script == null
          ? null
          : {
              'fontSize': style.script!.fontSize.toJson(),
              'shift': {
                'em': style.script!.shift.em,
                'px': style.script!.shift.px,
              },
            },
      'verticalAlign': style.verticalAlign,
      'localShift': {'em': style.localShift.em, 'px': style.localShift.px},
      'inHeading': style.inHeading,
    };
  }).toList();
  // Document order and explicit fields give the old and new resolver runs the
  // same stable representation, without adding a production inspection API.
  // ignore: avoid_print
  print('A2_EQUIVALENCE ${jsonEncode({'fixture': fixture, 'styles': styles})}');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'structural pseudos preserve element, text, comment and empty semantics',
    () {
      final context = EpubDocumentContext(
        'Text/structure.xhtml',
        '<html><head><style>'
            ':root{text-align:justify}body{text-align:left}'
            '#many > p:first-child{text-align:right}'
            '#many > p:last-child{text-align:center}'
            '#single > p:first-child{text-align:right}'
            '#single > p:last-child{text-align:center}'
            '#single > p:only-child{text-align:justify}'
            '#empty > p:empty{text-align:center}'
            '</style></head><body>'
            '<section id="many">leading text<!--leading comment-->'
            '<p id="first"></p>middle text<!--middle comment-->'
            '<p id="middle"> </p><!--trailing comment-->'
            '<p id="last"><i></i></p></section>'
            '<div id="single"><!--before--><p id="only"><!--inside--></p>after</div>'
            '<div id="empty"><p id="commentOnly"><!--comment--></p>'
            '<p id="emptyText"></p><p id="whitespace"> </p>'
            '<p id="elementChild"><i></i></p>'
            '<p id="mixed">text<!--comment--><i></i></p></div>'
            '</body></html>',
      );
      // html's parser does not produce a zero-length text token from markup.
      // An explicitly present empty Text node still counts as empty by CSS.
      context.document.getElementById('emptyText')!.nodes.add(dom.Text(''));

      final resolver = _resolver(context);
      expect(
        resolver.computedStyleFor(context.document.documentElement!).textAlign,
        'justify',
      );
      expect(_alignment(resolver, 'first'), 'right');
      expect(_alignment(resolver, 'middle'), 'left');
      expect(_alignment(resolver, 'last'), 'center');
      // Comments and text do not count as element siblings for child pseudos.
      expect(_alignment(resolver, 'only'), 'justify');
      expect(_alignment(resolver, 'commentOnly'), 'center');
      expect(_alignment(resolver, 'emptyText'), 'center');
      expect(_alignment(resolver, 'whitespace'), 'left');
      expect(_alignment(resolver, 'elementChild'), 'left');
      expect(_alignment(resolver, 'mixed'), 'left');
      _emitEquivalence('text-comment-empty', resolver);
    },
  );

  test('child pseudos count all element tags and ignore text and comments', () {
    final context = EpubDocumentContext(
      'Text/mixed-siblings.xhtml',
      '<html><head><style>'
          'body{text-align:left} p:first-child{text-align:right}'
          'p:last-child{font-weight:700} p:only-child{font-style:italic}'
          '</style></head><body>'
          '<section><span>first</span>text<!--before-->'
          '<p id="middle">middle</p><i>last</i></section>'
          '<section>text<!--before--><p id="first">first</p>'
          '<span>last</span></section>'
          '<section><i>first</i><p id="last">last</p>text<!--after--></section>'
          '<section>text<!--before--><p id="only">only</p>'
          'text<!--after--></section>'
          '</body></html>',
    );
    final resolver = _resolver(context);
    for (final entry in const {
      // Undeclared emphasis stays null until the rendering layer applies its
      // defaults; these assertions compare the author's computed fields.
      'middle': ('left', null, null),
      'first': ('right', null, null),
      'last': ('left', 700, null),
      'only': ('right', 700, true),
    }.entries) {
      final style = resolver.computedStyleFor(
        context.document.getElementById(entry.key)!,
      );
      expect(
        (style.textAlign, style.emphasis.weight, style.emphasis.italic),
        entry.value,
        reason: entry.key,
      );
    }
    _emitEquivalence('mixed-tag-siblings', resolver);
  });

  test(
    'detached nodes, resolver isolation and repeated TOC ranges keep identity',
    () {
      final first = EpubDocumentContext(
        'Text/same.xhtml',
        '<html><head><style>'
            ':root{text-align:justify}body{text-align:left}'
            'p:first-child{text-align:right}'
            'p:last-child{text-align:center} p:only-child{text-align:justify}'
            'p:empty{text-align:center} p:root{text-align:right}'
            '</style></head><body><section>'
            '<p id="one">one</p><p id="two">two</p>'
            '<p id="three">three</p><p id="four">four</p>'
            '</section></body></html>',
      );
      final resolver = _resolver(first);
      final one = first.document.getElementById('one')!;
      final section = one.parent!;

      for (var i = 0; i < 3; i++) {
        final range = first.range(startId: 'two', endId: 'four');
        expect(range.includes(first.document.getElementById('two')!), isTrue);
        expect(range.includes(section), isFalse);
        expect(range.intersects(section), isTrue);
        // Ranges are views over the original tree; they do not renumber siblings.
        expect(_alignment(resolver, 'two'), 'left');
        expect(_alignment(resolver, 'three'), 'left');
        expect(_alignment(resolver, 'four'), 'center');
      }
      expect(_alignment(resolver, 'one'), 'right');

      final detached = dom.Element.tag('p')..id = 'detached';
      expect(detached.parentNode, isNull);
      // :empty is true for a detached empty element, while :root is false.
      expect(resolver.computedStyleFor(detached).textAlign, 'center');

      final detachedText = dom.Element.tag('p')..text = 'detached';
      expect(resolver.computedStyleFor(detachedText).textAlign, 'start');

      final fragment = dom.DocumentFragment();
      final fragmentFirst = dom.Element.tag('p')..text = 'first';
      final fragmentLast = dom.Element.tag('p')..text = 'last';
      fragment.nodes.addAll([
        dom.Text('leading'),
        dom.Comment('before'),
        fragmentFirst,
        dom.Text('middle'),
        fragmentLast,
        dom.Comment('after'),
      ]);
      expect(resolver.computedStyleFor(fragmentFirst).textAlign, 'right');
      expect(resolver.computedStyleFor(fragmentLast).textAlign, 'center');

      final second = EpubDocumentContext(
        'Text/same.xhtml',
        '<html><head><style>p:first-child{text-align:justify}</style></head>'
            '<body><div><p id="other">other</p><p>last</p></div></body></html>',
      );
      final other = _resolver(second);
      expect(
        other
            .computedStyleFor(second.document.getElementById('other')!)
            .textAlign,
        'justify',
      );
      // The original resolver keeps its cached result and tree identity.
      expect(_alignment(resolver, 'one'), 'right');
      _emitEquivalence(
        'ranges-detached-fragment',
        resolver,
        additionalElements: [
          detached,
          detachedText,
          fragmentFirst,
          fragmentLast,
        ],
      );
      _emitEquivalence('separate-resolver', other);
    },
  );

  final benchmarkEnabled = Platform.environment['EPUB_SCAN_BENCHMARK'] == '1';
  test(
    'optional structural selector scale benchmark',
    () {
      final results = <Map<String, Object>>[];
      for (final workload in const ['children', 'root-empty']) {
        for (final count in [500, 1000, 2000, 4000]) {
          // Fixture construction is deliberately outside the stopwatch.
          final paragraphs = List.generate(
            count,
            (index) => '<p id="p$index"></p>',
            growable: false,
          ).join();
          final css = workload == 'children'
              ? ':root{text-align:justify} p:first-child{text-align:right}'
                    'p:last-child{text-align:center} p:only-child{text-align:center}'
                    'p:empty{text-align:center}'
              : ':root{text-align:justify} p:empty{text-align:center}';
          final xhtml =
              '<html><head><style>'
              '$css'
              '</style></head><body><section>$paragraphs</section></body></html>';
          void resolveAll() {
            final context = EpubDocumentContext('bench.xhtml', xhtml);
            final resolver = _resolver(context);
            for (final paragraph in context.document.querySelectorAll('p')) {
              resolver.computedStyleFor(paragraph);
            }
          }

          // Warm parsing and matching before collecting either implementation's
          // samples. Every run still owns a fresh tree and a fresh resolver.
          resolveAll();
          final samples = <int>[];
          for (var sample = 0; sample < 3; sample++) {
            final stopwatch = Stopwatch()..start();
            resolveAll();
            stopwatch.stop();
            samples.add(stopwatch.elapsedMicroseconds);
          }
          final sorted = [...samples]..sort();
          results.add({
            'workload': workload,
            'paragraphs': count,
            'samples_us': samples,
            'median_us': sorted[1],
          });
          // Emit each completed scale so an external watchdog can see progress.
          // ignore: avoid_print
          print(jsonEncode(results.last));
        }
      }
      expect(results, hasLength(8));
    },
    skip: !benchmarkEnabled,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
