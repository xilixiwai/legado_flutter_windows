import 'dart:convert';

import '../analyzer/analyze_rule.dart';
import '../analyzer/js_runtime.dart';
import '../utils/logger.dart';
import '../utils/source_info_map_store.dart';
import '../utils/url_utils.dart';

/// 发现页 URL 条目，解析自 BookSource.exploreUrl。
class ExploreUrlItem {
  final String title;
  final String url;
  final int flexGrow;
  final double flexBasisPercent;

  const ExploreUrlItem({
    required this.title,
    required this.url,
    this.flexGrow = 1,
    this.flexBasisPercent = 0.25,
  });

  bool get isHeader => url.isEmpty;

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
        return list.whereType<Map>().map((item) {
          final title = item['title']?.toString() ?? '';
          final style = item['style'] is Map ? item['style'] as Map : null;
          return ExploreUrlItem(
            title: title,
            url: _resolveUrl(item['url']?.toString() ?? '', baseUri, cleanUrl),
            flexGrow: style?['layout_flexGrow'] as int? ?? 1,
            flexBasisPercent:
                (style?['layout_flexBasisPercent'] as num?)?.toDouble() ?? 0.25,
          );
        }).toList();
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
      function newToggle(title, url, style) { return newUrl(title, url, style); }
      function newSelect(title, url, style) { return newUrl(title, url, style); }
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
      r'''(?:java\.)?(?:pushUI\s*\(\s*)?(?:java\.)?new(?:Url|Button|Toggle|Select)\s*\(\s*["']([^"']+)["']\s*,\s*["']([^"']*)["']''',
      caseSensitive: false,
      dotAll: true,
    );

    final matches = <_StaticMatch>[];
    for (final match in titlePattern.allMatches(exploreUrl)) {
      matches.add(
        _StaticMatch(
          match.start,
          _DynamicExploreItem(title: match.group(1) ?? '', url: ''),
        ),
      );
    }
    for (final match in urlPattern.allMatches(exploreUrl)) {
      matches.add(
        _StaticMatch(
          match.start,
          _DynamicExploreItem(
            title: match.group(1) ?? '',
            url: match.group(2) ?? '',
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
    final type = item['type']?.toString().toLowerCase() ?? '';
    final url = item['url']?.toString() ?? item['href']?.toString() ?? '';
    final style = item['style'] is Map ? item['style'] as Map : const {};
    return _DynamicExploreItem(
      title: title,
      url: type == 'title' ? '' : url,
      flexGrow: style['layout_flexGrow'] is int
          ? style['layout_flexGrow'] as int
          : int.tryParse(style['layout_flexGrow']?.toString() ?? '') ?? 1,
      flexBasisPercent:
          (style['layout_flexBasisPercent'] is num
                  ? style['layout_flexBasisPercent'] as num
                  : num.tryParse(
                          style['layout_flexBasisPercent']?.toString() ?? '',
                        ) ??
                        0.25)
              .toDouble(),
    );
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

  const _DynamicExploreItem({
    required this.title,
    required this.url,
    this.flexGrow = 1,
    this.flexBasisPercent = 0.25,
  });
}

class _StaticMatch {
  final int index;
  final _DynamicExploreItem item;

  const _StaticMatch(this.index, this.item);
}
