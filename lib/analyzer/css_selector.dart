import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as ast;
import 'package:html/dom.dart';

/// Source rules use jsoup's one-based element positions. package:html does not
/// implement their full formula syntax or type family. Keep its normal path
/// for other selectors; evaluate position selectors here, using
/// csslib's AST so quoted attributes, combinators and negation stay intact.
List<Element> querySourceSelectorAll(Node root, String selector) {
  if (!_positionPseudo.hasMatch(selector)) return _nativeQuery(root, selector);
  final errors = <css.Message>[];
  final group = css.parseSelectorGroup(selector, errors: errors);
  if (group == null || errors.isNotEmpty) {
    throw FormatException('Invalid source CSS selector: $selector');
  }
  final positions = _TypePositions();
  // The analyzer's elements retain their Document parent. Match simple CSS in
  // that tree once per selector, including ancestors outside the query scope.
  var document = root;
  while (document.parentNode != null) {
    document = document.parentNode!;
  }
  final nativeMatches = <String, Set<Element>>{};
  final selectors = group.selectors.map((s) {
    final steps = s.simpleSelectorSequences;
    final predicates = steps
        .map(
          (step) => _compileSimple(
            step.simpleSelector,
            positions,
            document,
            nativeMatches,
            selector,
          ),
        )
        .toList();

    bool matchesAt(Element element, int index) {
      if (!predicates[index](element)) return false;
      if (index == 0) return true;
      final step = steps[index];
      if (step.isCombinatorNone) return matchesAt(element, index - 1);
      if (step.isCombinatorGreater) {
        final parent = element.parent;
        return parent != null && matchesAt(parent, index - 1);
      }
      if (step.isCombinatorPlus) {
        final previous = element.previousElementSibling;
        return previous != null && matchesAt(previous, index - 1);
      }
      if (step.isCombinatorDescendant) {
        for (
          var parent = element.parent;
          parent != null;
          parent = parent.parent
        ) {
          if (matchesAt(parent, index - 1)) return true;
        }
        return false;
      }
      if (step.isCombinatorTilde) {
        for (
          var previous = element.previousElementSibling;
          previous != null;
          previous = previous.previousElementSibling
        ) {
          if (matchesAt(previous, index - 1)) return true;
        }
        return false;
      }
      throw FormatException('Unsupported source CSS combinator');
    }

    return (Element element) =>
        steps.isNotEmpty && matchesAt(element, steps.length - 1);
  }).toList();
  // DOM order and unique results, including comma groups. Never mutate the DOM.
  return _nativeQuery(root, '*').where((element) {
    return selectors.any((matches) => matches(element));
  }).toList();
}

List<Element> _nativeQuery(Node root, String selector) => switch (root) {
  Document document => document.querySelectorAll(selector),
  Element element => element.querySelectorAll(selector),
  DocumentFragment fragment => fragment.querySelectorAll(selector),
  _ => <Element>[],
};

final _positionPseudo = RegExp(
  r':(?:nth(?:-last)?|first|last|only)-(?:of-type|child)\b',
  caseSensitive: false,
);

bool Function(Element) _compileSimple(
  ast.SimpleSelector simple,
  _TypePositions positions,
  Node document,
  Map<String, Set<Element>> nativeMatches,
  String selector,
) {
  if (simple is ast.NegationSelector && simple.negationArg != null) {
    final matches = _compileSimple(
      simple.negationArg!,
      positions,
      document,
      nativeMatches,
      selector,
    );
    return (element) => !matches(element);
  }
  if (simple is ast.PseudoClassFunctionSelector &&
      const {
        'nth-of-type',
        'nth-last-of-type',
        'nth-child',
        'nth-last-child',
      }.contains(simple.name.toLowerCase())) {
    // csslib's expression span starts again at a '+' token in An+B. The
    // function span ends after '('; use that start and the expression's end.
    final matchesIndex = _nthFormula(
      selector.substring(
        simple.span!.end.offset,
        simple.expression.span.end.offset,
      ),
    );
    final name = simple.name.toLowerCase();
    final reverse = name.startsWith('nth-last-');
    final byType = name.endsWith('-of-type');
    return (element) {
      final index = positions.of(element, byType: byType);
      return index != null && matchesIndex(reverse ? index.$2 : index.$1);
    };
  }
  if (simple.runtimeType == ast.PseudoClassSelector) {
    switch (simple.name.toLowerCase()) {
      case 'first-of-type':
        return (element) => positions.of(element)?.$1 == 1;
      case 'last-of-type':
        return (element) => positions.of(element)?.$2 == 1;
      case 'only-of-type':
        return (element) => positions.of(element) == (1, 1);
      case 'first-child':
        return (element) => positions.of(element, byType: false)?.$1 == 1;
      case 'last-child':
        return (element) => positions.of(element, byType: false)?.$2 == 1;
      case 'only-child':
        return (element) => positions.of(element, byType: false) == (1, 1);
    }
  }
  final printer = ast.CssPrinter();
  simple.visit(printer);
  final cssText = printer.toString().trim();
  final matches = nativeMatches.putIfAbsent(
    cssText,
    () => _nativeQuery(document, cssText).toSet(),
  );
  return matches.contains;
}

bool Function(int) _nthFormula(String expression) {
  final value = expression.trim().toLowerCase();
  if (value == 'odd') return (index) => index.isOdd;
  if (value == 'even') return (index) => index.isEven;
  if (RegExp(r'^[+-]?\d+$').hasMatch(value)) {
    final target = int.parse(value);
    return (index) => index == target;
  }
  final match = RegExp(
    r'^([+-]?\d*)n(?:\s*([+-])\s*(\d+))?$',
  ).firstMatch(value);
  if (match == null) {
    throw FormatException('Invalid CSS element position: $expression');
  }
  final coefficient = switch (match.group(1)!) {
    '' || '+' => 1,
    '-' => -1,
    final number => int.parse(number),
  };
  final offset =
      int.parse(match.group(3) ?? '0') * (match.group(2) == '-' ? -1 : 1);
  return (index) {
    final difference = index - offset;
    return coefficient == 0
        ? difference == 0
        : difference % coefficient == 0 && difference ~/ coefficient >= 0;
  };
}

class _TypePositions {
  final _parents = <Node>{};
  final _indexes = <Element, (int, int)>{};
  final _childIndexes = <Element, (int, int)>{};

  (int, int)? of(Element element, {bool byType = true}) {
    final parent = element.parentNode;
    if (parent == null) return null;
    if (_parents.add(parent)) {
      final types = <(String?, String?), List<Element>>{};
      final children = parent.nodes.whereType<Element>().toList();
      for (var i = 0; i < children.length; i++) {
        final sibling = children[i];
        _childIndexes[sibling] = (i + 1, children.length - i);
        types
            .putIfAbsent((sibling.namespaceUri, sibling.localName), () => [])
            .add(sibling);
      }
      for (final siblings in types.values) {
        for (var i = 0; i < siblings.length; i++) {
          _indexes[siblings[i]] = (i + 1, siblings.length - i);
        }
      }
    }
    return byType ? _indexes[element] : _childIndexes[element];
  }
}
