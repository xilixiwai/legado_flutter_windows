import 'dart:collection';
import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:csslib/parser.dart' as css;
import 'package:csslib/visitor.dart' as ast;
import 'package:html/dom.dart' as dom;
import 'package:path/path.dart' as p;

import 'epub_document_context.dart';
import 'epub_entry_cache.dart';
import 'epub_heading.dart';
import 'epub_paragraph.dart';
import 'epub_image.dart';

/// Author values only. Reader preferences remain in the existing layout layer.
class EpubComputedStyle {
  final String listStyleType;
  final EpubImageStyle image;
  final EpubParagraphLength? textIndent;
  final EpubParagraphLength marginLeft, marginRight;
  final bool hasAuthorLineHeight;
  final bool hasMarginTop, hasMarginBottom;
  final String textAlign;
  final String? source;
  final bool horizontalLtr;
  final bool isBlock;
  final bool isHidden;
  final EpubHeadingTypography headingTypography;
  final EpubHeadingLength headingMarginTop;
  final EpubHeadingLength headingMarginBottom;
  final EpubEmphasis emphasis;
  final EpubScript? script;
  final String verticalAlign;
  final EpubBaselineShift localShift;
  final bool inHeading;

  const EpubComputedStyle(
    this.textAlign,
    this.source,
    this.horizontalLtr, {
    this.isBlock = false,
    this.isHidden = false,
    this.headingTypography = const EpubHeadingTypography(),
    this.headingMarginTop = const EpubHeadingLength(),
    this.headingMarginBottom = const EpubHeadingLength(),
    this.emphasis = const EpubEmphasis(),
    this.script,
    this.verticalAlign = 'baseline',
    this.localShift = const EpubBaselineShift(),
    this.inHeading = false,
    this.textIndent,
    this.marginLeft = const EpubParagraphLength(),
    this.marginRight = const EpubParagraphLength(),
    this.hasAuthorLineHeight = false,
    this.hasMarginTop = false,
    this.hasMarginBottom = false,
    this.image = const EpubImageStyle(),
    this.listStyleType = 'disc',
  });

  String get markerAlignment => switch (textAlign) {
    'start' => 'left',
    'end' => horizontalLtr ? 'right' : 'left',
    _ => textAlign,
  };
}

/// Read-only ZIP lookup shared only within one parse of one immutable archive.
/// Document-specific CSS rules, cascade order and computed values stay separate.
class EpubResourceIndex {
  final Archive _archive;
  final Map<String, List<ArchiveFile>> _byPath;

  EpubResourceIndex(Archive archive)
    : _archive = archive,
      _byPath = _build(archive);

  static Map<String, List<ArchiveFile>> _build(Archive archive) {
    final resources = <String, List<ArchiveFile>>{};
    for (final file in archive.files.where((file) => file.isFile)) {
      final name = p.posix.normalize(file.name.replaceAll('\\', '/'));
      (resources[name] ??= []).add(file);
    }
    return Map.unmodifiable(
      resources.map(
        (path, files) => MapEntry(path, List<ArchiveFile>.unmodifiable(files)),
      ),
    );
  }
}

/// A resolver belongs to exactly one original document, including all its TOC
/// ranges. Syntax is delegated to csslib; matching/cascade are deliberately small.
class EpubStyleResolver {
  // Preserve the converter's existing tag defaults. Only block/inline flow is
  // represented; this is not a general CSS layout model.
  static const _blockTags = {
    'body',
    'p',
    'div',
    'section',
    'article',
    'aside',
    'h1',
    'h2',
    'h3',
    'h4',
    'h5',
    'h6',
    'li',
    'ol',
    'ul',
    'dl',
    'dt',
    'dd',
    'blockquote',
    'figure',
    'figcaption',
    'tr',
    'td',
    'th',
  };

  final EpubDocumentContext context;
  final Archive archive;
  final List<String> diagnostics = [];
  final List<String> loadedSources = [];
  final List<_Rule> _rules = [];
  final Map<dom.Element, EpubComputedStyle> _computed = HashMap.identity();
  final _StructuralMatchCache _structuralMatchCache = _StructuralMatchCache();
  final Map<String, List<ArchiveFile>> _resources;
  int _order = 0;
  int _sourceCount = 0;
  int _sourceBytes = 0;

  EpubStyleResolver(
    this.context,
    this.archive, {
    EpubResourceIndex? resourceIndex,
  }) : _resources = (resourceIndex ?? EpubResourceIndex(archive))._byPath {
    if (resourceIndex != null && !identical(resourceIndex._archive, archive)) {
      throw ArgumentError('EPUB resource index belongs to another archive');
    }
    for (final element in context.document.querySelectorAll('link, style')) {
      if (_unsupportedBase(element)) {
        _diagnose('unsupported-base: ${context.path}');
        continue;
      }
      if (!_mediaText(element.attributes['media'] ?? '')) continue;
      final type = element.attributes['type']?.trim().toLowerCase();
      if (type != null && type.isNotEmpty && type != 'text/css') {
        _diagnose('unsupported-style-type: $type');
        continue;
      }
      if (element.localName == 'style') {
        _loadText(element.text, context.path, [], 0);
      } else {
        final rel = (element.attributes['rel'] ?? '').toLowerCase().split(
          RegExp(r'[\t\n\f\r ]+'),
        );
        if (!rel.contains('stylesheet')) continue;
        if (rel.contains('alternate') ||
            element.attributes.containsKey('disabled')) {
          _diagnose('inactive-stylesheet: ${element.attributes['href']}');
          continue;
        }
        _loadReference(context.path, element.attributes['href'] ?? '', [], 0);
      }
    }
  }

  void _diagnose(String message) {
    if (diagnostics.length < 100) diagnostics.add(message);
  }

  bool _unsupportedBase(dom.Element element) {
    if (context.document.querySelector('base[href]') != null) return true;
    for (dom.Element? node = element; node != null; node = node.parent) {
      if (node.attributes.keys.any((key) => key.toString() == 'xml:base')) {
        return true;
      }
    }
    return false;
  }

  /// URI components are separated before decoding, so %23 remains a filename.
  static String? resolveResource(String base, String reference) {
    try {
      final uri = Uri.parse(reference.trim());
      if (uri.hasScheme || uri.hasAuthority || uri.path.isEmpty) return null;
      final parts = <String>[];
      for (final encoded in uri.path.split('/')) {
        final segment = Uri.decodeComponent(encoded);
        if (segment.contains('/') ||
            segment.contains('\\') ||
            segment.contains(':') ||
            segment.contains('\x00')) {
          return null;
        }
        parts.add(segment);
      }
      final decoded = parts.join('/');
      final path = p.posix.normalize(
        uri.path.startsWith('/')
            ? decoded.substring(1)
            : p.posix.join(p.posix.dirname(base), decoded),
      );
      if (path == '..' || path.startsWith('../') || p.posix.isAbsolute(path)) {
        return null;
      }
      return path;
    } on FormatException {
      return null;
    }
  }

  void _loadReference(
    String base,
    String reference,
    List<String> stack,
    int depth,
  ) {
    final path = resolveResource(base, reference);
    if (path == null) {
      _diagnose('invalid-resource: $base -> $reference');
      return;
    }
    if (stack.contains(path)) {
      _diagnose('import-cycle: $path');
      return;
    }
    final matches = _resources[path];
    if (matches == null || matches.length != 1) {
      _diagnose('missing-or-ambiguous-resource: $path');
      return;
    }
    try {
      final bytes = matches.single.readBytes();
      if (bytes == null) throw const FormatException('unreadable CSS');
      final text = utf8.decode(bytes).replaceFirst(RegExp('^\uFEFF'), '');
      // 文本已提取：释放条目解压缓存（保留原始流；resolver 重建时重读）。
      releaseEpubEntryCache(matches.single);
      _loadText(text, path, [...stack, path], depth);
    } catch (error) {
      _diagnose('unreadable-css: $path ($error)');
    }
  }

  ast.StyleSheet? _parse(String text, String source) {
    final errors = <css.Message>[];
    try {
      final sheet = css.parse(text, errors: errors);
      if (errors.any((error) => error.level != css.MessageLevel.info)) {
        _diagnose('invalid-css: $source: ${errors.first.message}');
        return null;
      }
      return sheet;
    } catch (error) {
      _diagnose('invalid-css: $source ($error)');
      return null;
    }
  }

  void _loadText(String text, String source, List<String> stack, int depth) {
    if (depth > 32 ||
        ++_sourceCount > 1024 ||
        (_sourceBytes += utf8.encode(text).length) > 8 * 1024 * 1024) {
      _diagnose('css-limit: $source');
      return;
    }
    final sheet = _parse(text, source);
    if (sheet == null) return;
    loadedSources.add(source);
    _loadNodes(sheet.topLevels, source, stack, depth, importsAllowed: true);
  }

  void _loadNodes(
    List<ast.TreeNode> nodes,
    String source,
    List<String> stack,
    int depth, {
    required bool importsAllowed,
  }) {
    var canImport = importsAllowed;
    for (final node in nodes) {
      if (node is ast.CharsetDirective) {
        if (node.charEncoding.toLowerCase() != 'utf-8') {
          _diagnose('unsupported-charset: $source');
          return;
        }
        continue;
      }
      if (node is ast.ImportDirective) {
        if (!canImport) {
          _diagnose('late-import: $source');
        } else if (_media(node.mediaQueries)) {
          _loadReference(source, node.import, stack, depth + 1);
        }
        continue;
      }
      canImport = false;
      if (node is ast.MediaDirective) {
        if (_media(node.mediaQueries)) {
          _loadNodes(node.rules, source, stack, depth, importsAllowed: false);
        }
      } else if (node is ast.RuleSet) {
        final group = node.selectorGroup;
        final raw = group?.span?.text ?? '';
        final selectors = group?.selectors.map(_Selector.compile).toList();
        if (raw.contains('\\') ||
            selectors == null ||
            selectors.isEmpty ||
            selectors.any((selector) => selector == null)) {
          _diagnose('unsupported-selector: $source: $raw');
          continue;
        }
        final declarations = _declarations(node.declarationGroup, source);
        _rules.add(_Rule(selectors.cast<_Selector>(), declarations));
      } else {
        _diagnose('unsupported-rule: $source: ${node.runtimeType}');
      }
    }
  }

  bool _mediaText(String value) {
    if (value.trim().isEmpty) return true;
    var active = false;
    for (final branch in value.toLowerCase().split(',')) {
      final name = branch.trim();
      if (name == 'all' || name == 'screen') {
        active = true;
      } else if (name != 'print') {
        _diagnose('unsupported-media: $branch');
      }
    }
    return active;
  }

  bool _media(List<ast.MediaQuery> queries) {
    if (queries.isEmpty) return true;
    var active = false;
    for (final query in queries) {
      if (query.hasUnary ||
          query.expressions.isNotEmpty ||
          !query.hasMediaType) {
        _diagnose('unsupported-media: ${query.span.text}');
      } else if (_mediaText(query.mediaType)) {
        active = true;
      }
    }
    return active;
  }

  List<_Declaration> _declarations(ast.DeclarationGroup group, String source) {
    final result = <_Declaration>[];
    for (final entry in group.declarations) {
      if (entry is! ast.Declaration || entry.runtimeType != ast.Declaration) {
        _diagnose('unsupported-declaration: $source');
        continue;
      }
      // Keep the complete AST and its source even for properties not computed.
      result.add(_Declaration(entry, source, _order++));
    }
    return result;
  }

  List<_Declaration> _inline(dom.Element element) {
    final text = element.attributes['style'];
    if (text == null || text.trim().isEmpty) return [];
    // Declaration-list adapter: braces cannot escape the unique wrapper.
    if (text.contains('{') || text.contains('}')) {
      _diagnose('invalid-inline-style: ${context.path}');
      return [];
    }
    final sheet = _parse('#epub-inline{$text}', '${context.path} (inline)');
    if (sheet == null ||
        sheet.topLevels.length != 1 ||
        sheet.topLevels.single is! ast.RuleSet) {
      return [];
    }
    final rule = sheet.topLevels.single as ast.RuleSet;
    return _declarations(rule.declarationGroup, '${context.path} (inline)');
  }

  EpubComputedStyle computedStyleFor(dom.Element element) {
    return _computed.putIfAbsent(element, () {
      final parent = element.parent;
      final inherited = parent == null
          ? const EpubComputedStyle('start', null, true)
          : computedStyleFor(parent);
      final winners = <String, _Candidate>{};
      void consider(
        _Declaration declaration,
        List<int> specificity,
        bool inline, {
        String? expandedProperty,
        String? expandedValue,
      }) {
        final property =
            expandedProperty ?? declaration.node.property.toLowerCase();
        final value = expandedValue ?? declaration.value;
        if (property == 'list-style') {
          final parts = value.split(RegExp(r'\s+'));
          final types = parts.where(EpubListItem.types.contains).toList();
          if (types.length == 1 &&
              parts.every(
                (v) => EpubListItem.types.contains(v) || v == 'outside',
              )) {
            consider(
              declaration,
              specificity,
              inline,
              expandedProperty: 'list-style-type',
              expandedValue: types.single,
            );
          } else if (const {'inherit', 'initial', 'unset'}.contains(value)) {
            consider(
              declaration,
              specificity,
              inline,
              expandedProperty: 'list-style-type',
              expandedValue: value,
            );
          } else {
            _diagnose('unsupported-list-style: ${declaration.source}: $value');
          }
          return;
        }
        if (property == 'margin') {
          final parts = value.split(RegExp(r'\s+'));
          if (parts.isEmpty ||
              parts.length > 4 ||
              parts.any((v) => !_validHeadingValue('margin-top', v))) {
            if (const {'img', 'image'}.contains(element.localName)) {
              _diagnose(
                'unsupported-image-margin: ${declaration.source}: $value',
              );
            }
            return;
          }
          consider(
            declaration,
            specificity,
            inline,
            expandedProperty: 'margin-top',
            expandedValue: parts.first,
          );
          consider(
            declaration,
            specificity,
            inline,
            expandedProperty: 'margin-bottom',
            expandedValue: parts.length < 3 ? parts.first : parts[2],
          );
          consider(
            declaration,
            specificity,
            inline,
            expandedProperty: 'margin-left',
            expandedValue: parts.length == 4
                ? parts[3]
                : parts.length > 1
                ? parts[1]
                : parts.first,
          );
          consider(
            declaration,
            specificity,
            inline,
            expandedProperty: 'margin-right',
            expandedValue: parts.length > 1 ? parts[1] : parts.first,
          );
          return;
        }
        if (property == 'text-align') {
          if (!const {
            'left',
            'right',
            'center',
            'justify',
            'start',
            'end',
            'inherit',
            'initial',
            'unset',
          }.contains(value)) {
            return;
          }
        } else if (property == 'list-style-type') {
          if (!EpubListItem.types.contains(value) &&
              !const {'inherit', 'initial', 'unset'}.contains(value)) {
            _diagnose(
              'unsupported-list-style-type: ${declaration.source}: $value',
            );
            return;
          }
        } else if (property == 'display') {
          if (!const {
            'block',
            'list-item',
            'inline',
            'none',
            'inherit',
            'initial',
            'unset',
          }.contains(value)) {
            _diagnose('unsupported-display: ${declaration.source}: $value');
            return;
          }
        } else if (property == 'vertical-align') {
          if (!const {
                'super',
                'sub',
                'baseline',
                'inherit',
                'initial',
                'unset',
              }.contains(value) &&
              EpubBaselineShift.parse(
                    value,
                    const EpubHeadingLength(em: 1),
                    const EpubHeadingLength(em: 1),
                  ) ==
                  null) {
            _diagnose(
              'unsupported-vertical-align: ${declaration.source}: $value',
            );
            return;
          }
        } else if (property == 'font-style') {
          if (!const {
            'normal',
            'italic',
            'oblique',
            'inherit',
            'initial',
            'unset',
          }.contains(value)) {
            return;
          }
        } else if (const {
          'text-indent',
          'margin-left',
          'margin-right',
        }.contains(property)) {
          if (!const {'inherit', 'initial', 'unset'}.contains(value) &&
              EpubParagraphLength.parse(value) == null) {
            return;
          }
        } else if (const {
          'font-size',
          'font-weight',
          'line-height',
          'margin-top',
          'margin-bottom',
        }.contains(property)) {
          if (!_validHeadingValue(property, value)) {
            if (property.startsWith('margin-') &&
                const {'img', 'image'}.contains(element.localName)) {
              _diagnose(
                'unsupported-image-margin: ${declaration.source}: $property: $value',
              );
            }
            return;
          }
        } else if (const {
          'width',
          'height',
          'max-width',
          'max-height',
        }.contains(property)) {
          final reset =
              const {'inherit', 'initial', 'unset'}.contains(value) ||
              (property.startsWith('max-') ? value == 'none' : value == 'auto');
          if (!reset &&
              (EpubHeadingLength.parse(
                        value,
                        font: const EpubHeadingLength(em: 1),
                        percentageOfWidth: true,
                      ) ==
                      null ||
                  property.endsWith('height') && value.endsWith('%'))) {
            if (const {'img', 'image'}.contains(element.localName)) {
              _diagnose(
                'unsupported-image-size: ${declaration.source}: $property: $value',
              );
            }
            return;
          }
        } else if (property != 'direction' && property != 'writing-mode') {
          return;
        }
        final candidate = _Candidate(
          declaration,
          specificity,
          inline,
          expandedValue,
        );
        if (winners[property] == null ||
            candidate.compareTo(winners[property]!) > 0) {
          winners[property] = candidate;
        }
      }

      for (final rule in _rules) {
        List<int>? weight;
        for (final selector in rule.selectors) {
          if (selector.matches(element, _structuralMatchCache) &&
              (weight == null || _compare(selector.specificity, weight) > 0)) {
            weight = selector.specificity;
          }
        }
        if (weight != null) {
          for (final declaration in rule.declarations) {
            consider(declaration, weight, false);
          }
        }
      }
      for (final declaration in _inline(element)) {
        consider(declaration, const [0, 0, 0], true);
      }
      final winner = winners['text-align'];
      var value = winner?.value;
      var source = winner?.declaration.source;
      if (value == null &&
          const {
            'p',
            'div',
            'h1',
            'h2',
            'h3',
            'h4',
            'h5',
            'h6',
            'td',
            'th',
            'tr',
            'table',
          }.contains(element.localName)) {
        final hint = element.attributes['align']?.toLowerCase();
        value = hint == 'middle' ? 'center' : hint;
        if (!const {'left', 'right', 'center', 'justify'}.contains(value)) {
          value = null;
        }
        if (value != null) source = '${context.path} (align hint)';
      }
      if (value == null || value == 'inherit' || value == 'unset') {
        value = inherited.textAlign;
        source = inherited.source;
      } else if (value == 'initial') {
        value = 'start';
      }
      var ltr = inherited.horizontalLtr;
      final dir = element.attributes['dir']?.toLowerCase();
      if (dir != null && dir != 'ltr') ltr = false;
      final direction = winners['direction']?.value;
      final writing = winners['writing-mode']?.value;
      if (direction != null && direction != 'ltr') ltr = false;
      if (writing != null && writing != 'horizontal-tb') ltr = false;
      if (!ltr) _diagnose('unsupported-layout: ${context.path}');
      // display is not inherited unless the author explicitly requests it.
      final isBlock = switch (winners['display']?.value) {
        'block' || 'list-item' => true,
        'inline' || 'initial' || 'unset' => false,
        'inherit' => inherited.isBlock,
        _ => _blockTags.contains(element.localName?.toLowerCase()),
      };
      final tag = element.localName ?? '';
      final heading = RegExp(r'^h([1-6])$').firstMatch(tag);
      final level = heading == null ? 0 : int.parse(heading[1]!);
      final inHeading = level > 0 || inherited.inHeading;
      final parentType = inherited.headingTypography;
      final root = context.document.documentElement;
      final rootFont = identical(element, root) || root == null
          ? const EpubHeadingLength(em: 1)
          : computedStyleFor(root).headingTypography.fontSize;
      String? author(String property) => winners[property]?.value;
      final listValue = author('list-style-type');
      var listType = inherited.listStyleType;
      if (listValue == 'initial') {
        listType = 'disc';
      } else if (listValue == 'inherit' || listValue == 'unset') {
        listType = inherited.listStyleType;
      } else if (listValue != null) {
        listType = listValue;
      } else if (tag == 'ol') {
        listType = switch (element.attributes['type']) {
          'a' => 'lower-alpha',
          'A' => 'upper-alpha',
          'i' => 'lower-roman',
          'I' => 'upper-roman',
          _ => 'decimal',
        };
      } else if (tag == 'ul') {
        var depth = 0;
        for (var p = parent; p != null; p = p.parent) {
          if (p.localName == 'ul' || p.localName == 'ol') depth++;
        }
        listType = depth == 0
            ? 'disc'
            : depth == 1
            ? 'circle'
            : 'square';
      }
      var size = parentType.fontSize;
      final sizeValue = author('font-size');
      if (sizeValue == 'initial') {
        size = const EpubHeadingLength(em: 1);
      } else if (sizeValue == null && level > 0) {
        size = size.scaled(const [2.0, 1.5, 1.17, 1.0, .83, .67][level - 1]);
      } else if (sizeValue == null &&
          !inHeading &&
          (tag == 'sup' || tag == 'sub')) {
        // Semantic fallback only: explicit/inherited CSS sizes are not shrunk twice.
        size = size.scaled(.75);
      } else if (sizeValue != null &&
          sizeValue != 'inherit' &&
          sizeValue != 'unset') {
        const sizes = {
          'xx-small': .6,
          'x-small': .75,
          'small': .89,
          'medium': 1.0,
          'large': 1.2,
          'x-large': 1.5,
          'xx-large': 2.0,
        };
        size = sizeValue == 'smaller'
            ? size.scaled(1 / 1.2)
            : sizeValue == 'larger'
            ? size.scaled(1.2)
            : sizes.containsKey(sizeValue)
            ? EpubHeadingLength(em: sizes[sizeValue]!)
            : EpubHeadingLength.parse(
                sizeValue,
                font: size,
                rootFont: rootFont,
              )!;
      }
      final vertical = switch (author('vertical-align')) {
        'inherit' => inherited.verticalAlign,
        'initial' || 'unset' => 'baseline',
        null =>
          tag == 'sup'
              ? 'super'
              : tag == 'sub'
              ? 'sub'
              : 'baseline',
        final String v => v,
      };
      final ownShift =
          author('vertical-align') == 'inherit' &&
              vertical != 'super' &&
              vertical != 'sub'
          ? inherited.localShift
          : switch (vertical) {
              'super' => EpubBaselineShift.fromLength(parentType.fontSize, .35),
              'sub' => EpubBaselineShift.fromLength(parentType.fontSize, -.2),
              _ =>
                EpubBaselineShift.parse(vertical, size, rootFont) ??
                    const EpubBaselineShift(),
            };
      final script =
          inHeading ||
              (inherited.script == null &&
                  (isBlock || vertical == 'baseline') &&
                  tag != 'sup' &&
                  tag != 'sub')
          ? null
          : EpubScript(
              fontSize: size,
              shift:
                  (isBlock
                      ? const EpubBaselineShift()
                      : inherited.script?.shift ?? const EpubBaselineShift()) +
                  (isBlock ? const EpubBaselineShift() : ownShift),
            );
      final weightValue = author('font-weight');
      final weight = switch (weightValue) {
        'normal' || 'initial' => 400,
        'bold' => 700,
        'bolder' =>
          parentType.weight < 350
              ? 400
              : parentType.weight < 550
              ? 700
              : 900,
        'lighter' =>
          parentType.weight < 550
              ? 100
              : parentType.weight < 750
              ? 400
              : 700,
        'inherit' || 'unset' => parentType.weight,
        null =>
          level > 0 || tag == 'b' || tag == 'strong' ? 700 : parentType.weight,
        _ => int.parse(weightValue),
      };
      final parentEmphasis = inherited.emphasis;
      final authorWeight = weightValue == null
          ? (tag == 'b' || tag == 'strong' ? 700 : parentEmphasis.weight)
          : weightValue == 'inherit' || weightValue == 'unset'
          ? parentEmphasis.weight
          : weight;
      final italic = switch (author('font-style')) {
        'normal' || 'initial' => false,
        'italic' || 'oblique' => true,
        'inherit' || 'unset' => parentEmphasis.italic,
        _ => tag == 'i' || tag == 'em' ? true : parentEmphasis.italic,
      };
      var factor = parentType.lineHeightFactor;
      var lineHeight = parentType.lineHeight;
      final heightValue = author('line-height');
      if (heightValue == 'normal' || heightValue == 'initial') {
        factor = 1.2;
        lineHeight = null;
      } else if (heightValue != null &&
          heightValue != 'inherit' &&
          heightValue != 'unset') {
        final number = double.tryParse(heightValue);
        if (number != null) {
          factor = number;
          lineHeight = null;
        } else {
          lineHeight = EpubHeadingLength.parse(
            heightValue,
            font: size,
            rootFont: rootFont,
          );
        }
      }
      EpubHeadingLength margin(
        String property,
        EpubHeadingLength parentMargin,
      ) {
        final v = author(property);
        if (v == 'inherit') return parentMargin;
        if (v == 'initial' || v == 'unset') return const EpubHeadingLength();
        if (v == null) {
          return level == 0
              ? const EpubHeadingLength()
              : size.scaled(const [.67, .83, 1.0, 1.33, 1.67, 2.33][level - 1]);
        }
        return EpubHeadingLength.parse(
          v,
          font: size,
          rootFont: rootFont,
          percentageOfWidth: true,
        )!;
      }

      EpubParagraphLength? paragraphLength(
        String property,
        EpubParagraphLength? parentValue, {
        bool inherits = false,
      }) {
        final v = author(property);
        if (v == 'inherit' || inherits && (v == null || v == 'unset')) {
          return parentValue;
        }
        if (v == null) return null;
        if (v == 'initial' || v == 'unset') return const EpubParagraphLength();
        return EpubParagraphLength.parse(v, font: size, rootFont: rootFont);
      }

      EpubHeadingLength? imageLength(
        String property,
        EpubHeadingLength? parent,
      ) {
        final value = author(property);
        if (value == 'inherit') return parent;
        if (value != null) {
          return EpubHeadingLength.parse(
            value,
            font: size,
            rootFont: rootFont,
            percentageOfWidth: true,
          );
        }
        if ((tag == 'img' || tag == 'image') &&
            (property == 'width' || property == 'height')) {
          final hint = element.attributes[property]?.trim();
          if (hint != null) {
            final pixels = double.tryParse(hint);
            if (pixels != null && pixels.isFinite && pixels >= 0) {
              return EpubHeadingLength(px: pixels);
            }
            _diagnose(
              'unsupported-image-attribute: ${context.path}: $property: $hint',
            );
          }
        }
        return null;
      }

      return EpubComputedStyle(
        value,
        source,
        ltr,
        listStyleType: listType,
        isBlock: isBlock,
        isHidden:
            inherited.isHidden ||
            winners['display']?.value == 'none' ||
            element.attributes.containsKey('hidden'),
        headingTypography: EpubHeadingTypography(
          fontSize: size,
          weight: weight,
          lineHeightFactor: factor,
          lineHeight: lineHeight,
        ),
        emphasis: EpubEmphasis(weight: authorWeight, italic: italic),
        script: script,
        verticalAlign: vertical,
        localShift: ownShift,
        inHeading: inHeading,
        image: EpubImageStyle(
          width: imageLength('width', inherited.image.width),
          height: imageLength('height', inherited.image.height),
          maxWidth: imageLength('max-width', inherited.image.maxWidth),
          maxHeight: imageLength('max-height', inherited.image.maxHeight),
        ),
        textIndent: paragraphLength(
          'text-indent',
          inherited.textIndent,
          inherits: true,
        ),
        marginLeft:
            paragraphLength('margin-left', inherited.marginLeft) ??
            const EpubParagraphLength(),
        marginRight:
            paragraphLength('margin-right', inherited.marginRight) ??
            const EpubParagraphLength(),
        hasAuthorLineHeight:
            heightValue != null &&
                heightValue != 'inherit' &&
                heightValue != 'unset' ||
            inherited.hasAuthorLineHeight,
        hasMarginTop: author('margin-top') != null,
        hasMarginBottom: author('margin-bottom') != null,
        headingMarginTop: margin('margin-top', inherited.headingMarginTop),
        headingMarginBottom: margin(
          'margin-bottom',
          inherited.headingMarginBottom,
        ),
      );
    });
  }
}

bool _validHeadingValue(String property, String value) {
  if (const {'inherit', 'initial', 'unset'}.contains(value)) return true;
  if (property == 'font-weight') {
    return const {
      'normal',
      'bold',
      'bolder',
      'lighter',
      '100',
      '200',
      '300',
      '400',
      '500',
      '600',
      '700',
      '800',
      '900',
    }.contains(value);
  }
  if (property == 'font-size' &&
      const {
        'smaller',
        'larger',
        'xx-small',
        'x-small',
        'small',
        'medium',
        'large',
        'x-large',
        'xx-large',
      }.contains(value)) {
    return true;
  }
  if (property == 'line-height') {
    if (value == 'normal') return true;
    final number = double.tryParse(value);
    if (number != null) return number.isFinite && number >= 0;
  }
  return EpubHeadingLength.parse(value, font: const EpubHeadingLength(em: 1)) !=
      null;
}

class _Declaration {
  final ast.Declaration node;
  final String source;
  final int order;
  const _Declaration(this.node, this.source, this.order);
  // The expression span can stop before the numeric token's unit. Retain the
  // complete declaration value for lengths and shorthands.
  String get value =>
      (const {
                'font-size',
                'font-weight',
                'vertical-align',
                'line-height',
                'margin',
                'margin-top',
                'margin-bottom',
                'margin-left',
                'margin-right',
                'text-indent',
                'width',
                'height',
                'max-width',
                'max-height',
              }.contains(node.property.toLowerCase())
              ? node.span.text
                    .split(':')
                    .skip(1)
                    .join(':')
                    .replaceFirst(
                      RegExp(r'!\s*important\s*$', caseSensitive: false),
                      '',
                    )
              : node.expression?.span?.text ?? '')
          .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), ' ')
          .trim()
          .toLowerCase();
}

class _Candidate {
  final _Declaration declaration;
  final List<int> specificity;
  final bool inline;
  final String? expandedValue;
  const _Candidate(
    this.declaration,
    this.specificity,
    this.inline, [
    this.expandedValue,
  ]);
  String get value => expandedValue ?? declaration.value;
  int compareTo(_Candidate other) => _compare(
    [
      declaration.node.important ? 1 : 0,
      inline ? 1 : 0,
      ...specificity,
      declaration.order,
    ],
    [
      other.declaration.node.important ? 1 : 0,
      other.inline ? 1 : 0,
      ...other.specificity,
      other.declaration.order,
    ],
  );
}

int _compare(List<int> a, List<int> b) {
  for (var i = 0; i < a.length; i++) {
    final result = a[i].compareTo(b[i]);
    if (result != 0) return result;
  }
  return 0;
}

class _Rule {
  final List<_Selector> selectors;
  final List<_Declaration> declarations;
  const _Rule(this.selectors, this.declarations);
}

/// Structural selector state is scoped to one immutable document and resolver.
/// Parent indexes are built once on first use; identity maps avoid relying on
/// DOM equality implementations when the same tag appears repeatedly.
class _StructuralMatchCache {
  final Map<dom.Node, _ElementSiblingIndex> _parents = HashMap.identity();
  final Map<dom.Element, bool> _empty = HashMap.identity();

  _ElementSiblingIndex forParent(dom.Node parent) =>
      _parents.putIfAbsent(parent, () {
        final elements = parent.nodes.whereType<dom.Element>().toList();
        final indexes = HashMap<dom.Element, int>.identity();
        for (var i = 0; i < elements.length; i++) {
          indexes[elements[i]] = i;
        }
        return _ElementSiblingIndex(count: elements.length, indexes: indexes);
      });

  bool isEmpty(dom.Element element) => _empty.putIfAbsent(element, () {
    // Preserve the existing definition exactly: element children and non-empty
    // text make an element non-empty; comments and empty text do not.
    return !element.nodes.any(
      (node) => node is dom.Element || node is dom.Text && node.text.isNotEmpty,
    );
  });
}

class _ElementSiblingIndex {
  final int count;
  final Map<dom.Element, int> indexes;

  const _ElementSiblingIndex({required this.count, required this.indexes});
}

class _Selector {
  final List<List<ast.SimpleSelector>> compounds;
  final List<bool> childRelations;
  final List<int> specificity;
  const _Selector(this.compounds, this.childRelations, this.specificity);

  static _Selector? compile(ast.Selector selector) {
    final compounds = <List<ast.SimpleSelector>>[[]];
    final children = <bool>[];
    final weight = [0, 0, 0];
    for (final sequence in selector.simpleSelectorSequences) {
      if (!sequence.isCombinatorNone) {
        if (compounds.last.isEmpty ||
            (!sequence.isCombinatorGreater &&
                !sequence.isCombinatorDescendant)) {
          return null;
        }
        children.add(sequence.isCombinatorGreater);
        compounds.add([]);
      }
      final simple = sequence.simpleSelector;
      if (simple is ast.ElementSelector) {
        if (!simple.isWildcard) weight[2]++;
      } else if (simple is ast.IdSelector) {
        weight[0]++;
      } else if (simple is ast.ClassSelector) {
        weight[1]++;
      } else if (simple is ast.AttributeSelector) {
        final op = simple.matchOperator();
        final name = simple.name.toLowerCase();
        if (op == null || name.contains(':') || name.contains('|')) return null;
        if (op.isNotEmpty &&
            !const {
              'id',
              'class',
              'name',
              'title',
              'href',
              'src',
              'style',
              'role',
            }.contains(name) &&
            !name.startsWith('data-')) {
          return null;
        }
        weight[1]++;
      } else if (simple.runtimeType == ast.PseudoClassSelector &&
          const {
            'root',
            'first-child',
            'last-child',
            'only-child',
            'empty',
          }.contains(simple.name.toLowerCase())) {
        weight[1]++;
      } else {
        return null;
      }
      compounds.last.add(simple);
    }
    if (compounds.last.isEmpty) return null;
    return _Selector(compounds, children, weight);
  }

  bool matches(dom.Element element, _StructuralMatchCache structuralCache) {
    bool matchAt(dom.Element node, int index) {
      if (!compounds[index].every(
        (simple) => _simpleMatches(simple, node, structuralCache),
      )) {
        return false;
      }
      if (index == 0) return true;
      final parent = node.parent;
      if (childRelations[index - 1]) {
        return parent != null && matchAt(parent, index - 1);
      }
      for (
        var ancestor = parent;
        ancestor != null;
        ancestor = ancestor.parent
      ) {
        if (matchAt(ancestor, index - 1)) return true;
      }
      return false;
    }

    return matchAt(element, compounds.length - 1);
  }

  static bool _simpleMatches(
    ast.SimpleSelector simple,
    dom.Element element,
    _StructuralMatchCache structuralCache,
  ) {
    if (simple is ast.ElementSelector) {
      return simple.isWildcard ||
          element.localName?.toLowerCase() == simple.name.toLowerCase();
    }
    if (simple is ast.IdSelector) return element.id == simple.name;
    if (simple is ast.ClassSelector) {
      return element.classes.contains(simple.name);
    }
    if (simple is ast.AttributeSelector) {
      final value = element.attributes[simple.name.toLowerCase()];
      if (value == null) return false;
      final op = simple.matchOperator();
      if (op == '') return true;
      final expected = simple.value is ast.Identifier
          ? (simple.value as ast.Identifier).name
          : simple.value.toString();
      return switch (op) {
        '=' => value == expected,
        '~=' =>
          expected.isNotEmpty &&
              !RegExp(r'[\t\n\f\r ]').hasMatch(expected) &&
              value.split(RegExp(r'[\t\n\f\r ]+')).contains(expected),
        '|=' => value == expected || value.startsWith('$expected-'),
        '^=' => expected.isNotEmpty && value.startsWith(expected),
        r'$=' => expected.isNotEmpty && value.endsWith(expected),
        '*=' => expected.isNotEmpty && value.contains(expected),
        _ => false,
      };
    }
    return switch (simple.name.toLowerCase()) {
      'root' => element.parentNode is dom.Document,
      'first-child' =>
        element.parentNode != null &&
            structuralCache.forParent(element.parentNode!).indexes[element] ==
                0,
      'last-child' =>
        element.parentNode != null &&
            structuralCache.forParent(element.parentNode!).indexes[element] ==
                structuralCache.forParent(element.parentNode!).count - 1,
      'only-child' =>
        element.parentNode != null &&
            structuralCache.forParent(element.parentNode!).count == 1 &&
            structuralCache.forParent(element.parentNode!).indexes[element] ==
                0,
      'empty' => structuralCache.isEmpty(element),
      _ => false,
    };
  }
}
