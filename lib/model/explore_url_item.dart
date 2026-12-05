import 'dart:convert';

import '../analyzer/analyze_rule.dart';
import '../analyzer/js_runtime.dart';
import '../utils/logger.dart';
import '../utils/source_info_map_store.dart';
import '../utils/url_utils.dart';

/// The kind of control emitted by a dynamic discovery rule.
enum ExploreUrlItemType { url, header, toggle, select }

/// One option exposed by a dynamic select control.
class ExploreUrlOption {
  final String label;
  final String value;
  final String url;
  final bool selected;

  const ExploreUrlOption({
    required this.label,
    this.value = '',
    this.url = '',
    this.selected = false,
  });
}

/// 发现页 URL 条目，解析自 BookSource.exploreUrl。
class ExploreUrlItem {
  final String title;
  final String url;
  final int flexGrow;
  final double flexBasisPercent;
  final ExploreUrlItemType type;
  final List<ExploreUrlOption> options;
  final bool? toggleValue;
  final String? selectedValue;
  final Map<String, dynamic> style;

  const ExploreUrlItem({
    required this.title,
    required this.url,
    this.flexGrow = 1,
    this.flexBasisPercent = 0.25,
    this.type = ExploreUrlItemType.url,
    this.options = const [],
    this.toggleValue,
    this.selectedValue,
    this.style = const {},
  });

  bool get isHeader =>
      type == ExploreUrlItemType.header ||
      (type == ExploreUrlItemType.url && url.isEmpty);

  bool get isToggle => type == ExploreUrlItemType.toggle;

  bool get isSelect => type == ExploreUrlItemType.select;

  /// 兼容源项目的发现地址格式：
  /// JSON 数组、`标题::URL` 列表、`@js:`/`<js>` 动态生成和单个 URL。
  static List<ExploreUrlItem> parse(
    String? exploreUrl,
    String bookSourceUrl, {
    Map<String, dynamic>? sourceInfo,
  }) {
    if (exploreUrl == null || exploreUrl.trim().isEmpty) return [];

    final cleanUrl = _cleanBaseUrl(bookSourceUrl);
    final baseUri = Uri.tryParse(cleanUrl);
    final dynamicResult = _evaluateDynamicExplore(
      exploreUrl.trim(),
      cleanUrl,
      sourceInfo,
    );
    if (dynamicResult.items.isNotEmpty) {
      return dynamicResult.items
          .map(
            (item) => ExploreUrlItem(
              title: item.title,
              url: _resolveUrl(item.url, baseUri, cleanUrl),
              flexGrow: item.flexGrow,
              flexBasisPercent: item.flexBasisPercent,
              type: item.type,
              options: item.options
                  .map(
                    (option) => ExploreUrlOption(
                      label: option.label,
                      value: option.value,
                      url: _resolveUrl(option.url, baseUri, cleanUrl),
                      selected: option.selected,
                    ),
                  )
                  .toList(growable: false),
              toggleValue: item.toggleValue,
              selectedValue: item.selectedValue,
              style: item.style,
            ),
          )
          .toList();
    }

    var rule = dynamicResult.text ?? exploreUrl.trim();

    if (UrlUtils.isDynamicScriptRule(rule)) {
      return [ExploreUrlItem(title: '动态发现', url: rule)];
    }

    if (rule.startsWith('[')) {
      try {
        final list = json.decode(rule) as List;
        return list
            .whereType<Map>()
            .map(_itemFromMap)
            .whereType<_DynamicExploreItem>()
            .map(
              (item) => ExploreUrlItem(
                title: item.title,
                url: _resolveUrl(item.url, baseUri, cleanUrl),
                flexGrow: item.flexGrow,
                flexBasisPercent: item.flexBasisPercent,
                type: item.type,
                options: item.options
                    .map(
                      (option) => ExploreUrlOption(
                        label: option.label,
                        value: option.value,
                        url: _resolveUrl(option.url, baseUri, cleanUrl),
                        selected: option.selected,
                      ),
                    )
                    .toList(growable: false),
                toggleValue: item.toggleValue,
                selectedValue: item.selectedValue,
                style: item.style,
              ),
            )
            .toList();
      } catch (_) {}
    }

    final textItems = _parseTextKinds(rule, baseUri, cleanUrl);
    if (textItems.isNotEmpty) return textItems;

    if (rule.startsWith('http://') || rule.startsWith('https://')) {
      return [ExploreUrlItem(title: '发现', url: rule)];
    }

    return [
      ExploreUrlItem(title: '发现', url: _resolveUrl(rule, baseUri, cleanUrl)),
    ];
  }

  static _DynamicExploreResult _evaluateDynamicExplore(
    String exploreUrl,
    String baseUrl,
    Map<String, dynamic>? sourceInfo,
  ) {
    try {
      String? jsCode;
      final lowerExploreUrl = exploreUrl.toLowerCase();
      if (lowerExploreUrl.startsWith('@js:')) {
        jsCode = exploreUrl.substring(4);
      } else if (lowerExploreUrl.startsWith('<js>')) {
        final end = lowerExploreUrl.lastIndexOf('</js>');
        if (end > 4) jsCode = exploreUrl.substring(4, end);
      }
      if (jsCode == null || jsCode.trim().isEmpty) {
        return _DynamicExploreResult(text: exploreUrl);
      }

      final items = <_DynamicExploreItem>[];
      final runtime = JsRuntime.acquire();
      try {
        final infoMap = SourceInfoMapStore.infoMapForSourceUrl(baseUrl);
        final globals = {
          'baseUrl': baseUrl,
          'source': {
            'bookSourceUrl': baseUrl,
            'sourceUrl': baseUrl,
            ...?sourceInfo,
          },
        };
        final messageHandlers = <String, String Function(dynamic)>{
          'exploreUi': (args) {
            final item = _decodeUiMessage(args);
            if (item != null) items.add(item);
            return '';
          },
          'infoMap': (args) {
            final updated = _decodeInfoMapMessage(args);
            if (updated != null) {
              SourceInfoMapStore.saveInMemory(baseUrl, updated);
            }
            return '';
          },
        };

        var result = runtime.evaluateWithContext(
          _wrapDynamicExpressionScript(jsCode),
          globals: globals,
          messageHandlers: messageHandlers,
          prelude: _dynamicExplorePrelude(baseUrl, infoMap),
        );
        if (items.isNotEmpty) {
          return _DynamicExploreResult(items: items);
        }

        var value = result?.toString().trim() ?? '';
        if (_isJsError(value)) {
          items.clear();
          result = runtime.evaluateWithContext(
            _wrapDynamicScript(jsCode),
            globals: globals,
            messageHandlers: messageHandlers,
            prelude: _dynamicExplorePrelude(baseUrl, infoMap),
          );
          if (items.isNotEmpty) {
            return _DynamicExploreResult(items: items);
          }
          value = result?.toString().trim() ?? '';
        }

        if (value.isNotEmpty &&
            value != 'null' &&
            value != 'undefined' &&
            !_isJsError(value)) {
          final resultItems = _parseDynamicUiResult(value);
          if (resultItems.isNotEmpty) {
            return _DynamicExploreResult(items: resultItems);
          }
        }
      } finally {
        JsRuntime.release(runtime);
      }

      final rule = AnalyzeRule(baseUrl: baseUrl)
        ..setSource({
          for (final entry
              in (sourceInfo ?? {'bookSourceUrl': baseUrl}).entries)
            entry.key: entry.value?.toString() ?? '',
        })
        ..setContent('');
      final result = rule.getString('@js:$jsCode').trim();
      if (result.isNotEmpty) {
        final resultItems = _parseDynamicUiResult(result);
        if (resultItems.isNotEmpty) {
          return _DynamicExploreResult(items: resultItems);
        }
      }
    } on SourceJsLibraryException {
      rethrow;
    } catch (e) {
      LogHelper.warning('[发现] 动态发现页脚本执行失败，使用原始规则兜底', error: e);
    }

    final staticItems = _parseStaticDynamicUi(exploreUrl);
    if (staticItems.isNotEmpty) {
      return _DynamicExploreResult(items: staticItems);
    }
    return _DynamicExploreResult(text: exploreUrl);
  }

  static List<ExploreUrlItem> _parseTextKinds(
    String rule,
    Uri? baseUri,
    String fallbackBase,
  ) {
    final parts = rule
        .split(RegExp(r'(&&|\r?\n)+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.length <= 1 && !rule.contains('::')) return [];

    final items = <ExploreUrlItem>[];
    for (final part in parts) {
      final splitIndex = part.indexOf('::');
      if (splitIndex < 0) {
        items.add(ExploreUrlItem(title: part, url: ''));
        continue;
      }
      final title = part.substring(0, splitIndex).trim();
      final url = part.substring(splitIndex + 2).trim();
      items.add(
        ExploreUrlItem(
          title: title,
          url: _resolveUrl(url, baseUri, fallbackBase),
        ),
      );
    }
    return items;
  }

  static String _wrapDynamicExpressionScript(String script) {
    final encoded = json.encode(script.trim());
    // A top-level return is valid source syntax but needs a function body.
    // Handle that parse fallback inside this call so a healthy library realm
    // is not discarded as though its initialization had failed.
    return '(function() { try { return eval($encoded); } '
        'catch (error) { if (!(error instanceof SyntaxError)) throw error; '
        'return ${_wrapDynamicScript(script)}; } })()';
  }

  static String _wrapDynamicScript(String script) {
    final trimmed = script.trim();
    if (trimmed.startsWith('(function') && trimmed.endsWith(')()')) {
      return trimmed;
    }
    return '(function() { $trimmed })()';
  }

  static String _resolveUrl(String url, Uri? baseUri, String fallbackBase) {
    if (url.isEmpty) return '';
    if (baseUri != null) return UrlUtils.absolute(url, baseUri.toString());
    return UrlUtils.absolute(url, fallbackBase);
  }

  static String _dynamicExplorePrelude(
    String baseUrl,
    Map<String, String> infoMap,
  ) {
    final escapedBaseUrl = json.encode(baseUrl);
    final encodedInfoMap = json.encode(infoMap);
    return '''
      function __emitExploreUi(item) {
        try {
          if (typeof sendMessage === 'function' && typeof __dartChannels !== 'undefined') {
            sendMessage(__dartChannels.exploreUi, JSON.stringify(item || {}));
          }
        } catch(e) {}
        return item;
      }
      function getHostUrl(javaObj, sourceObj) { return $escapedBaseUrl; }
      function newUrl(title, url, style) {
        return {type: 'url', title: String(title || ''), url: String(url || ''), style: style || {}};
      }
      function newButton(title, url, style) { return newUrl(title, url, style); }
      function newTitle(title, style) {
        return {type: 'title', title: String(title || ''), url: '', style: style || {}};
      }
      function newText(title, style) { return newTitle(title, style); }
      function __dynamicControl(type, title, value, style) {
        var item = {type: type, title: String(title || ''), url: '', style: {}};
        if (typeof value === 'string' || typeof value === 'number') {
          item.url = String(value);
        } else if (Array.isArray(value)) {
          item.options = value;
        } else if (value && typeof value === 'object') {
          if (value.url !== undefined || value.href !== undefined) {
            item.url = String(value.url || value.href || '');
          }
          if (value.options !== undefined) item.options = value.options;
          if (value.items !== undefined) item.options = value.items;
          if (value.values !== undefined) item.options = value.values;
          if (value.checked !== undefined) item.checked = value.checked;
          if (value.selected !== undefined) item.selected = value.selected;
          if (value.value !== undefined) item.value = value.value;
        }
        if (style && typeof style === 'object' && !Array.isArray(style)) {
          item.style = style;
          if (style.options !== undefined && item.options === undefined) item.options = style.options;
          if (style.items !== undefined && item.options === undefined) item.options = style.items;
          if (style.values !== undefined && item.options === undefined) item.options = style.values;
          if (style.checked !== undefined && item.checked === undefined) item.checked = style.checked;
          if (style.selected !== undefined && item.selected === undefined) item.selected = style.selected;
          if (style.value !== undefined && item.value === undefined) item.value = style.value;
        } else if (type === 'toggle' && typeof style === 'boolean') {
          item.checked = style;
        }
        return item;
      }
      function newToggle(title, url, style) { return __dynamicControl('toggle', title, url, style); }
      function newSelect(title, url, style) { return __dynamicControl('select', title, url, style); }
      function pushUI(item) {
        if (Array.isArray(item)) {
          for (var i = 0; i < item.length; i++) pushUI(item[i]);
          return item;
        }
        return __emitExploreUi(item);
      }
      if (typeof java === 'undefined' || java === null) { var java = {}; }
      java.pushUI = pushUI;
      java.clearUI = function() { return true; };
      java.refreshExplore = function() { return true; };
      java.newUrl = newUrl;
      java.newButton = newButton;
      java.newTitle = newTitle;
      java.newText = newText;
      java.newToggle = newToggle;
      java.newSelect = newSelect;
      java.getHostUrl = function() { return $escapedBaseUrl; };
      if (typeof source === 'undefined' || source === null) {
        var source = {bookSourceUrl: $escapedBaseUrl, sourceUrl: $escapedBaseUrl};
      }
      var __infoMapData = $encodedInfoMap;
      function __syncInfoMap() {
        try {
          if (typeof sendMessage === 'function' &&
              typeof __dartChannels !== 'undefined' &&
              __dartChannels.infoMap) {
            sendMessage(__dartChannels.infoMap, JSON.stringify(__infoMapData || {}));
          }
        } catch(e) {}
      }
      var infoMap = {
        _data: __infoMapData,
        get: function(key) { return this._data[key] || ''; },
        put: function(key, value) {
          key = String(key || '');
          value = value === undefined || value === null ? '' : String(value);
          if (key) this._data[key] = value;
          __syncInfoMap();
          return value;
        },
        save: function() { __syncInfoMap(); return true; },
        clear: function() { this._data = {}; __infoMapData = this._data; __syncInfoMap(); return true; },
        remove: function(key) { delete this._data[String(key || '')]; __syncInfoMap(); return true; }
      };
    ''';
  }

  static List<_DynamicExploreItem> _parseStaticDynamicUi(String exploreUrl) {
    final lower = exploreUrl.trimLeft().toLowerCase();
    if (!lower.startsWith('@js:') && !lower.startsWith('<js>')) return [];

    final items = <_DynamicExploreItem>[];
    final titlePattern = RegExp(
      r'''(?:java\.)?(?:pushUI\s*\(\s*)?(?:java\.)?new(?:Title|Text)\s*\(\s*["']([^"']+)["']''',
      caseSensitive: false,
      dotAll: true,
    );
    final urlPattern = RegExp(
      r'''(?:java\.)?(?:pushUI\s*\(\s*)?(?:java\.)?new(Url|Button|Toggle|Select)\s*\(\s*["']([^"']+)["']\s*,\s*["']([^"']*)["']''',
      caseSensitive: false,
      dotAll: true,
    );

    final matches = <_StaticMatch>[];
    for (final match in titlePattern.allMatches(exploreUrl)) {
      matches.add(
        _StaticMatch(
          match.start,
          _DynamicExploreItem(
            title: match.group(1) ?? '',
            url: '',
            type: ExploreUrlItemType.header,
          ),
        ),
      );
    }
    for (final match in urlPattern.allMatches(exploreUrl)) {
      matches.add(
        _StaticMatch(
          match.start,
          _DynamicExploreItem(
            title: match.group(2) ?? '',
            url: match.group(3) ?? '',
            type: _typeFromValue(match.group(1)),
          ),
        ),
      );
    }
    matches.sort((a, b) => a.index.compareTo(b.index));
    for (final match in matches) {
      if (match.item.title.isNotEmpty) items.add(match.item);
    }
    if (items.isNotEmpty) return items;

    final returnMatch = RegExp(
      r'''return\s+(["'])([\[{].*[\]}])\1''',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(exploreUrl);
    if (returnMatch != null) {
      return _parseDynamicUiResult(returnMatch.group(2) ?? '');
    }
    return [];
  }

  static List<_DynamicExploreItem> _parseDynamicUiResult(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return [];
    try {
      final decoded = json.decode(trimmed);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map(_itemFromMap)
            .whereType<_DynamicExploreItem>()
            .toList();
      }
      if (decoded is Map) {
        final item = _itemFromMap(decoded);
        return item == null ? [] : [item];
      }
    } catch (_) {}
    return [];
  }

  static _DynamicExploreItem? _decodeUiMessage(dynamic args) {
    try {
      final decoded = args is Map
          ? args
          : args is String
          ? json.decode(args)
          : json.decode(args.toString());
      if (decoded is Map) return _itemFromMap(decoded);
    } catch (_) {}
    return null;
  }

  static Map<String, String>? _decodeInfoMapMessage(dynamic args) {
    try {
      final decoded = args is Map
          ? args
          : args is String
          ? json.decode(args)
          : json.decode(args.toString());
      if (decoded is Map) {
        return decoded.map(
          (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
        );
      }
    } catch (_) {}
    return null;
  }

  static _DynamicExploreItem? _itemFromMap(Map item) {
    final title =
        item['title']?.toString() ??
        item['text']?.toString() ??
        item['name']?.toString() ??
        '';
    if (title.isEmpty) return null;
    final style = _asStringDynamicMap(item['style']);
    final rawType = item['type'] ?? item['kind'] ?? item['control'];
    final optionsSource =
        item['options'] ??
        item['items'] ??
        item['values'] ??
        style['options'] ??
        style['items'] ??
        style['values'];
    var type = _typeFromValue(rawType);
    final options = _parseOptions(optionsSource);
    if (type == ExploreUrlItemType.url && options.isNotEmpty) {
      type = ExploreUrlItemType.select;
    }

    var url = _stringValue(item['url'] ?? item['href']);
    var normalizedOptions = options;
    if (type == ExploreUrlItemType.select &&
        normalizedOptions.isEmpty &&
        _looksLikeOptionList(url)) {
      final parsedText = _parseOptionText(url);
      if (parsedText.isNotEmpty) {
        normalizedOptions = parsedText;
        url = '';
      }
    }

    final rawToggle =
        item['checked'] ??
        item['enabled'] ??
        (item['selected'] is bool ? item['selected'] : null) ??
        style['checked'] ??
        style['enabled'] ??
        (style['selected'] is bool ? style['selected'] : null) ??
        (type == ExploreUrlItemType.toggle && item['value'] is bool
            ? item['value']
            : null);
    final toggleValue = _toBool(rawToggle);
    final selectedRaw =
        item['selectedValue'] ??
        (type == ExploreUrlItemType.select ? item['value'] : null) ??
        style['selectedValue'] ??
        (type == ExploreUrlItemType.select ? style['value'] : null);
    var selectedValue = _nullableString(selectedRaw);
    if (selectedValue == null &&
        type == ExploreUrlItemType.select &&
        item['selectedIndex'] != null) {
      final index = _toInt(item['selectedIndex']);
      if (index != null && index >= 0 && index < normalizedOptions.length) {
        selectedValue = normalizedOptions[index].value;
      }
    }
    if (selectedValue == null && type == ExploreUrlItemType.select) {
      final selectedOption = normalizedOptions.where(
        (option) => option.selected,
      );
      if (selectedOption.isNotEmpty) selectedValue = selectedOption.first.value;
    }

    if (type == ExploreUrlItemType.header ||
        (type == ExploreUrlItemType.url && url.isEmpty)) {
      url = '';
      type = ExploreUrlItemType.header;
    }
    return _DynamicExploreItem(
      title: title,
      url: url,
      type: type,
      options: normalizedOptions,
      toggleValue: toggleValue,
      selectedValue: selectedValue,
      style: style,
      flexGrow: _toInt(style['layout_flexGrow']) ?? 1,
      flexBasisPercent: _toDouble(style['layout_flexBasisPercent']) ?? 0.25,
    );
  }

  static ExploreUrlItemType _typeFromValue(dynamic value) {
    final normalized = value?.toString().trim().toLowerCase() ?? '';
    switch (normalized) {
      case 'header':
      case 'title':
      case 'text':
        return ExploreUrlItemType.header;
      case 'toggle':
      case 'switch':
      case 'checkbox':
        return ExploreUrlItemType.toggle;
      case 'select':
      case 'dropdown':
      case 'spinner':
        return ExploreUrlItemType.select;
      default:
        return ExploreUrlItemType.url;
    }
  }

  static Map<String, dynamic> _asStringDynamicMap(dynamic value) {
    if (value is! Map) return <String, dynamic>{};
    return value.map((key, value) => MapEntry(key.toString(), value));
  }

  static String _stringValue(dynamic value) {
    if (value is Map) {
      return _stringValue(value['url'] ?? value['href'] ?? value['link']);
    }
    return value?.toString() ?? '';
  }

  static String? _nullableString(dynamic value) {
    if (value == null || value is bool) return null;
    final string = value.toString();
    return string.isEmpty ? null : string;
  }

  static bool? _toBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      switch (value.trim().toLowerCase()) {
        case 'true':
        case 'on':
        case 'yes':
        case '1':
          return true;
        case 'false':
        case 'off':
        case 'no':
        case '0':
          return false;
      }
    }
    return null;
  }

  static int? _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  static double? _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  static List<ExploreUrlOption> _parseOptions(dynamic value) {
    if (value == null) return const [];
    if (value is String) return _parseOptionText(value);

    final options = <ExploreUrlOption>[];
    if (value is Map) {
      for (final entry in value.entries) {
        final key = entry.key?.toString() ?? '';
        final raw = entry.value;
        if (raw is Map) {
          final parsed = _parseOptionMap(raw, fallbackLabel: key);
          if (parsed != null) options.add(parsed);
        } else {
          final url = _stringValue(raw);
          if (key.isNotEmpty || url.isNotEmpty) {
            options.add(
              ExploreUrlOption(
                label: key.isEmpty ? url : key,
                value: key,
                url: url,
              ),
            );
          }
        }
      }
      return options;
    }

    if (value is Iterable) {
      for (final raw in value) {
        if (raw is Map) {
          final parsed = _parseOptionMap(raw);
          if (parsed != null) options.add(parsed);
        } else {
          final option = _parseOptionScalar(raw);
          if (option != null) options.add(option);
        }
      }
    }
    return options;
  }

  static ExploreUrlOption? _parseOptionMap(
    Map raw, {
    String fallbackLabel = '',
  }) {
    final label = _stringValue(
      raw['label'] ??
          raw['title'] ??
          raw['text'] ??
          raw['name'] ??
          raw['key'] ??
          fallbackLabel,
    );
    final value = _stringValue(raw['value'] ?? raw['key'] ?? label);
    final url = _stringValue(raw['url'] ?? raw['href'] ?? raw['link']);
    if (label.isEmpty && value.isEmpty && url.isEmpty) return null;
    return ExploreUrlOption(
      label: label.isEmpty ? value : label,
      value: value.isEmpty ? label : value,
      url: url,
      selected: _toBool(raw['selected'] ?? raw['checked']) ?? false,
    );
  }

  static ExploreUrlOption? _parseOptionScalar(dynamic raw) {
    final text = raw?.toString().trim() ?? '';
    if (text.isEmpty) return null;
    final split = _splitOption(text);
    if (split == null) return ExploreUrlOption(label: text, value: text);
    return ExploreUrlOption(label: split.$1, value: split.$1, url: split.$2);
  }

  static List<ExploreUrlOption> _parseOptionText(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return const [];
    final parts = trimmed
        .split(RegExp(r'\|\||\r?\n|&&'))
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty);
    return parts
        .map(_parseOptionScalar)
        .whereType<ExploreUrlOption>()
        .toList(growable: false);
  }

  static bool _looksLikeOptionList(String value) {
    return value.contains('||') ||
        value.contains('&&') ||
        value.contains('::') ||
        value.contains('=>') ||
        value.contains('=') ||
        value.contains('\n');
  }

  static (String, String)? _splitOption(String value) {
    for (final separator in const ['::', '=>', '=']) {
      final index = value.indexOf(separator);
      if (index > 0) {
        final label = value.substring(0, index).trim();
        final url = value.substring(index + separator.length).trim();
        if (label.isNotEmpty && url.isNotEmpty) return (label, url);
      }
    }
    return null;
  }

  static bool _isJsError(String value) {
    return value.contains('ReferenceError') ||
        value.contains('SyntaxError') ||
        value.contains('TypeError');
  }

  /// 清理 bookSourceUrl 中的 Legado 自定义后缀（如 ##@xxx）。
  static String _cleanBaseUrl(String url) {
    final hashIdx = url.indexOf('##');
    if (hashIdx > 0) url = url.substring(0, hashIdx);
    url = url.trim();
    if (url.endsWith('/')) url = url.substring(0, url.length - 1);
    return url;
  }
}

class _DynamicExploreResult {
  final List<_DynamicExploreItem> items;
  final String? text;

  const _DynamicExploreResult({this.items = const [], this.text});
}

class _DynamicExploreItem {
  final String title;
  final String url;
  final int flexGrow;
  final double flexBasisPercent;
  final ExploreUrlItemType type;
  final List<ExploreUrlOption> options;
  final bool? toggleValue;
  final String? selectedValue;
  final Map<String, dynamic> style;

  const _DynamicExploreItem({
    required this.title,
    required this.url,
    this.flexGrow = 1,
    this.flexBasisPercent = 0.25,
    this.type = ExploreUrlItemType.url,
    this.options = const [],
    this.toggleValue,
    this.selectedValue,
    this.style = const {},
  });
}

class _StaticMatch {
  final int index;
  final _DynamicExploreItem item;

  const _StaticMatch(this.index, this.item);
}
