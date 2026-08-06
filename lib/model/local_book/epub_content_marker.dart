class EpubImageMarker {
  static const String _prefix = '[[LEGADO_EPUB_IMAGE|';
  static const String _suffix = ']]';

  final String path;
  final int width;
  final int height;

  const EpubImageMarker({
    required this.path,
    required this.width,
    required this.height,
  });

  static String encode({
    required String path,
    required int width,
    required int height,
  }) {
    return '$_prefix${Uri.encodeComponent(path)}|$width|$height$_suffix';
  }

  static EpubImageMarker? tryParse(String value) {
    final text = value.trim();
    if (!text.startsWith(_prefix) || !text.endsWith(_suffix)) return null;
    final payload = text.substring(
      _prefix.length,
      text.length - _suffix.length,
    );
    final parts = payload.split('|');
    if (parts.length != 3) return null;
    final width = int.tryParse(parts[1]);
    final height = int.tryParse(parts[2]);
    if (width == null || height == null || width <= 0 || height <= 0) {
      return null;
    }
    try {
      return EpubImageMarker(
        path: Uri.decodeComponent(parts[0]),
        width: width,
        height: height,
      );
    } catch (_) {
      return null;
    }
  }

  static List<EpubImageMarker> extract(String content) =>
      content.split('\n').map(tryParse).whereType<EpubImageMarker>().toList();
}
