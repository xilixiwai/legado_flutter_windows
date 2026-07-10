import '../../data/entities/book_source.dart';

enum SourceCompatibilityStatus { supported, partial, unsupported, unknown }

enum SourceCompatibilityArea {
  url,
  javascript,
  http,
  explore,
  webView,
  login,
  cookie,
  storage,
  importLink,
  rule,
}

class SourceCompatibilityFinding {
  final String id;
  final String title;
  final SourceCompatibilityArea area;
  final SourceCompatibilityStatus status;
  final List<String> locations;
  final String detail;
  final String suggestion;

  const SourceCompatibilityFinding({
    required this.id,
    required this.title,
    required this.area,
    required this.status,
    required this.locations,
    required this.detail,
    required this.suggestion,
  });

  bool get needsAction =>
      status == SourceCompatibilityStatus.partial ||
      status == SourceCompatibilityStatus.unsupported ||
      status == SourceCompatibilityStatus.unknown;
}

class SourceCompatibilityReport {
  final String sourceName;
  final String sourceUrl;
  final List<SourceCompatibilityFinding> findings;

  const SourceCompatibilityReport({
    required this.sourceName,
    required this.sourceUrl,
    required this.findings,
  });

  bool get hasRisk => findings.any((finding) => finding.needsAction);

  List<SourceCompatibilityFinding> byStatus(SourceCompatibilityStatus status) {
    return findings.where((finding) => finding.status == status).toList();
  }

  List<SourceCompatibilityFinding> get actionItems {
    return findings.where((finding) => finding.needsAction).toList();
  }

  int get supportedCount =>
      byStatus(SourceCompatibilityStatus.supported).length;

  int get actionItemCount => actionItems.length;
}

class SourceCompatibilityScanner {
  const SourceCompatibilityScanner();

  SourceCompatibilityReport scan(BookSource source) {
    final fields = _collectFields(source);
    final findings = <SourceCompatibilityFinding>[];

    void add({
      required String id,
      required String title,
      required SourceCompatibilityArea area,
      required SourceCompatibilityStatus status,
      required List<Pattern> patterns,
      required String detail,
      required String suggestion,
    }) {
      final locations = _locationsFor(fields, patterns);
      if (locations.isEmpty) return;
      findings.add(
        SourceCompatibilityFinding(
          id: id,
          title: title,
          area: area,
          status: status,
          locations: locations,
          detail: detail,
          suggestion: suggestion,
        ),
      );
    }

    void addForFields({
      required String id,
      required String title,
      required SourceCompatibilityArea area,
      required SourceCompatibilityStatus status,
      required List<String> fieldNames,
      required List<Pattern> patterns,
      required String detail,
      required String suggestion,
    }) {
      final selectedFields = {
        for (final name in fieldNames)
          if (fields.containsKey(name)) name: fields[name] ?? '',
      };
      final locations = _locationsFor(selectedFields, patterns);
      if (locations.isEmpty) return;
      findings.add(
        SourceCompatibilityFinding(
          id: id,
          title: title,
          area: area,
          status: status,
          locations: locations,
          detail: detail,
          suggestion: suggestion,
        ),
      );
    }

    add(
      id: 'url_template',
      title: 'URL template variables',
      area: SourceCompatibilityArea.url,
      status: SourceCompatibilityStatus.supported,
      patterns: [RegExp(r'\{\{.+?\}\}'), RegExp(r'<,\s*\{\{page\}\}\s*>')],
      detail:
          'The current parser handles Legado template variables and page selectors.',
      suggestion: 'Keep new URL handling routed through LegadoUrlParser.',
    );

    add(
      id: 'url_options',
      title: 'URL option JSON',
      area: SourceCompatibilityArea.url,
      status: SourceCompatibilityStatus.supported,
      patterns: [
        RegExp(r',\s*\{[^}]*"method"', caseSensitive: false),
        RegExp(r',\s*\{[^}]*"headers"', caseSensitive: false),
        RegExp(r',\s*\{[^}]*"body"', caseSensitive: false),
        RegExp(r',\s*\{[^}]*"charset"', caseSensitive: false),
      ],
      detail:
          'method, headers, body, charset, retry and webView options are parsed.',
      suggestion:
          'Add targeted tests when a new URL option appears in source rules.',
    );

    add(
      id: 'inline_js_url',
      title: 'Inline URL JavaScript',
      area: SourceCompatibilityArea.javascript,
      status: SourceCompatibilityStatus.supported,
      patterns: [
        RegExp(r'@js:', caseSensitive: false),
        RegExp(r'<js>', caseSensitive: false),
      ],
      detail:
          'Inline @js and <js> URL fragments are executed before URL resolution.',
      suggestion:
          'Compare against source project when scripts depend on Android-only Java APIs.',
    );

    add(
      id: 'body_js',
      title: 'bodyJs response transform',
      area: SourceCompatibilityArea.javascript,
      status: SourceCompatibilityStatus.supported,
      patterns: [
        RegExp(r'"bodyJs"\s*:', caseSensitive: false),
        RegExp(r"'bodyJs'\s*:", caseSensitive: false),
      ],
      detail:
          'bodyJs can transform responses and can request extra HTTP data through java.ajax/java.get/java.post.',
      suggestion: 'Keep bodyJs tests close to real failing book sources.',
    );

    add(
      id: 'js_http_bridge',
      title: 'JavaScript HTTP bridge',
      area: SourceCompatibilityArea.http,
      status: SourceCompatibilityStatus.supported,
      patterns: [
        RegExp(r'java\.ajax\s*\(', caseSensitive: false),
        RegExp(r'java\.get\s*\(', caseSensitive: false),
        RegExp(r'java\.post\s*\(', caseSensitive: false),
        RegExp(r'java\.ajaxAll\s*\(', caseSensitive: false),
      ],
      detail:
          'java.ajax, java.get, java.post and java.ajaxAll are bridged to Dart HTTP requests.',
      suggestion:
          'Extend request object parsing if a source uses uncommon ajax options.',
    );

    addForFields(
      id: 'header_js_rule',
      title: 'Header JavaScript rule',
      area: SourceCompatibilityArea.http,
      status: SourceCompatibilityStatus.supported,
      fieldNames: const ['header'],
      patterns: [
        RegExp(r'@js:', caseSensitive: false),
        RegExp(r'<js>', caseSensitive: false),
        RegExp(r'java\.', caseSensitive: false),
        RegExp(r'\{\{[\s\S]+?\}\}'),
      ],
      detail:
          'Book-source request paths resolve source.header through JSON/JS-object/plain text parsing and template/JS value evaluation before merging request headers.',
      suggestion:
          'Keep new request paths routed through SourceHeaderResolver before merging request headers.',
    );

    addForFields(
      id: 'header_proxy_option',
      title: 'Header proxy option',
      area: SourceCompatibilityArea.http,
      status: SourceCompatibilityStatus.partial,
      fieldNames: const ['header'],
      patterns: [RegExp(r'"?proxy"?\s*:', caseSensitive: false)],
      detail:
          'HTTP/HTTPS proxy metadata is removed from request headers and applied to AnalyzeUrl, search, explore, info and login-script Dio requests. WebView2 loading now applies safe proxy arguments before environment creation when possible, but WebView2 only supports environment-level proxy initialization.',
      suggestion:
          'Open proxy-dependent WebView sources before any other WebView is created, or add a dedicated isolated WebView environment if per-source proxy switching is required.',
    );

    add(
      id: 'dynamic_explore_ui',
      title: 'Dynamic explore UI',
      area: SourceCompatibilityArea.explore,
      status: SourceCompatibilityStatus.supported,
      patterns: [
        RegExp(r'pushUI\s*\(', caseSensitive: false),
        RegExp(r'newUrl\s*\(', caseSensitive: false),
        RegExp(r'newButton\s*\(', caseSensitive: false),
        RegExp(r'newToggle\s*\(', caseSensitive: false),
        RegExp(r'newSelect\s*\(', caseSensitive: false),
        RegExp(r'newTitle\s*\(', caseSensitive: false),
        RegExp(r'newText\s*\(', caseSensitive: false),
      ],
      detail:
          'Common dynamic explore controls are converted to ExploreUrlItem entries.',
      suggestion:
          'Add renderer support when a source needs form-like dynamic controls instead of simple links.',
    );

    add(
      id: 'webview_option',
      title: 'WebView URL loading',
      area: SourceCompatibilityArea.webView,
      status: SourceCompatibilityStatus.partial,
      patterns: [RegExp(r'"webView"\s*:\s*true', caseSensitive: false)],
      detail:
          'webView=true can load page HTML, reuse configured headers, honor webViewDelayTime, apply best-effort WebView2 proxy arguments and wait for common verification pages, but it does not yet fully mirror source project WebView lifecycle callbacks.',
      suggestion:
          'Prioritize this for sources protected by verification pages or heavy client-side rendering.',
    );

    add(
      id: 'web_js',
      title: 'webJs execution',
      area: SourceCompatibilityArea.webView,
      status: SourceCompatibilityStatus.partial,
      patterns: [
        RegExp(r'"webJs"\s*:', caseSensitive: false),
        RegExp(r"'webJs'\s*:", caseSensitive: false),
      ],
      detail:
          'webJs is executed after WebView loading. Returned strings and Promise results are used as response content, and DOM-mutating scripts get a post-execution stability wait before HTML is read again.',
      suggestion:
          'Add real-source regression tests for verification pages and long asynchronous rendering chains.',
    );

    final loginLocations = <String>[
      if ((source.loginUrl ?? '').trim().isNotEmpty) 'loginUrl',
      if ((source.loginUi ?? '').trim().isNotEmpty) 'loginUi',
      if ((source.loginCheckJs ?? '').trim().isNotEmpty) 'loginCheckJs',
    ];
    if (loginLocations.isNotEmpty) {
      findings.add(
        SourceCompatibilityFinding(
          id: 'login_flow',
          title: 'Book source login flow',
          area: SourceCompatibilityArea.login,
          status: SourceCompatibilityStatus.partial,
          locations: loginLocations,
          detail:
              'loginUrl/loginUi/loginCheckJs are present. The current app supports WebView login, cookie saving, loginUi form data, source.login(), multi-round JS HTTP requests and loginHeader writeback, but complex verification flows still need WebView lifecycle parity.',
          suggestion:
              'Verify complex captcha/robot-check sources against WebView lifecycle handling and add real-source regressions when failures appear.',
        ),
      );
    }

    if (source.enabledCookieJar == true) {
      findings.add(
        SourceCompatibilityFinding(
          id: 'cookie_jar',
          title: 'Cookie jar',
          area: SourceCompatibilityArea.cookie,
          status: SourceCompatibilityStatus.supported,
          locations: const ['enabledCookieJar'],
          detail:
              'Saved source cookies are injected into search, explore, info, toc and content HTTP requests when enabledCookieJar is true.',
          suggestion:
              'Keep new request paths routed through SourceRequestHeaders so cookie reuse stays consistent.',
        ),
      );
    }

    add(
      id: 'js_cookie_api',
      title: 'JavaScript cookie API',
      area: SourceCompatibilityArea.cookie,
      status: SourceCompatibilityStatus.supported,
      patterns: [
        RegExp(r'java\.getCookie\s*\(', caseSensitive: false),
        RegExp(r'java\.putCookie\s*\(', caseSensitive: false),
        RegExp(r'document\.cookie', caseSensitive: false),
      ],
      detail:
          'JS cookie APIs are bridged to SourceCookieStore, saved cookies are reused by HTTP/WebView request paths, and writes can be persisted through CookieDao after startup sync.',
      suggestion:
          'Keep new cookie-producing paths routed through SourceCookieStore so persistence remains centralized.',
    );

    add(
      id: 'info_map',
      title: 'Explore infoMap',
      area: SourceCompatibilityArea.storage,
      status: SourceCompatibilityStatus.supported,
      patterns: [
        RegExp(r'infoMap\.get\s*\(', caseSensitive: false),
        RegExp(r'infoMap\.put\s*\(', caseSensitive: false),
        RegExp(r'infoMap\.save\s*\(', caseSensitive: false),
      ],
      detail:
          'Dynamic explore infoMap values are source-scoped, reused across dynamic explore executions and persisted through CacheDao when saved source state is loaded.',
      suggestion:
          'Keep dynamic explore execution routed through ExploreUrlItem so infoMap hydration and writeback stay active.',
    );

    add(
      id: 'variable_api',
      title: 'Source variable API',
      area: SourceCompatibilityArea.storage,
      status: SourceCompatibilityStatus.supported,
      patterns: [
        RegExp(r'(java\.)?getVariable\s*\(', caseSensitive: false),
        RegExp(r'(java\.)?putVariable\s*\(', caseSensitive: false),
        RegExp(r'(java\.)?getVariables\s*\(', caseSensitive: false),
      ],
      detail:
          'Source project variable helpers are bridged for AnalyzeRule execution, source variables are shared through SourceVariableStore, and writes can be persisted through BookSourceDao when saved source state is loaded at startup.',
      suggestion:
          'Keep new AnalyzeRule entry points using setSource so they can hydrate and save source variables consistently.',
    );

    add(
      id: 'browser_bridge',
      title: 'JavaScript browser bridge',
      area: SourceCompatibilityArea.javascript,
      status: SourceCompatibilityStatus.partial,
      patterns: [
        RegExp(r'java\.startBrowser\s*\(', caseSensitive: false),
        RegExp(r'java\.startBrowserAwait\s*\(', caseSensitive: false),
      ],
      detail:
          'java.startBrowser is captured during content parsing, and java.startBrowserAwait records await/refetch metadata while returning a StrResponse-like JS object for url/body/code/message access. Full in-app WebView verification callbacks are not mirrored yet.',
      suggestion:
          'Use a dedicated in-app verification/player page if a source requires source-project WebView callbacks instead of simple URL opening.',
    );

    add(
      id: 'args_api',
      title: 'Source args API',
      area: SourceCompatibilityArea.storage,
      status: SourceCompatibilityStatus.supported,
      patterns: [
        RegExp(r'(java\.)?getArgs\s*\(', caseSensitive: false),
        RegExp(r'(java\.)?saveArgs\s*\(', caseSensitive: false),
      ],
      detail:
          'getArgs/saveArgs are source-scoped through SourceArgsStore and can be persisted through CacheDao when saved source state is loaded at startup.',
      suggestion:
          'Keep new AnalyzeRule entry points using setSource so they can hydrate and save source args consistently.',
    );

    addForFields(
      id: 'login_check_runtime',
      title: 'loginCheckJs request lifecycle',
      area: SourceCompatibilityArea.login,
      status: SourceCompatibilityStatus.supported,
      fieldNames: const ['loginCheckJs'],
      patterns: [RegExp(r'\S')],
      detail:
          'loginCheckJs is executed on the login WebView and against search, explore, info, toc and content responses before parsing.',
      suggestion:
          'Keep testing protected sources because individual login scripts may still depend on source-project-only bridge helpers.',
    );

    addForFields(
      id: 'toc_pre_update_js',
      title: 'TOC preUpdateJs',
      area: SourceCompatibilityArea.rule,
      status: SourceCompatibilityStatus.supported,
      fieldNames: const ['ruleToc'],
      patterns: [RegExp(r'"?preUpdateJs"?\s*:', caseSensitive: false)],
      detail:
          'TocRule.preUpdateJs is parsed and executed with book/source context before requesting chapter lists.',
      suggestion:
          'Keep this covered with real sources that mutate variables before toc refresh.',
    );

    addForFields(
      id: 'toc_format_js',
      title: 'TOC formatJs',
      area: SourceCompatibilityArea.rule,
      status: SourceCompatibilityStatus.supported,
      fieldNames: const ['ruleToc'],
      patterns: [RegExp(r'"?formatJs"?\s*:', caseSensitive: false)],
      detail:
          'TocRule.formatJs can post-process every chapter title with title/index/chapter context.',
      suggestion:
          'Keep regression tests for sources that use complex title formatting scripts.',
    );

    addForFields(
      id: 'toc_volume_rule',
      title: 'TOC isVolume rule',
      area: SourceCompatibilityArea.rule,
      status: SourceCompatibilityStatus.supported,
      fieldNames: const ['ruleToc'],
      patterns: [RegExp(r'"?isVolume"?\s*:', caseSensitive: false)],
      detail:
          'TocRule.isVolume marks first-level toc rows as volume items and preserves no-url volume rows.',
      suggestion:
          'Verify reader navigation continues to skip volume rows for online sources.',
    );

    addForFields(
      id: 'content_source_regex',
      title: 'Content sourceRegex sniffer',
      area: SourceCompatibilityArea.webView,
      status: SourceCompatibilityStatus.partial,
      fieldNames: const ['ruleContent'],
      patterns: [RegExp(r'"?sourceRegex"?\s*:', caseSensitive: false)],
      detail:
          'Static response sourceRegex matching is supported, and WebView pages append DOM, srcset, script/style, performance and injected fetch/XHR/image request hints for media and manga image URLs. Full native WebView request interception is not mirrored yet.',
      suggestion:
          'Add native WebView2 WebResourceRequested interception if a source depends on URLs that are not visible to page-side instrumentation.',
    );

    addForFields(
      id: 'content_replace_regex',
      title: 'Content replaceRegex',
      area: SourceCompatibilityArea.rule,
      status: SourceCompatibilityStatus.supported,
      fieldNames: const ['ruleContent'],
      patterns: [RegExp(r'"?replaceRegex"?\s*:', caseSensitive: false)],
      detail:
          'ContentRule.replaceRegex is applied after joining multi-page chapter content.',
      suggestion:
          'Keep this behavior covered when adding new content post-processors.',
    );

    addForFields(
      id: 'content_title_rule',
      title: 'Content title rule',
      area: SourceCompatibilityArea.rule,
      status: SourceCompatibilityStatus.supported,
      fieldNames: const ['ruleContent'],
      patterns: [RegExp(r'"?title"?\s*:', caseSensitive: false)],
      detail:
          'ContentRule.title updates the current reader chapter title during content fetch and persists the parsed title to the chapter table.',
      suggestion:
          'Keep this covered when changing content fetch or chapter persistence paths.',
    );

    addForFields(
      id: 'content_pay_action',
      title: 'Content payAction',
      area: SourceCompatibilityArea.rule,
      status: SourceCompatibilityStatus.partial,
      fieldNames: const ['ruleContent'],
      patterns: [RegExp(r'"?payAction"?\s*:', caseSensitive: false)],
      detail:
          'Reader can execute content payAction with book/source/chapter JS context, open returned payment URLs and refresh chapter/content caches for truthy results.',
      suggestion:
          'Complete in-app payment WebView lifecycle parity for sources that require source-project WebView callbacks after opening the pay URL.',
    );

    const ruleFieldNames = [
      'ruleExplore',
      'ruleSearch',
      'ruleBookInfo',
      'ruleToc',
      'ruleContent',
      'ruleReview',
    ];

    addForFields(
      id: 'rule_put_get',
      title: '@put/@get rule variables',
      area: SourceCompatibilityArea.rule,
      status: SourceCompatibilityStatus.supported,
      fieldNames: ruleFieldNames,
      patterns: [
        RegExp(r'@put\s*:', caseSensitive: false),
        RegExp(r'@get\s*:', caseSensitive: false),
      ],
      detail:
          '@put maps are extracted from inline rules before parsing, and @get:{key}/{{...}} substitutions are resolved before selector, regex and JS rules execute.',
      suggestion:
          'Keep new rule entry points routed through AnalyzeRule so inline rule variables stay consistent.',
    );

    addForFields(
      id: 'jsoup_legacy_dot_index',
      title: 'JSoup legacy dot index selector',
      area: SourceCompatibilityArea.rule,
      status: SourceCompatibilityStatus.supported,
      fieldNames: ruleFieldNames,
      patterns: [RegExp(r'[.#]?[A-Za-z][A-Za-z0-9_.#-]*\.-?\d+(@|["\s,}]|$)')],
      detail:
          'Legacy selectors such as .book-list.1 and tag.div.-1 are recognized before normal CSS parsing.',
      suggestion:
          'Keep regression tests for real sources that use dotted element indexes.',
    );

    addForFields(
      id: 'jsoup_legacy_exclude_index',
      title: 'JSoup legacy exclude index selector',
      area: SourceCompatibilityArea.rule,
      status: SourceCompatibilityStatus.supported,
      fieldNames: ruleFieldNames,
      patterns: [RegExp(r'[.#]?[A-Za-z][A-Za-z0-9_.#-]*!-?\d+')],
      detail:
          'Legacy exclude-index selectors such as tag.div!0 and tag.div!0:3 are supported before normal CSS parsing.',
      suggestion:
          'Keep regression tests for indexed tag/class/id/text and CSS selector variants.',
    );

    addForFields(
      id: 'jsoup_legacy_colon_index',
      title: 'JSoup legacy colon index selector',
      area: SourceCompatibilityArea.rule,
      status: SourceCompatibilityStatus.supported,
      fieldNames: ruleFieldNames,
      patterns: [
        RegExp(
          r'(tag|class|id|text|children|[.#]?[A-Za-z][A-Za-z0-9_.#-]*):-?\d+',
          caseSensitive: false,
        ),
      ],
      detail:
          'Legacy colon index lists such as tag.div:0:3 are supported before normal CSS parsing.',
      suggestion:
          'Use bracket ranges for source-project range semantics such as tag.div[0:3:2].',
    );

    addForFields(
      id: 'jsoup_bracket_multi_index',
      title: 'JSoup bracket multi-index selector',
      area: SourceCompatibilityArea.rule,
      status: SourceCompatibilityStatus.supported,
      fieldNames: ruleFieldNames,
      patterns: [RegExp(r'\[[^\]]*,[^\]]*\]')],
      detail:
          'Bracket indexes support comma-separated lists, inclusive ranges, negative indexes, exclusion and reverse ranges.',
      suggestion:
          'Keep coverage for mixed single indexes, ranges and exclusion lists.',
    );

    addForFields(
      id: 'jsoup_root_index_selector',
      title: 'JSoup root index selector',
      area: SourceCompatibilityArea.rule,
      status: SourceCompatibilityStatus.supported,
      fieldNames: ruleFieldNames,
      patterns: [RegExp(r'(^|["\s:@])\[[!:\d,-]')],
      detail:
          'Indexes without a preceding selector are treated as current children, including document body children at the root.',
      suggestion:
          'Keep root and nested [0]/[!0]/range regression tests with real source rules.',
    );

    addForFields(
      id: 'content_image_decode',
      title: 'Content imageDecode',
      area: SourceCompatibilityArea.rule,
      status: SourceCompatibilityStatus.partial,
      fieldNames: const ['ruleContent'],
      patterns: [RegExp(r'"?imageDecode"?\s*:', caseSensitive: false)],
      detail:
          'ContentRule.imageDecode is parsed and applied to manga content image bytes before rendering. The shared byte decoder also supports BookSource.coverDecodeJs and RssSource.coverDecodeJs callers, while bookshelf and RSS UI widgets still need full wiring.',
      suggestion:
          'Route bookshelf and RSS image widgets through the shared byte decode renderer when those source types rely on encrypted images.',
    );

    addForFields(
      id: 'cover_decode_js',
      title: 'Cover image decode JS',
      area: SourceCompatibilityArea.rule,
      status: SourceCompatibilityStatus.partial,
      fieldNames: const ['coverDecodeJs'],
      patterns: [RegExp(r'\S')],
      detail:
          'BookSource.coverDecodeJs is available through the shared image byte decoder and wired into book detail, search result and explore covers. Bookshelf and RSS image widgets are not routed through this renderer yet.',
      suggestion:
          'Wire bookshelf and RSS image widgets through the shared byte decode renderer when encrypted cover sources are verified.',
    );

    add(
      id: 'import_protocol',
      title: 'Legado import protocol',
      area: SourceCompatibilityArea.importLink,
      status: SourceCompatibilityStatus.supported,
      patterns: [
        RegExp(r'yuedu://booksource/importonline', caseSensitive: false),
        RegExp(r'legado://booksource/importonline', caseSensitive: false),
      ],
      detail: 'Import protocol links are resolved by SourceImportLinkResolver.',
      suggestion:
          'Keep this resolver available from WebView navigation delegates.',
    );

    final unknownJavaCalls = _unknownJavaCalls(fields);
    if (unknownJavaCalls.isNotEmpty) {
      findings.add(
        SourceCompatibilityFinding(
          id: 'unknown_java_api',
          title: 'Unknown JavaScript java.* API',
          area: SourceCompatibilityArea.javascript,
          status: SourceCompatibilityStatus.unknown,
          locations: unknownJavaCalls.keys.toList()..sort(),
          detail:
              'Detected java.* calls that are not in the known compatibility list: ${unknownJavaCalls.values.expand((e) => e).toSet().join(', ')}.',
          suggestion:
              'Compare each call with the source project and add focused bridge support or a safe shim.',
        ),
      );
    }

    findings.sort((a, b) {
      final statusOrder = _statusOrder(
        a.status,
      ).compareTo(_statusOrder(b.status));
      if (statusOrder != 0) return statusOrder;
      final areaOrder = a.area.index.compareTo(b.area.index);
      if (areaOrder != 0) return areaOrder;
      return a.id.compareTo(b.id);
    });

    return SourceCompatibilityReport(
      sourceName: source.bookSourceName,
      sourceUrl: source.bookSourceUrl,
      findings: findings,
    );
  }

  static int _statusOrder(SourceCompatibilityStatus status) {
    switch (status) {
      case SourceCompatibilityStatus.unsupported:
        return 0;
      case SourceCompatibilityStatus.partial:
        return 1;
      case SourceCompatibilityStatus.unknown:
        return 2;
      case SourceCompatibilityStatus.supported:
        return 3;
    }
  }

  static Map<String, String> _collectFields(BookSource source) {
    return {
      'bookSourceUrl': source.bookSourceUrl,
      'header': source.header ?? '',
      'loginUrl': source.loginUrl ?? '',
      'loginUi': source.loginUi ?? '',
      'loginCheckJs': source.loginCheckJs ?? '',
      'jsLib': source.jsLib ?? '',
      'exploreUrl': source.exploreUrl ?? '',
      'exploreScreen': source.exploreScreen ?? '',
      'searchUrl': source.searchUrl ?? '',
      'ruleExplore': source.ruleExplore ?? '',
      'ruleSearch': source.ruleSearch ?? '',
      'ruleBookInfo': source.ruleBookInfo ?? '',
      'ruleToc': source.ruleToc ?? '',
      'ruleContent': source.ruleContent ?? '',
      'ruleReview': source.ruleReview ?? '',
      'variable': source.variable ?? '',
      'bookUrlPattern': source.bookUrlPattern ?? '',
      'coverDecodeJs': source.coverDecodeJs ?? '',
      'bookSourceComment': source.bookSourceComment ?? '',
      'variableComment': source.variableComment ?? '',
    };
  }

  static List<String> _locationsFor(
    Map<String, String> fields,
    List<Pattern> patterns,
  ) {
    final locations = <String>[];
    for (final entry in fields.entries) {
      final value = entry.value;
      if (value.isEmpty) continue;
      if (patterns.any((pattern) => _containsPattern(value, pattern))) {
        locations.add(entry.key);
      }
    }
    return locations;
  }

  static bool _containsPattern(String value, Pattern pattern) {
    if (pattern is RegExp) return pattern.hasMatch(value);
    return value.contains(pattern);
  }

  static Map<String, Set<String>> _unknownJavaCalls(
    Map<String, String> fields,
  ) {
    const known = {
      'ajax',
      'ajaxAll',
      'base64Decode',
      'base64Encode',
      'clearUI',
      'decodeURI',
      'encodeURI',
      'get',
      'getCookie',
      'getArgs',
      'getHostUrl',
      'getString',
      'hexDecode',
      'hexEncode',
      'htmlFormat',
      'log',
      'md5Encode',
      'md5Encode16',
      'newButton',
      'newSelect',
      'newText',
      'newTitle',
      'newToggle',
      'newUrl',
      'post',
      'pushUI',
      'putCookie',
      'refreshExplore',
      'saveArgs',
      'sha1Encode',
      'sha256Encode',
      'startBrowser',
      'startBrowserAwait',
      'toNumChapter',
    };
    final result = <String, Set<String>>{};
    final pattern = RegExp(r'java\.([A-Za-z_$][\w$]*)\s*\(');
    for (final entry in fields.entries) {
      for (final match in pattern.allMatches(entry.value)) {
        final name = match.group(1);
        if (name == null || known.contains(name)) continue;
        result.putIfAbsent(entry.key, () => <String>{}).add('java.$name');
      }
    }
    return result;
  }
}
