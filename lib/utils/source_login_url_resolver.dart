import 'text_sanitizer.dart';

class SourceLoginUrlResolver {
  SourceLoginUrlResolver._();

  static String? resolve({
    required String? loginUrl,
    required String sourceUrl,
  }) {
    var raw = TextSanitizer.displayText(loginUrl).trim();
    if (raw.isEmpty) return null;

    final js = _unwrapJs(raw);
    if (_looksLikeScript(js)) {
      return _resolveScriptLoginUrl(js, sourceUrl);
    }

    raw = _stripUrlOptions(raw);
    if (raw.isEmpty || raw.startsWith('javascript:', 0)) return null;
    if (_looksLikeScript(raw)) return null;
    if (raw.startsWith('//')) return 'https:$raw';
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;

    final base = Uri.tryParse(_stripUrlOptions(sourceUrl));
    if (base == null || !base.hasScheme) return null;
    return base.resolve(raw).toString();
  }

  static String? _resolveScriptLoginUrl(String js, String sourceUrl) {
    final returnedUrl = RegExp(
      r'''return\s+["']([^"']+)["']''',
      caseSensitive: false,
    ).firstMatch(js)?.group(1)?.trim();
    if (returnedUrl != null && returnedUrl.isNotEmpty) {
      return resolve(loginUrl: returnedUrl, sourceUrl: sourceUrl);
    }

    if (RegExp(
      r'getHostUrl\s*\(\s*java\s*,\s*source\s*\)',
      caseSensitive: false,
    ).hasMatch(js)) {
      return _sourceHostUrl(sourceUrl);
    }

    if (RegExp(
      r'return\s+source\.(getKey|sourceUrl|bookSourceUrl)\s*(\(\s*\))?',
      caseSensitive: false,
    ).hasMatch(js)) {
      return resolve(loginUrl: sourceUrl, sourceUrl: sourceUrl);
    }

    return null;
  }

  static String _unwrapJs(String text) {
    final raw = text.trim();
    if (raw.startsWith('@js:')) return raw.substring(4).trim();
    if (raw.startsWith('<js>')) {
      final end = raw.lastIndexOf('<');
      if (end > 4) return raw.substring(4, end).trim();
    }
    return raw;
  }

  static bool _looksLikeScript(String text) {
    final raw = text.trimLeft();
    if (raw.startsWith('@js:') || raw.startsWith('<js>')) return true;
    if (raw.startsWith('function ')) return true;
    if (raw.startsWith('const ') || raw.startsWith('let ')) return true;
    if (raw.contains('=>') || raw.contains('function(')) return true;
    if (raw.contains('\n') && raw.contains('return ')) return true;
    return false;
  }

  static String _stripUrlOptions(String url) {
    final optionStart = RegExp(r',\s*\{').firstMatch(url);
    if (optionStart == null) return url.trim();
    return url.substring(0, optionStart.start).trim();
  }

  static String? _sourceHostUrl(String sourceUrl) {
    final uri = Uri.tryParse(_stripUrlOptions(sourceUrl));
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
    return Uri(
      scheme: uri.scheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
    ).toString();
  }
}
