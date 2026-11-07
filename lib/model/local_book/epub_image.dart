import 'dart:convert';
import 'dart:math' as math;
import 'epub_heading.dart';

/// Finite author constraints for images already emitted as block images.
/// Intrinsic pixels remain separate; em and width percentages resolve during
/// pagination, using the same reader font and containing region as text.
class EpubImageStyle {
  final EpubHeadingLength? width, height, maxWidth, maxHeight;
  const EpubImageStyle({
    this.width,
    this.height,
    this.maxWidth,
    this.maxHeight,
  });
  bool get isEmpty =>
      width == null && height == null && maxWidth == null && maxHeight == null;

  ({double width, double height}) fit({
    required double intrinsicWidth,
    required double intrinsicHeight,
    required double fontSize,
    required double availableWidth,
  }) {
    var scale = math.min(1.0, math.max(0.0, availableWidth) / intrinsicWidth);
    for (final limit in [width, maxWidth]) {
      if (limit != null) {
        scale = math.min(
          scale,
          limit.resolve(fontSize, availableWidth) / intrinsicWidth,
        );
      }
    }
    for (final limit in [height, maxHeight]) {
      if (limit != null) {
        scale = math.min(scale, limit.resolve(fontSize) / intrinsicHeight);
      }
    }
    return (width: intrinsicWidth * scale, height: intrinsicHeight * scale);
  }

  String encode() => Uri.encodeComponent(
    jsonEncode({
      if (width != null) 'w': width!.toJson(),
      if (height != null) 'h': height!.toJson(),
      if (maxWidth != null) 'mw': maxWidth!.toJson(),
      if (maxHeight != null) 'mh': maxHeight!.toJson(),
    }),
  );

  static EpubImageStyle? decode(String value) {
    try {
      final m = jsonDecode(Uri.decodeComponent(value)) as Map<String, dynamic>;
      EpubHeadingLength? length(String key) =>
          m[key] == null ? null : EpubHeadingLength.fromJson(m[key]);
      final result = EpubImageStyle(
        width: length('w'),
        height: length('h'),
        maxWidth: length('mw'),
        maxHeight: length('mh'),
      );
      if ((result.height?.percent ?? 0) != 0 ||
          (result.maxHeight?.percent ?? 0) != 0) {
        return null;
      }
      return result;
    } catch (_) {
      return null;
    }
  }
}
