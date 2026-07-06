class UrlUtils {
  static String absolute(String? url, String baseUrl) {
    if (url == null || url.isEmpty) return '';
    final value = url.trim();
    if (value.isEmpty) return '';

    final legadoUrl = _splitLegadoUrlOptions(value);
    final urlPart = legadoUrl.url;
    final optionSuffix = legadoUrl.optionSuffix;

    if (isHttpUrl(urlPart) || isSpecialRuleOrScheme(urlPart)) {
      return value;
    }

    if (isProtocolRelativeUrl(urlPart)) {
      final baseScheme = Uri.tryParse(baseUrl)?.scheme;
      final scheme = baseScheme == 'http' || baseScheme == 'https'
          ? baseScheme
          : 'https';
      return '$scheme:$urlPart$optionSuffix';
    }

    final protectedUrl = _protectTemplate(urlPart);
    try {
      final baseUri = Uri.parse(baseUrl);
      return '${_restoreTemplate(baseUri.resolve(protectedUrl).toString())}$optionSuffix';
    } catch (_) {
      return '${_restoreTemplate(protectedUrl)}$optionSuffix';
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

  static _LegadoUrlParts _splitLegadoUrlOptions(String raw) {
    final matcher = RegExp(
      r'\s*,\s*(?=(?:\{|%7b))',
      caseSensitive: false,
    ).firstMatch(raw);
    if (matcher == null) return _LegadoUrlParts(raw, '');

    return _LegadoUrlParts(
      raw.substring(0, matcher.start).trimRight(),
      raw.substring(matcher.start),
    );
  }
}

class _LegadoUrlParts {
  final String url;
  final String optionSuffix;

  const _LegadoUrlParts(this.url, this.optionSuffix);
}
