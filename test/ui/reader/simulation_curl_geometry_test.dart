import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/simulation/simulation_curl_geometry.dart';

void main() {
  group('SimulationCurlGeometry', () {
    const size = Size(320, 480);

    test('four corners are mirror symmetric and use the matching corner', () {
      const touch = Offset(240, 350);
      final bottomRight = SimulationCurlGeometry.compute(
        size: size,
        touch: touch,
        corner: SimulationCorner.bottomRight,
      );
      final bottomLeft = SimulationCurlGeometry.compute(
        size: size,
        touch: Offset(size.width - touch.dx, touch.dy),
        corner: SimulationCorner.bottomLeft,
      );
      final topRight = SimulationCurlGeometry.compute(
        size: size,
        touch: Offset(touch.dx, size.height - touch.dy),
        corner: SimulationCorner.topRight,
      );
      final topLeft = SimulationCurlGeometry.compute(
        size: size,
        touch: Offset(size.width - touch.dx, size.height - touch.dy),
        corner: SimulationCorner.topLeft,
      );

      for (final geometry in [bottomRight, bottomLeft, topRight, topLeft]) {
        expect(geometry.state, SimulationCurlState.curling);
        expect(
          geometry.f,
          Offset(
            geometry.corner.isLeft ? 0 : size.width,
            geometry.corner.isTop ? 0 : size.height,
          ),
        );
      }
      _expectOffsetNear(bottomLeft.a, _mirrorX(bottomRight.a, size.width));
      _expectOffsetNear(bottomLeft.e, _mirrorX(bottomRight.e, size.width));
      _expectOffsetNear(bottomLeft.h, _mirrorX(bottomRight.h, size.width));
      _expectOffsetNear(topRight.a, _mirrorY(bottomRight.a, size.height));
      _expectOffsetNear(topRight.e, _mirrorY(bottomRight.e, size.height));
      _expectOffsetNear(topRight.h, _mirrorY(bottomRight.h, size.height));
      _expectOffsetNear(
        topLeft.a,
        _mirrorY(_mirrorX(bottomRight.a, size.width), size.height),
      );
      _expectOffsetNear(
        topLeft.d,
        _mirrorY(_mirrorX(bottomRight.d, size.width), size.height),
      );
    });

    test('reflection is an involution, fixes the crease, and swaps a/f', () {
      for (final corner in SimulationCorner.values) {
        final geometry = SimulationCurlGeometry.compute(
          size: size,
          touch: switch (corner) {
            SimulationCorner.bottomRight => const Offset(242, 350),
            SimulationCorner.topRight => const Offset(242, 130),
            SimulationCorner.bottomLeft => const Offset(78, 350),
            SimulationCorner.topLeft => const Offset(78, 130),
          },
          corner: corner,
        );
        final matrix = geometry.backReflectionMatrix;
        final twice = matrix.clone()..multiply(matrix);
        for (var row = 0; row < 4; row++) {
          for (var column = 0; column < 4; column++) {
            final index = column * 4 + row;
            expect(twice.storage[index], closeTo(row == column ? 1 : 0, 1e-9));
          }
        }
        _expectOffsetNear(
          MatrixUtils.transformPoint(matrix, geometry.e),
          geometry.e,
        );
        _expectOffsetNear(
          MatrixUtils.transformPoint(matrix, geometry.h),
          geometry.h,
        );
        _expectOffsetNear(
          MatrixUtils.transformPoint(matrix, geometry.f),
          geometry.a,
        );
        _expectOffsetNear(
          MatrixUtils.transformPoint(matrix, geometry.a),
          geometry.f,
        );
        final normalSample = geometry.g + geometry.creaseNormal * 7;
        _expectOffsetNear(
          MatrixUtils.transformPoint(matrix, normalSample),
          geometry.g - geometry.creaseNormal * 7,
        );
        const sample = Offset(101, 202);
        _expectOffsetNear(MatrixUtils.transformPoint(twice, sample), sample);
        expect(matrix.storage.every((double value) => value.isFinite), isTrue);
      }
    });

    test('three clipped regions tile the paper without overlap', () {
      const pageSize = Size(240, 360);
      final geometry = SimulationCurlGeometry.compute(
        size: pageSize,
        touch: const Offset(177, 254),
        corner: SimulationCorner.bottomRight,
      );
      final front = geometry.currentFrontPath;
      final back = geometry.curledBackPath;
      final reveal = geometry.nextRevealPath;
      expect(front.getBounds().isEmpty, isFalse);
      expect(back.getBounds().isEmpty, isFalse);
      expect(reveal.getBounds().isEmpty, isFalse);
      expect(_pathAreaEstimate(front, pageSize), greaterThan(0));
      expect(_pathAreaEstimate(back, pageSize), greaterThan(0));
      expect(_pathAreaEstimate(reveal, pageSize), greaterThan(0));

      for (var y = 5.0; y < pageSize.height; y += 5) {
        for (var x = 5.0; x < pageSize.width; x += 5) {
          final point = Offset(x, y);
          final count = [
            front,
            back,
            reveal,
          ].where((path) => path.contains(point)).length;
          expect(
            count,
            1,
            reason: 'page point $point must belong to one region',
          );
        }
      }

      for (final corner in SimulationCorner.values) {
        final sampleTouch = Offset(
          corner.isLeft ? pageSize.width * 0.25 : pageSize.width * 0.75,
          corner.isTop ? pageSize.height * 0.25 : pageSize.height * 0.75,
        );
        final mirrored = SimulationCurlGeometry.compute(
          size: pageSize,
          touch: sampleTouch,
          corner: corner,
        );
        final regions = [
          mirrored.currentFrontPath,
          mirrored.curledBackPath,
          mirrored.nextRevealPath,
        ];
        for (var y = 7.5; y < pageSize.height; y += 15) {
          for (var x = 7.5; x < pageSize.width; x += 15) {
            final point = Offset(x, y);
            expect(
              regions.where((path) => path.contains(point)).length,
              1,
              reason: '$corner: page point $point must belong to one region',
            );
          }
        }
      }

      // Verify the named polygons correspond to the expected physical areas:
      // the curl's free leading half is paper back; the fixed-corner half is
      // the destination page showing through below the fold.
      expect(back.contains(geometry.a), isTrue);
      expect(reveal.contains(geometry.f), isTrue);
      expect(front.contains(Offset(20, 20)), isTrue);
      expect(front.contains(Offset(220, 330)), isFalse);
      expect(back.contains(geometry.f), isFalse);
      expect(reveal.contains(geometry.a), isFalse);
    });

    test(
      'horizontal, vertical, zero, out-of-bounds and extreme sizes stay finite',
      () {
        final cases = <({Size size, Offset touch, SimulationCorner corner})>[
          (
            size: size,
            touch: const Offset(200, 480),
            corner: SimulationCorner.bottomRight,
          ),
          (
            size: size,
            touch: const Offset(320, 240),
            corner: SimulationCorner.bottomRight,
          ),
          (
            size: size,
            touch: const Offset(320, 480),
            corner: SimulationCorner.bottomRight,
          ),
          (
            size: size,
            touch: const Offset(-1e9, 1e9),
            corner: SimulationCorner.bottomRight,
          ),
          (
            size: size,
            touch: const Offset(double.maxFinite, -double.maxFinite),
            corner: SimulationCorner.topLeft,
          ),
          (
            size: const Size(1e7, 1e-6),
            touch: const Offset(5e6, 5e-7),
            corner: SimulationCorner.topRight,
          ),
          (
            size: const Size(1e-6, 1e7),
            touch: const Offset(5e-7, 5e6),
            corner: SimulationCorner.bottomLeft,
          ),
          (
            size: const Size(1e-5, 2e-5),
            touch: const Offset(1.5e-5, 1.8e-5),
            corner: SimulationCorner.bottomRight,
          ),
        ];
        for (final input in cases) {
          final geometry = SimulationCurlGeometry.compute(
            size: input.size,
            touch: input.touch,
            corner: input.corner,
          );
          _expectAllFinite(geometry);
          _expectPathsBounded(geometry);
        }

        final invalid = SimulationCurlGeometry.compute(
          size: size,
          touch: const Offset(double.nan, 0),
          corner: SimulationCorner.bottomRight,
        );
        expect(invalid.state, SimulationCurlState.invalid);
        _expectAllFinite(invalid);
        _expectPathsBounded(invalid);
        final invalidSize = SimulationCurlGeometry.compute(
          size: const Size(double.infinity, 100),
          touch: Offset.zero,
          corner: SimulationCorner.bottomRight,
        );
        expect(invalidSize.state, SimulationCurlState.invalid);
        _expectAllFinite(invalidSize);
      },
    );

    test(
      'bounded curl has explicit REST and fully revealed COMPLETE endpoints',
      () {
        final rest = SimulationCurlGeometry.compute(
          size: size,
          touch: const Offset(320, 480),
          corner: SimulationCorner.bottomRight,
        );
        expect(rest.state, SimulationCurlState.rest);
        expect(rest.currentFrontPath.contains(const Offset(160, 240)), isTrue);
        expect(rest.curledBackPath.getBounds().isEmpty, isTrue);
        expect(rest.nextRevealPath.getBounds().isEmpty, isTrue);

        final touch = computeTapCurlTouchPoint(
          size,
          isForward: true,
          corner: SimulationCorner.bottomRight,
          t: 1,
        );
        final complete = SimulationCurlGeometry.compute(
          size: size,
          touch: touch,
          corner: SimulationCorner.bottomRight,
        );
        expect(complete.state, SimulationCurlState.complete);
        expect(
          complete.currentFrontPath.contains(const Offset(160, 240)),
          isFalse,
        );
        expect(
          complete.curledBackPath.contains(const Offset(160, 240)),
          isFalse,
        );
        expect(
          complete.nextRevealPath.contains(const Offset(160, 240)),
          isTrue,
        );
      },
    );

    test(
      'line intersection distinguishes crossing, parallel, collinear and degenerate',
      () {
        final crossing = intersectSimulationLines(
          const Offset(0, 0),
          const Offset(10, 10),
          const Offset(0, 10),
          const Offset(10, 0),
        );
        expect(crossing.kind, SimulationIntersectionKind.point);
        _expectOffsetNear(crossing.point!, const Offset(5, 5));
        expect(crossing.isOnBothSegments, isTrue);
        expect(
          intersectSimulationLines(
            Offset.zero,
            const Offset(10, 0),
            const Offset(0, 2),
            const Offset(10, 2),
          ).kind,
          SimulationIntersectionKind.parallel,
        );
        expect(
          intersectSimulationLines(
            Offset.zero,
            const Offset(10, 0),
            const Offset(5, 0),
            const Offset(20, 0),
          ).kind,
          SimulationIntersectionKind.collinear,
        );
        expect(
          intersectSimulationLines(
            Offset.zero,
            Offset.zero,
            const Offset(0, 1),
            const Offset(1, 1),
          ).kind,
          SimulationIntersectionKind.degenerate,
        );
        final translated = intersectSimulationLines(
          const Offset(1e12, 1e12),
          const Offset(1e12 + 10, 1e12 + 10),
          const Offset(1e12, 1e12 + 10),
          const Offset(1e12 + 10, 1e12),
        );
        expect(translated.kind, SimulationIntersectionKind.point);
        _expectOffsetNear(
          translated.point!,
          const Offset(1e12 + 5, 1e12 + 5),
          tolerance: 0.001,
        );
      },
    );

    test(
      'tap and keyboard arcs have bounded, directional continuous trajectories',
      () {
        for (final corner in SimulationCorner.values) {
          final forward0 = computeTapCurlTouchPoint(
            size,
            isForward: true,
            corner: corner,
            t: 0,
          );
          final backward0 = computeTapCurlTouchPoint(
            size,
            isForward: false,
            corner: corner,
            t: 0,
          );
          final expectedY = corner.isTop ? 0.0 : size.height;
          expect(forward0.dy, expectedY);
          expect(forward0.dx, size.width);
          expect(backward0.dx, 0);
          expect(backward0.dy, expectedY);

          final atHalf = computeTapCurlTouchPoint(
            size,
            isForward: true,
            corner: corner,
            t: 0.5,
          );
          final atEnd = computeTapCurlTouchPoint(
            size,
            isForward: true,
            corner: corner,
            t: 1,
          );
          expect(atHalf.dx, inInclusiveRange(-size.width, 2 * size.width));
          expect(atHalf.dy, inInclusiveRange(-size.height, 2 * size.height));
          expect(atEnd.dx.isFinite && atEnd.dy.isFinite, isTrue);
          final sampled = [0.0, 0.5, 1.0].map(
            (t) => computeTapCurlTouchPoint(
              size,
              isForward: true,
              corner: corner,
              t: t,
            ),
          );
          expect(
            sampled.every((point) => point.dx.isFinite && point.dy.isFinite),
            isTrue,
          );
          _expectOffsetNear(
            computeTapCurlTouchPoint(
              size,
              isForward: false,
              corner: corner,
              t: 0.5,
            ),
            _mirrorX(atHalf, size.width),
          );
          // Small changes in progress remain small; the angle is not a step.
          final before = computeTapCurlTouchPoint(
            size,
            isForward: true,
            corner: corner,
            t: 0.499,
          );
          final after = computeTapCurlTouchPoint(
            size,
            isForward: true,
            corner: corner,
            t: 0.501,
          );
          expect((after - before).distance, lessThan(10));
        }
        expect(
          computeTapCurlTouchPoint(
            size,
            isForward: true,
            corner: SimulationCorner.bottomRight,
            t: -1,
          ),
          const Offset(320, 480),
        );
        expect(
          computeTapCurlTouchPoint(
            size,
            isForward: true,
            corner: SimulationCorner.bottomRight,
            t: double.nan,
          ),
          const Offset(320, 480),
        );
      },
    );

    test(
      'click corner selection chooses upper or default lower corners by direction',
      () {
        expect(
          selectSimulationCorner(size, isForward: true, clickY: 20),
          SimulationCorner.topRight,
        );
        expect(
          selectSimulationCorner(size, isForward: true, clickY: 300),
          SimulationCorner.bottomRight,
        );
        expect(
          selectSimulationCorner(size, isForward: true),
          SimulationCorner.bottomRight,
        );
        expect(
          selectSimulationCorner(size, isForward: false, clickY: 20),
          SimulationCorner.topLeft,
        );
        expect(
          selectSimulationCorner(size, isForward: false, clickY: 300),
          SimulationCorner.bottomLeft,
        );
        expect(
          selectSimulationCorner(size, isForward: false),
          SimulationCorner.bottomLeft,
        );
      },
    );

    test(
      'settle duration scales with remaining distance and respects its bounds',
      () {
        expect(
          estimateSimulationCurlSettleDuration(
            size,
            currentTouch: const Offset(300, 450),
            targetTouch: const Offset(300, 450),
          ),
          Duration.zero,
        );
        final near = estimateSimulationCurlSettleDuration(
          size,
          currentTouch: const Offset(280, 420),
          targetTouch: const Offset(300, 450),
        );
        final far = estimateSimulationCurlSettleDuration(
          size,
          currentTouch: const Offset(-200, -200),
          targetTouch: const Offset(300, 450),
        );
        expect(near.inMilliseconds, inInclusiveRange(80, 320));
        expect(far.inMilliseconds, inInclusiveRange(80, 320));
        expect(near, lessThan(far));
      },
    );
  });
}

Offset _mirrorX(Offset point, double width) =>
    Offset(width - point.dx, point.dy);

Offset _mirrorY(Offset point, double height) =>
    Offset(point.dx, height - point.dy);

void _expectOffsetNear(
  Offset actual,
  Offset expected, {
  double tolerance = 1e-7,
}) {
  expect(actual.dx, closeTo(expected.dx, tolerance));
  expect(actual.dy, closeTo(expected.dy, tolerance));
}

double _pathAreaEstimate(Path path, Size size) {
  var count = 0;
  const step = 3.0;
  for (var y = step / 2; y < size.height; y += step) {
    for (var x = step / 2; x < size.width; x += step) {
      if (path.contains(Offset(x, y))) count++;
    }
  }
  return count * step * step;
}

void _expectAllFinite(SimulationCurlGeometry geometry) {
  final points = [
    geometry.a,
    geometry.f,
    geometry.g,
    geometry.e,
    geometry.h,
    geometry.c,
    geometry.j,
    geometry.b,
    geometry.k,
    geometry.d,
    geometry.i,
    geometry.creaseDirection,
    geometry.creaseNormal,
  ];
  for (final point in points) {
    expect(point.dx.isFinite && point.dy.isFinite, isTrue, reason: '$point');
  }
  final controlLimit =
      8 *
      math.sqrt(
        geometry.size.width * geometry.size.width +
            geometry.size.height * geometry.size.height,
      );
  for (final point in points.take(11)) {
    expect((point - geometry.f).distance, lessThanOrEqualTo(controlLimit));
  }
  expect(geometry.estimatedCurlRadius.isFinite, isTrue);
  expect(geometry.curvatureWidth.isFinite, isTrue);
  expect(
    geometry.backReflectionMatrix.storage.every(
      (double value) => value.isFinite,
    ),
    isTrue,
  );
}

void _expectPathsBounded(SimulationCurlGeometry geometry) {
  final bounds = [
    geometry.currentFrontPath.getBounds(),
    geometry.curledBackPath.getBounds(),
    geometry.nextRevealPath.getBounds(),
    geometry.curlOutlinePath.getBounds(),
  ];
  final coordinateLimit =
      8 *
      math.sqrt(
        geometry.size.width * geometry.size.width +
            geometry.size.height * geometry.size.height,
      );
  for (final rect in bounds) {
    expect(rect.left.isFinite && rect.top.isFinite, isTrue);
    expect(rect.right.isFinite && rect.bottom.isFinite, isTrue);
    expect(rect.left, greaterThanOrEqualTo(-coordinateLimit));
    expect(rect.top, greaterThanOrEqualTo(-coordinateLimit));
    expect(
      rect.right,
      lessThanOrEqualTo(geometry.size.width + coordinateLimit),
    );
    expect(
      rect.bottom,
      lessThanOrEqualTo(geometry.size.height + coordinateLimit),
    );
  }
}
