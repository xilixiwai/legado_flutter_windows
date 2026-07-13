import '../utils/url_utils.dart';

class UrlOption {
  final String url;
  final String method;
  final Map<String, String> headers;
  final String? body;
  final String? type;

  UrlOption({
    required this.url,
    this.method = 'GET',
    this.headers = const {},
    this.body,
    this.type,
  });
}

class AnalyzeUrl {
  String _url;
  final String? _baseUrl;
  final Map<String, String> _headers;
  String _method;
  String? _body;
  String? _type;

  AnalyzeUrl(
    String ruleUrl, {
    String? baseUrl,
    Map<String, String>? headers,
    int? page,
    Map<String, String>? searchParams,
  }) : this._(
         ruleUrl,
         baseUrl: baseUrl,
         headers: headers,
         page: page,
         searchParams: searchParams,
       );

  AnalyzeUrl._(
    String ruleUrl, {
    this._baseUrl,
    Map<String, String>? headers,
    int? page,
    Map<String, String>? searchParams,
  }) : _url = ruleUrl,
       _headers = headers ?? {},
       _method = 'GET' {
    _parseUrl(page: page, searchParams: searchParams);
  }

  void _parseUrl({int? page, Map<String, String>? searchParams}) {
    _url = _replacePage(_url, page);
    if (searchParams != null) {
      for (final entry in searchParams.entries) {
        _url = _url.replaceAll(
          '{${entry.key}}',
          Uri.encodeComponent(entry.value),
        );
      }
    }
    _parseMethod();
    _parseHeaders();
    _parseBody();
    _parseType();
    _url = _url.replaceAll(RegExp(r'\{[^}]*\}'), '');
  }

  String _replacePage(String url, int? page) {
    if (page == null) return url;
    return url
        .replaceAll('{{page}}', page.toString())
        .replaceAll('{{page-1}}', (page - 1).toString())
        .replaceAll('{{page+1}}', (page + 1).toString())
        .replaceAll('<page>', page.toString())
        .replaceAll('<page-1>', (page - 1).toString())
        .replaceAll('<page+1>', (page + 1).toString());
  }

  void _parseMethod() {
    final methodMatch = RegExp(r'\{method=(\w+)\}').firstMatch(_url);
    if (methodMatch != null) {
      _method = methodMatch.group(1)!.toUpperCase();
      _url = _url.replaceAll(methodMatch.group(0)!, '');
    }
    if (_url.startsWith('@post:')) {
      _method = 'POST';
      _url = _url.substring(6);
    } else if (_url.startsWith('@js:')) {
      _method = 'JS';
      _url = _url.substring(4);
    }
  }

  void _parseHeaders() {
    final headerMatch = RegExp(r'\{headers=\{([^}]*)\}\}').firstMatch(_url);
    if (headerMatch != null) {
      final headerStr = headerMatch.group(1)!;
      for (final pair in headerStr.split('&')) {
        final parts = pair.split('=');
        if (parts.length == 2) {
          _headers[parts[0].trim()] = parts[1].trim();
        }
      }
      _url = _url.replaceAll(headerMatch.group(0)!, '');
    }
  }

  void _parseBody() {
    final bodyMatch = RegExp(r'\{body=([^}]+)\}').firstMatch(_url);
    if (bodyMatch != null) {
      _body = bodyMatch.group(1);
      _url = _url.replaceAll(bodyMatch.group(0)!, '');
    }
    if (_url.contains('@body:')) {
      final parts = _url.split('@body:');
      _url = parts[0];
      _body = parts.length > 1 ? parts[1] : null;
    }
  }

  void _parseType() {
    final typeMatch = RegExp(r'\{type=([^}]+)\}').firstMatch(_url);
    if (typeMatch != null) {
      _type = typeMatch.group(1);
      _url = _url.replaceAll(typeMatch.group(0)!, '');
    }
  }

  String get url {
    if (_baseUrl != null && !UrlUtils.isHttpUrl(_url)) {
      return UrlUtils.absolute(_url, _baseUrl);
    }
    return _url;
  }

  String get method => _method;
  Map<String, String> get headers => _headers;
  String? get body => _body;
  String? get type => _type;

  UrlOption toUrlOption() {
    return UrlOption(
      url: url,
      method: _method,
      headers: _headers,
      body: _body,
      type: _type,
    );
  }

  static String buildSearchUrl({
    required String searchUrl,
    required String keyword,
    int? page,
  }) {
    final encoded = Uri.encodeComponent(keyword);
    return searchUrl
        .replaceAll('{{key}}', encoded)
        .replaceAll('{key}', encoded)
        .replaceAll('{{page}}', (page ?? 1).toString())
        .replaceAll('{{page-1}}', ((page ?? 1) - 1).toString())
        .replaceAll('{{page+1}}', ((page ?? 1) + 1).toString());
  }

  static String buildExploreUrl({required String exploreUrl, int? page}) {
    return exploreUrl
        .replaceAll('{{page}}', (page ?? 1).toString())
        .replaceAll('{{page-1}}', ((page ?? 1) - 1).toString())
        .replaceAll('{{page+1}}', ((page ?? 1) + 1).toString());
  }
}
