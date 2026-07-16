class SourceImportLinkResolver {
  SourceImportLinkResolver._();

  static String? resolveBookSourceUrl(String input) {
    final value = _extractImportLink(input.trim());
    if (value.isEmpty) return null;

    final uri = Uri.tryParse(value);
    if (uri == null) return value;

    if (_isHttpUrl(uri)) return value;

    if (_isYueduBookSourceImport(uri)) {
      final src = uri.queryParameters['src']?.trim();
      if (src == null || src.isEmpty) return null;
      return src;
    }

    return value;
  }

  static bool isBookSourceImportLink(String input) {
    final value = _extractImportLink(input.trim());
    final uri = Uri.tryParse(value);
    return uri != null && _isYueduBookSourceImport(uri);
  }

  static String _extractImportLink(String input) {
    if (input.isEmpty) return '';
    final direct = _findProtocolLink(input);
    if (direct != null) return direct;

    var decoded = input;
    for (var i = 0; i < 2; i++) {
      try {
        final next = Uri.decodeFull(decoded);
        if (next == decoded) break;
        decoded = next;
        final found = _findProtocolLink(decoded);
        if (found != null) return found;
      } catch (_) {
        break;
      }
    }
    return input;
  }

  static String? _findProtocolLink(String input) {
    final match = RegExp(
      r'(?:yuedu|legado)://booksource/importonline\?[^\s"'
      '<>]+',
      caseSensitive: false,
    ).firstMatch(input);
    return match?.group(0);
  }

  static bool _isHttpUrl(Uri uri) {
    return uri.scheme == 'http' || uri.scheme == 'https';
  }

  static bool _isYueduBookSourceImport(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'yuedu' && scheme != 'legado') return false;

    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase();
    final action = path.split('/').where((part) => part.isNotEmpty).join('/');
    return host == 'booksource' && action == 'importonline';
  }
}
