class SourceImportLinkResolver {
  SourceImportLinkResolver._();

  static String? resolveBookSourceUrl(String input) {
    final value = input.trim();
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
    final uri = Uri.tryParse(input.trim());
    return uri != null && _isYueduBookSourceImport(uri);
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
