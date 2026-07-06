class UrlUtils {
  static String absolute(String? url, String baseUrl) {
    if (url == null || url.isEmpty) return '';
    final value = url.trim();
    if (value.isEmpty) return '';

    if (isHttpUrl(value) || isSpecialRuleOrScheme(value)) {
      return value;
    }

    if (isProtocolRelativeUrl(value)) {
      final baseScheme = Uri.tryParse(baseUrl)?.scheme;
      final scheme = baseScheme == 'http' || baseScheme == 'https'
          ? baseScheme
          : 'https';
      return '$scheme:$value';
    }

    final protectedUrl = _protectTemplate(value);
    try {
      final baseUri = Uri.parse(baseUrl);
      return _restoreTemplate(baseUri.resolve(protectedUrl).toString());
    } catch (_) {
      return _restoreTemplate(protectedUrl);
    }
  }

  static String fromAttribute(String? attrValue, String baseUrl) {
    if (attrValue == null || attrValue.isEmpty) return '';
    final url = attrValue.trim().replaceAll('&amp;', '&');
    return absolute(url, baseUrl);
  }

  static String? getHost(String url) {
    try {
      return Uri.parse(url).host;
    } catch (_) {
      return null;
    }
  }

  static bool isValidUrl(String? url) {
    if (url == null || url.isEmpty) return false;
    try {
      final uri = Uri.parse(url);
      return uri.hasScheme && uri.hasAuthority;
    } catch (_) {
      return false;
    }
  }

  static bool isHttpUrl(String? url) {
    if (url == null) return false;
    final value = url.trimLeft().toLowerCase();
    return value.startsWith('http://') || value.startsWith('https://');
  }

  static bool isProtocolRelativeUrl(String? url) {
    return url?.trimLeft().startsWith('//') == true;
  }

  static bool isDynamicScriptRule(String? url) {
    if (url == null) return false;
    final value = url.trimLeft().toLowerCase();
    return value.startsWith('@js:') ||
        value.startsWith('js:') ||
        value.startsWith('<js>');
  }

  static bool isSpecialRuleOrScheme(String? url) {
    if (url == null) return false;
    final value = url.trimLeft();
    final lower = value.toLowerCase();
    if (isDynamicScriptRule(value)) return true;
    if (lower.startsWith('javascript:') || lower.startsWith('data:')) {
      return true;
    }
    if (_hasExplicitScheme(value) && !isHttpUrl(value)) return true;
    return false;
  }

  static bool _hasExplicitScheme(String url) {
    if (RegExp(r'^[a-zA-Z]:[\\/]').hasMatch(url)) return false;
    return RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:').hasMatch(url);
  }

  static String _protectTemplate(String url) => url
      .replaceAll('{{', '__LEGADO_TEMPLATE_OPEN__')
      .replaceAll('}}', '__LEGADO_TEMPLATE_CLOSE__');

  static String _restoreTemplate(String url) => url
      .replaceAll('__LEGADO_TEMPLATE_OPEN__', '{{')
      .replaceAll('__LEGADO_TEMPLATE_CLOSE__', '}}');
}
