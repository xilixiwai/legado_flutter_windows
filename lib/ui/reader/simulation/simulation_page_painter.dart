import 'package:flutter/material.dart';

import '../painter/text_page_painter.dart';
import '../page_entities/read_config.dart';
import 'simulation_curl_geometry.dart';

/// Paints one paper-curl frame from an already-frozen source and destination.
///
/// [fromPainter] remains the page being turned and [toPainter] remains the
/// destination page for both directions. Direction is encoded by the geometry
/// corner; callers must not swap these painters for a previous-page turn.
///
/// The helper deliberately owns no images, pictures, animation controllers, or
/// navigation state. It only replays the supplied painters into three mutually
/// exclusive clipped regions. This keeps image lifetime with ReadPage while a
/// turn is in progress.
final class SimulationPagePainter {
  SimulationPagePainter({
    required this.geometry,
    required this.fromPainter,
    required this.toPainter,
    this.backPaperOpacity = .94,
    this.backContentOpacity = .14,
  }) : assert(backPaperOpacity >= 0 && backPaperOpacity <= 1),
       assert(backContentOpacity >= 0 && backContentOpacity <= 1);

  final SimulationCurlGeometry geometry;
  final TextPagePainter fromPainter;
  final TextPagePainter toPainter;
  final double backPaperOpacity;
  final double backContentOpacity;

  /// Paints the current page, a curled back, and the destination reveal.
  ///
  /// Every region is clipped to both the viewport and its geometry path. The
  /// viewport clip is intentionally repeated for each region: paths may extend
  /// past the page while the geometry is being pulled near a corner.
  void paint(Canvas canvas, Size size) {
    if (geometry.state == SimulationCurlState.invalid || geometry.isRest) {
      fromPainter.paint(canvas, size);
      return;
    }
    if (geometry.complete) {
      toPainter.paint(canvas, size);
      return;
    }

    final pageRect = geometry.pageRect.intersect(Offset.zero & size);
    if (pageRect.isEmpty) {
      fromPainter.paint(canvas, size);
      return;
    }

    // The destination is below the folded sheet. It is painted first so a
    // narrow antialias seam cannot expose the unpainted canvas.
    _paintRegion(
      canvas,
      pageRect,
      geometry.nextRevealPath,
      (region) => toPainter.paint(region, size),
    );

    _paintRegion(
      canvas,
      pageRect,
      geometry.curledBackPath,
      (region) => _paintBack(region, size),
    );

    _paintRegion(
      canvas,
      pageRect,
      geometry.currentFrontPath,
      (region) => fromPainter.paint(region, size),
    );

    _paintCrease(canvas, pageRect);
  }

  void _paintRegion(
    Canvas canvas,
    Rect pageRect,
    Path region,
    void Function(Canvas) draw,
  ) {
    if (region.getBounds().intersect(pageRect).isEmpty) return;
    canvas.save();
    canvas.clipRect(pageRect);
    canvas.clipPath(region);
    draw(canvas);
    canvas.restore();
  }

  void _paintBack(Canvas canvas, Size size) {
    final paper = _paperColor(fromPainter.config).withValues(
      alpha: (backPaperOpacity * _paperColor(fromPainter.config).a)
          .clamp(0.0, 1.0)
          .toDouble(),
    );
    canvas.drawRect(geometry.pageRect, Paint()..color = paper);

    // The ordinary background painter keeps custom paper imagery aligned with
    // the text page. Shared app scenes deliberately remain outside this helper
    // (TextPagePainter does not paint them when useAppBackground is true).
    final background = _copyPainter(
      fromPainter,
      drawBackground: true,
      drawContent: false,
    );
    final content = _copyPainter(
      fromPainter,
      drawBackground: false,
      drawContent: true,
    );

    canvas.save();
    canvas.transform(geometry.backReflectionMatrix.storage);
    background.paint(canvas, size);
    if (backContentOpacity > 0) {
      // The layer is restricted by the caller's back path. A local layer keeps
      // mirrored ink subtle without multiplying a page-sized translucent film.
      canvas.saveLayer(
        geometry.pageRect,
        Paint()..color = Colors.white.withValues(alpha: backContentOpacity),
      );
      content.paint(canvas, size);
      canvas.restore();
    }
    canvas.restore();
  }

  void _paintCrease(Canvas canvas, Rect pageRect) {
    final width = geometry.curvatureWidth.clamp(1.5, 26.0).toDouble();
    if (width <= 1.5 || geometry.creaseDirection == Offset.zero) return;

    canvas.save();
    canvas.clipRect(pageRect);
    // The e-h reflection axis can cross the reveal outside the curled paper.
    canvas.clipPath(geometry.curledBackPath);
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: .22)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width;
    canvas.drawLine(geometry.creaseStart, geometry.creaseEnd, shadow);

    // Keep the offset highlight within the same paper-back clip.
    final highlightOffset = geometry.creaseNormal * (width * .22);
    final highlight = Paint()
      ..color = Colors.white.withValues(alpha: .22)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = (width * .28).clamp(1.0, 5.0).toDouble();
    canvas.drawLine(
      geometry.creaseStart + highlightOffset,
      geometry.creaseEnd + highlightOffset,
      highlight,
    );
    canvas.restore();
  }

  static TextPagePainter _copyPainter(
    TextPagePainter source, {
    required bool drawBackground,
    required bool drawContent,
  }) {
    return TextPagePainter(
      page: source.page,
      config: source.config,
      backgroundImage: source.backgroundImage,
      inlineImages: source.inlineImages,
      drawBackground: drawBackground,
      drawContent: drawContent,
      currentLineIndex: source.currentLineIndex,
      searchKeyword: source.searchKeyword,
      searchHitStartOffset: source.searchHitStartOffset,
      searchHitEndOffset: source.searchHitEndOffset,
      searchHighlightVersion: source.searchHighlightVersion,
      epubLinkHighlight: source.epubLinkHighlight,
      pageStartOffset: source.pageStartOffset,
      selectionStartLine: source.selectionStartLine,
      selectionStartChar: source.selectionStartChar,
      selectionEndLine: source.selectionEndLine,
      selectionEndChar: source.selectionEndChar,
      selectionColor: source.selectionColor,
    );
  }

  static Color _paperColor(ReadConfig config) {
    final configured = config.effectiveBackgroundColor;
    if (configured.a > 0) return configured.withValues(alpha: 1);

    // Shared scene pages have no page background in TextPagePainter. Choose a
    // neutral paper from the frozen ink color so light text never lands on a
    // pale mirrored sheet, and dark text is not turned into a black block.
    return config.effectiveTextColor.computeLuminance() > .5
        ? const Color(0xFF202A38)
        : const Color(0xFFF4EEDF);
  }
}
