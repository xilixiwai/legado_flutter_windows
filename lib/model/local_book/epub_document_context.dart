import 'dart:collection';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

/// One complete XHTML parse. Output filtering must never mutate this tree:
/// ancestors and even non-rendered siblings still participate in CSS matching.
class EpubDocumentContext {
  final String path;
  final dom.Document document;
  final Map<dom.Node, int> _starts = HashMap.identity();
  final Map<dom.Node, int> _ends = HashMap.identity();
  final Map<String, dom.Element> _anchors = {};
  final List<String> diagnostics = [];

  EpubDocumentContext(this.path, String xhtml) : document = html.parse(xhtml) {
    var index = 0;
    void visit(dom.Node node) {
      _starts[node] = index++;
      if (node is dom.Element) {
        for (final key in {'id', 'name'}) {
          final value = node.attributes[key];
          if (value == null || value.isEmpty) continue;
          final old = _anchors[value];
          if (old != null && !identical(old, node)) {
            diagnostics.add('duplicate-anchor: $value');
          } else {
            _anchors[value] = node;
          }
        }
      }
      for (final child in node.nodes) {
        visit(child);
      }
      _ends[node] = index;
    }

    visit(document);
  }

  EpubDocumentRange range({String? startId, String? endId}) {
    final body = document.body;
    if (body == null) throw FormatException('EPUB body missing: $path');
    int boundary(String? id, int fallback) {
      if (id == null || id.isEmpty) return fallback;
      final node = _anchors[id];
      if (node == null ||
          _starts[node]! < _starts[body]! ||
          _starts[node]! >= _ends[body]!) {
        throw FormatException('EPUB range anchor missing: $path#$id');
      }
      return _starts[node]!;
    }

    final start = boundary(startId, _starts[body]!);
    final end = boundary(endId, _ends[body]!);
    if (end < start) throw FormatException('EPUB reversed range: $path');
    return EpubDocumentRange._(this, start, end);
  }
}

/// A view into the original tree, not a cloned or reparsed HTML fragment.
class EpubDocumentRange {
  final EpubDocumentContext context;
  final int start;
  final int end;

  const EpubDocumentRange._(this.context, this.start, this.end);

  bool get isEmpty => start == end;
  bool includes(dom.Node node) {
    final position = context._starts[node];
    return position != null && start <= position && position < end;
  }

  bool intersects(dom.Node node) {
    final position = context._starts[node];
    final after = context._ends[node];
    return !isEmpty &&
        position != null &&
        after != null &&
        position < end &&
        after > start;
  }
}
