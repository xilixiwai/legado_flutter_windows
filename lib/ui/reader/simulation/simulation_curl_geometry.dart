import 'dart:math' as math;

import 'package:flutter/painting.dart';

// Matrix4 is exported by Flutter's painting implementation through
// MatrixUtils, while painting.dart intentionally does not export the type name.
// The reflection field therefore uses static type inference without a second
// vector_math/widgets import.

/// The fixed paper corner. Right corners turn forward; left corners turn back.
enum SimulationCorner {
  bottomRight,
  topRight,
  bottomLeft,
  topLeft;

  bool get isLeft => this == bottomLeft || this == topLeft;
  bool get isTop => this == topRight || this == topLeft;
}

/// Invalid input renders the resting front, if the viewport itself is valid.
enum SimulationCurlState { invalid, rest, curling, complete }

/// Classification of two infinite lines, including zero-length input segments.
enum SimulationIntersectionKind {
  point,
  parallel,
  collinear,
  degenerate,
  invalid,
}

/// A unique line intersection also records its position on the input segments.
final class SimulationLineIntersection {
  const SimulationLineIntersection._(this.kind, [this.point, this.t, this.u]);

  final SimulationIntersectionKind kind;
  final Offset? point;

  /// Parameters in `p0 + t * (p1 - p0)` and `q0 + u * (q1 - q0)`.
  final double? t;
  final double? u;

  bool get isOnBothSegments =>
      kind == SimulationIntersectionKind.point &&
      t! >= -_intersectionTolerance &&
      t! <= 1 + _intersectionTolerance &&
      u! >= -_intersectionTolerance &&
      u! <= 1 + _intersectionTolerance;
}

const _intersectionTolerance = 1e-12;
const _restTolerance = 1e-7;
const _minimumCornerAngle = math.pi / 12; // 15 degrees, not a divisor patch.
const _maximumPageExtent = 1e7;
const _minimumPageExtent = 1e-6;

/// Uses a vector determinant, never a slope or a perturbed denominator.
///
/// Lines are infinite; [SimulationLineIntersection.isOnBothSegments] reports
/// whether their unique intersection is also on both finite input segments.
/// Parallel/collinear/zero-length/invalid lines have no arbitrary fallback point.
SimulationLineIntersection intersectSimulationLines(
  Offset p0,
  Offset p1,
  Offset q0,
  Offset q1,
) {
  if (![p0, p1, q0, q1].every(_finiteOffset)) {
    return const SimulationLineIntersection._(
      SimulationIntersectionKind.invalid,
    );
  }
  // Subtract an anchor before scaling. This keeps ten-pixel segments around a
  // one-billion-pixel origin from disappearing through floating-point loss.
  final anchor = p0;
  final p0r = Offset.zero;
  final p1r = p1 - anchor;
  final q0r = q0 - anchor;
  final q1r = q1 - anchor;
  if (![p1r, q0r, q1r].every(_finiteOffset)) {
    return const SimulationLineIntersection._(
      SimulationIntersectionKind.invalid,
    );
  }
  // Uniform scaling protects both huge coordinates and tiny local segments.
  var scale = 0.0;
  for (final p in [p0r, p1r, q0r, q1r]) {
    scale = math.max(scale, math.max(p.dx.abs(), p.dy.abs()));
  }
  if (scale == 0) {
    return const SimulationLineIntersection._(
      SimulationIntersectionKind.degenerate,
    );
  }
  final p = p0r / scale;
  final q = q0r / scale;
  final r = p1r / scale - p;
  final s = q1r / scale - q;
  final rLength = r.distance;
  final sLength = s.distance;
  if (rLength == 0 || sLength == 0) {
    return const SimulationLineIntersection._(
      SimulationIntersectionKind.degenerate,
    );
  }
  final rUnit = r / rLength;
  final sUnit = s / sLength;
  final delta = q - p;
  final denominator = _cross(rUnit, sUnit);
  if (denominator.abs() <= _intersectionTolerance) {
    final collinear =
        _cross(delta, rUnit).abs() <=
        _intersectionTolerance * math.max(1, delta.distance);
    return SimulationLineIntersection._(
      collinear
          ? SimulationIntersectionKind.collinear
          : SimulationIntersectionKind.parallel,
    );
  }
  final alongP = _cross(delta, sUnit) / denominator;
  final alongQ = _cross(delta, rUnit) / denominator;
  final point = anchor + (p + rUnit * alongP) * scale;
  final t = alongP / rLength;
  final u = alongQ / sLength;
  if (!_finiteOffset(point) || !t.isFinite || !u.isFinite) {
    return const SimulationLineIntersection._(
      SimulationIntersectionKind.invalid,
    );
  }
  return SimulationLineIntersection._(
    SimulationIntersectionKind.point,
    point,
    t,
    u,
  );
}

/// Independent, uniformly scaled Euclidean geometry for one paper-curl frame.
///
/// There are no widgets, images, animation controllers or navigation side effects.
/// The Android a/f/g/e/h/c/j/b/k/d/i construction is evaluated in a local frame
/// whose origin is the fixed corner and whose axes point into the page. Only
/// uniform scaling and reflections are used, including on non-square pages.
///
/// Exactly horizontal/vertical input is projected into a 15..75 degree wedge.
/// The pull radius is bounded by twice the page diagonal. All controls and the
/// reflection use that SAME effective touch [a]; independently clamping e/h
/// would break the reflection. Controls stay within 6 diagonals of [f].
///
/// Sizes outside 1e-6..1e7 logical pixels per axis are explicitly invalid, as
/// are non-finite touches. Rest/invalid frames have coincident controls, identity
/// reflection and no crease shading. Consumers should draw the normal current
/// page for those states. [complete] frames expose only the destination page.
/// Path getters and the matrix getter return copies to protect frame ownership.
final class SimulationCurlGeometry {
  SimulationCurlGeometry._({
    required this.size,
    required this.corner,
    required this.state,
    required this.wasTouchConstrained,
    required this.a,
    required this.f,
    required this.g,
    required this.e,
    required this.h,
    required this.c,
    required this.j,
    required this.b,
    required this.k,
    required this.d,
    required this.i,
    required this.creaseDirection,
    required this.creaseNormal,
    required this.estimatedCurlRadius,
    required this.curvatureWidth,
    required this._front,
    required this._back,
    required this._reveal,
    required this._outline,
  }) {
    if (state == SimulationCurlState.curling ||
        state == SimulationCurlState.complete) {
      final nx = creaseNormal.dx;
      final ny = creaseNormal.dy;
      final xx = 1 - 2 * nx * nx;
      final xy = -2 * nx * ny;
      final yy = 1 - 2 * ny * ny;
      // R = I - 2nn^T about midpoint g; algebraically also e + R(p - e).
      backReflectionMatrix
        ..setEntry(0, 0, xx)
        ..setEntry(0, 1, xy)
        ..setEntry(1, 0, xy)
        ..setEntry(1, 1, yy)
        ..setEntry(0, 3, g.dx - xx * g.dx - xy * g.dy)
        ..setEntry(1, 3, g.dy - xy * g.dx - yy * g.dy);
    }
  }

  factory SimulationCurlGeometry.compute({
    required Size size,
    required Offset touch,
    required SimulationCorner corner,
  }) {
    if (!_validSize(size)) {
      return SimulationCurlGeometry._stationary(
        Size.zero,
        corner,
        SimulationCurlState.invalid,
      );
    }
    if (!_finiteOffset(touch)) {
      return SimulationCurlGeometry._stationary(
        size,
        corner,
        SimulationCurlState.invalid,
      );
    }
    final scale = math.max(size.width, size.height);
    final width = size.width / scale;
    final height = size.height / scale;
    final diagonal = math.sqrt(width * width + height * height);
    final sx = corner.isLeft ? 1.0 : -1.0;
    final sy = corner.isTop ? 1.0 : -1.0;
    final origin = Offset(corner.isLeft ? 0 : width, corner.isTop ? 0 : height);
    // Clamp BEFORE measuring distance: finite external input may overflow when
    // divided by a microscopic viewport. No such value reaches Path or hypot.
    final rawX = ((touch.dx / scale - origin.dx) * sx).clamp(-4.0, 4.0);
    final rawY = ((touch.dy / scale - origin.dy) * sy).clamp(-4.0, 4.0);
    final inward = Offset(math.max(0, rawX), math.max(0, rawY));
    final radius = math.min(inward.distance, 2 * diagonal);
    if (radius <= _restTolerance) {
      return SimulationCurlGeometry._stationary(
        size,
        corner,
        SimulationCurlState.rest,
      );
    }
    final angle = math
        .atan2(inward.dy, inward.dx)
        .clamp(_minimumCornerAngle, math.pi / 2 - _minimumCornerAngle);
    final cosine = math.cos(angle);
    final sine = math.sin(angle);
    final localA = Offset(radius * cosine, radius * sine);
    final localE = Offset(radius / (2 * cosine), 0);
    final localH = Offset(0, radius / (2 * sine));
    final localC = localE * 1.5;
    final localJ = localH * 1.5;
    final localB = intersectSimulationLines(localA, localE, localC, localJ);
    final localK = intersectSimulationLines(localA, localH, localC, localJ);
    // The midpoints are the exact closed forms of these two intersections.
    // They also cover loss of significance at the explicit REST threshold.
    final bp = localB.point ?? (localA + localE) / 2;
    final kp = localK.point ?? (localA + localH) / 2;
    final localD = (localC + localE * 2 + bp) / 4;
    final localI = (localJ + localH * 2 + kp) / 4;
    Offset world(Offset p) => Offset(
      (origin.dx + sx * p.dx) * scale,
      (origin.dy + sy * p.dy) * scale,
    );

    final page = Path()..addRect(Rect.fromLTWH(0, 0, width, height));
    final rawOutline = Path()
      ..moveTo(localC.dx, localC.dy)
      ..quadraticBezierTo(localE.dx, localE.dy, bp.dx, bp.dy)
      ..lineTo(localA.dx, localA.dy)
      ..lineTo(kp.dx, kp.dy)
      ..quadraticBezierTo(localH.dx, localH.dy, localJ.dx, localJ.dy)
      ..lineTo(0, 0)
      ..close();
    // At this sufficient limit the entire page lies below the d-i seam.
    // Switching to explicit COMPLETE introduces no remaining visible paper.
    final complete =
        5 * radius / 8 >= width * cosine + height * sine + _restTolerance;
    final creaseSplitBack = Path()
      ..moveTo(localD.dx, localD.dy)
      ..quadraticBezierTo(
        ((localE + bp) / 2).dx,
        ((localE + bp) / 2).dy,
        bp.dx,
        bp.dy,
      )
      ..lineTo(localA.dx, localA.dy)
      ..lineTo(kp.dx, kp.dy)
      ..quadraticBezierTo(
        ((kp + localH) / 2).dx,
        ((kp + localH) / 2).dy,
        localI.dx,
        localI.dy,
      )
      ..close();
    final creaseSplitReveal = Path()
      ..moveTo(0, 0)
      ..lineTo(localC.dx, localC.dy)
      ..quadraticBezierTo(
        ((localC + localE) / 2).dx,
        ((localC + localE) / 2).dy,
        localD.dx,
        localD.dy,
      )
      ..lineTo(localI.dx, localI.dy)
      ..quadraticBezierTo(
        ((localH + localJ) / 2).dx,
        ((localH + localJ) / 2).dy,
        localJ.dx,
        localJ.dy,
      )
      ..lineTo(0, 0)
      ..close();
    // De Casteljau at t=.5 splits both quadratic edges at exact d/i points.
    // The painter clips all three regions to the viewport. Avoiding Path.combine
    // keeps this hot path to point arithmetic plus small fixed-complexity paths.
    final outline = complete ? page : rawOutline;
    final back = complete ? Path() : creaseSplitBack;
    final reveal = complete ? page : creaseSplitReveal;
    final Path front;
    if (complete) {
      front = Path();
    } else {
      front = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Rect.fromLTWH(0, 0, width, height))
        ..addPath(rawOutline, Offset.zero);
    }
    final transform = MatrixUtils.forceToPoint(Offset.zero)..setIdentity();
    transform
      ..setEntry(0, 0, sx * scale)
      ..setEntry(1, 1, sy * scale)
      ..setEntry(0, 3, origin.dx * scale)
      ..setEntry(1, 3, origin.dy * scale);
    final normal = Offset(sx * cosine, sy * sine);
    final actualTouch = world(localA);
    final distance = radius * scale;
    final shortSide = math.min(size.width, size.height);
    // Local DIP estimates, never a full-height screen-space gradient width.
    final curvatureWidth = math.min(
      distance * 0.08,
      math.min(24.0, shortSide * 0.06),
    );
    return SimulationCurlGeometry._(
      size: size,
      corner: corner,
      state: complete
          ? SimulationCurlState.complete
          : SimulationCurlState.curling,
      wasTouchConstrained:
          (actualTouch - touch).distance > scale * _restTolerance,
      a: actualTouch,
      f: world(Offset.zero),
      g: world(localA / 2),
      e: world(localE),
      h: world(localH),
      c: world(localC),
      j: world(localJ),
      b: world(bp),
      k: world(kp),
      d: world(localD),
      i: world(localI),
      creaseDirection: Offset(-normal.dy, normal.dx),
      creaseNormal: normal,
      estimatedCurlRadius: complete ? 0 : curvatureWidth / math.pi,
      curvatureWidth: complete ? 0 : curvatureWidth,
      front: front.transform(transform.storage),
      back: back.transform(transform.storage),
      reveal: reveal.transform(transform.storage),
      outline: outline.transform(transform.storage),
    );
  }

  factory SimulationCurlGeometry._stationary(
    Size size,
    SimulationCorner corner,
    SimulationCurlState state,
  ) {
    final fixed = Offset(
      corner.isLeft ? 0 : size.width,
      corner.isTop ? 0 : size.height,
    );
    return SimulationCurlGeometry._(
      size: size,
      corner: corner,
      state: state,
      wasTouchConstrained: state == SimulationCurlState.invalid,
      a: fixed,
      f: fixed,
      g: fixed,
      e: fixed,
      h: fixed,
      c: fixed,
      j: fixed,
      b: fixed,
      k: fixed,
      d: fixed,
      i: fixed,
      creaseDirection: Offset.zero,
      creaseNormal: Offset.zero,
      estimatedCurlRadius: 0,
      curvatureWidth: 0,
      front: Path()..addRect(Offset.zero & size),
      back: Path(),
      reveal: Path(),
      outline: Path(),
    );
  }

  final Size size;
  final SimulationCorner corner;
  final SimulationCurlState state;
  final bool wasTouchConstrained;

  /// Effective touch, fixed corner, midpoint and the two edge controls.
  final Offset a, f, g, e, h;

  /// Curve starts, line/curve joins and exact quadratic midpoints, respectively.
  final Offset c, j, b, k, d, i;

  /// e-h lies on the perpendicular bisector of a-f; normal points toward a.
  Offset get creaseStart => e;
  Offset get creaseEnd => h;
  final Offset creaseDirection;
  final Offset creaseNormal;

  /// Bounded styling estimates, not measurements of a physical paper cylinder.
  final double estimatedCurlRadius;
  final double curvatureWidth;

  bool get isValid => state != SimulationCurlState.invalid;
  bool get isRest => state == SimulationCurlState.rest;
  bool get complete => state == SimulationCurlState.complete;

  final Path _front, _back, _reveal, _outline;

  /// Matrix4 inferred from Flutter's public painting factory. This object is
  /// owned by this geometry frame. Consumers must call `.clone()` before
  /// changing storage; the geometry never shares it with another frame.
  final backReflectionMatrix = MatrixUtils.forceToPoint(Offset.zero)
    ..setIdentity();

  /// Clip to this viewport BEFORE applying any of the three paths below.
  Rect get pageRect => Offset.zero & size;

  /// Within [pageRect], the complement of [curlOutlinePath]. The even-odd path
  /// may extend beyond the viewport; it is not a standalone page-sized mask.
  Path get currentFrontPath => Path.from(_front);

  /// i -> d -> b -> a -> k -> i, retaining the exact quadratic edge pieces.
  /// The caller must also clip to [pageRect].
  Path get curledBackPath => Path.from(_back);

  /// c -> d -> i -> j -> f -> c, retaining the exact quadratic edge pieces.
  /// The caller must also clip to [pageRect].
  Path get nextRevealPath => Path.from(_reveal);

  /// Complete curl outline, bounded within six diagonals of the fixed corner.
  /// COMPLETE is the whole page, REST/invalid is empty.
  Path get curlOutlinePath => Path.from(_outline);
}

/// Desktop full-turn defaults. Apply easeInOutCubic once, in the controller.
///
/// Android uses a LINEAR speed base of 300 ms (keys: 100 ms), multiplied by
/// horizontal distance / width: a typical .9W -> -W next turn lasts ~570 ms
/// (~190 ms for keys), rather than 300/100 ms. These are desktop tuning defaults,
/// not measured frame-rate claims. Release settling should use easeOutCubic.
const simulationTapCurlDuration = Duration(milliseconds: 420);
const simulationKeyboardCurlDuration = Duration(milliseconds: 280);

/// Upper 35% selects the upper corner; keyboard/no position defaults to bottom.
SimulationCorner selectSimulationCorner(
  Size size, {
  required bool isForward,
  double? clickY,
}) {
  final top =
      _validSize(size) &&
      clickY != null &&
      clickY.isFinite &&
      clickY < size.height * 0.35;
  return isForward
      ? (top ? SimulationCorner.topRight : SimulationCorner.bottomRight)
      : (top ? SimulationCorner.topLeft : SimulationCorner.bottomLeft);
}

/// Continuous diagonal arc from the resting corner to fully revealed paper.
///
/// t is geometric progress, clamped to [0,1]; non-finite t means rest. Direction
/// owns the horizontal side, so a conflicting corner argument is mirrored to
/// that side. Its top/bottom choice is retained. Backward motion is the exact
/// horizontal mirror of forward motion, with the same temporal endpoints.
/// The radius grows monotonically; a sinusoidal angular lift avoids a straight
/// horizontal/vertical curtain. At t=1, radius=2*diagonal guarantees full reveal.
Offset computeTapCurlTouchPoint(
  Size size, {
  required bool isForward,
  required SimulationCorner corner,
  required double t,
}) {
  if (!_validSize(size)) return Offset.zero;
  final progress = t.isFinite ? t.clamp(0.0, 1.0) : 0.0;
  final scale = math.max(size.width, size.height);
  final width = size.width / scale;
  final height = size.height / scale;
  final diagonal = math.sqrt(width * width + height * height);
  final baseAngle = (math.atan2(height, width) / 2).clamp(
    _minimumCornerAngle,
    math.pi * 7 / 36, // 35 degrees.
  );
  final angle = baseAngle + math.pi / 15 * math.sin(math.pi * progress);
  final radius = 2 * diagonal * progress;
  final pullX = radius * math.cos(angle) * scale;
  final pullY = radius * math.sin(angle) * scale;
  return Offset(
    isForward ? size.width - pullX : pullX,
    corner.isTop ? pullY : size.height - pullY,
  );
}

/// Distance-scaled release/cancel settling, bounded to 80..320 ms (zero at rest).
/// The caller supplies the actual commit/cancel target; this makes no navigation
/// decision and does not change page identity. Invalid inputs return zero.
Duration estimateSimulationCurlSettleDuration(
  Size size, {
  required Offset currentTouch,
  required Offset targetTouch,
  Duration fullTurnDuration = simulationTapCurlDuration,
}) {
  if (!_validSize(size) ||
      !_finiteOffset(currentTouch) ||
      !_finiteOffset(targetTouch) ||
      fullTurnDuration <= Duration.zero) {
    return Duration.zero;
  }
  final scale = math.max(size.width, size.height);
  final delta = Offset(
    ((currentTouch.dx - targetTouch.dx) / scale).clamp(-4.0, 4.0),
    ((currentTouch.dy - targetTouch.dy) / scale).clamp(-4.0, 4.0),
  );
  final distance = delta.distance;
  if (distance <= _restTolerance) return Duration.zero;
  final width = size.width / scale;
  final height = size.height / scale;
  final diagonal = math.sqrt(width * width + height * height);
  final fraction = (distance / (2 * diagonal)).clamp(0.0, 1.0);
  final milliseconds = (fullTurnDuration.inMilliseconds * fraction)
      .clamp(80.0, 320.0)
      .round();
  return Duration(milliseconds: milliseconds);
}

bool _finiteOffset(Offset p) => p.dx.isFinite && p.dy.isFinite;

bool _validSize(Size size) =>
    size.width.isFinite &&
    size.height.isFinite &&
    size.width >= _minimumPageExtent &&
    size.height >= _minimumPageExtent &&
    size.width <= _maximumPageExtent &&
    size.height <= _maximumPageExtent;

double _cross(Offset a, Offset b) => a.dx * b.dy - a.dy * b.dx;
