import 'dart:math' as math;

import 'package:flutter/rendering.dart';

enum FluidEdgeSide { left, right }

class _FluidPoint {
  _FluidPoint({required this.y}) : x = 0, vx = 0;

  final double y;
  double x;
  double vx;
}

class FluidEdge {
  FluidEdge({this.count = 24, this.side = FluidEdgeSide.right})
    : _points = List.generate(count, (i) => _FluidPoint(y: i / (count - 1)));

  final int count;
  FluidEdgeSide side;
  final List<_FluidPoint> _points;

  double originY = 0.5;
  double dragAdvance = 0.0;
  bool isDragging = false;
  bool completing = false;
  double _phaseTime = 0.0;

  double get averageAdvance {
    var sum = 0.0;
    for (final pt in _points) {
      sum += pt.x.clamp(0.0, 1.0);
    }
    return sum / _points.length;
  }

  bool get isFullyCovered {
    if (!completing || isDragging) return false;
    if (_phaseTime > 1.6) return true;
    for (final pt in _points) {
      if (pt.x < 1.01) return false;
    }
    return true;
  }

  bool get isFullyDismissed {
    if (completing || isDragging) return false;
    if (_phaseTime > 1.6) return true;
    for (final pt in _points) {
      if (pt.x.abs() > 0.005 || pt.vx.abs() > 0.05) return false;
    }
    return true;
  }

  void reset({required FluidEdgeSide newSide, required double newOriginY}) {
    side = newSide;
    originY = newOriginY.clamp(0.08, 0.92);
    dragAdvance = 0.0;
    isDragging = false;
    completing = false;
    _phaseTime = 0.0;
    for (final pt in _points) {
      pt.x = 0.0;
      pt.vx = 0.0;
    }
  }

  void injectDragImpulse(double deltaAdvance) {
    final impulse = (deltaAdvance * 18.0).clamp(-3.2, 3.2);
    for (final pt in _points) {
      final dy = (pt.y - originY).abs();
      final bulge = math.exp(-(dy * dy) / (2 * 0.21 * 0.21));
      final shoulder = math.exp(-math.pow(dy - 0.34, 2) / (2 * 0.14 * 0.14));
      pt.vx += impulse * (bulge * 1.15 - shoulder * 0.22);
    }
  }

  void startAutoSweep({
    required FluidEdgeSide newSide,
    required double newOriginY,
  }) {
    reset(newSide: newSide, newOriginY: newOriginY);
    completing = true;
    for (final pt in _points) {
      final dy = (pt.y - originY).abs();
      final bell = math.exp(-(dy * dy) / (2 * 0.22 * 0.22));
      pt.vx = 0.55 + 3.6 * bell;
    }
  }

  void releaseDrag({
    required bool shouldComplete,
    double normalizedFlickVelocity = 0.0,
  }) {
    isDragging = false;
    completing = shouldComplete;
    _phaseTime = 0.0;

    final clampedFlick = normalizedFlickVelocity.clamp(-4.5, 4.5);
    for (final pt in _points) {
      final dy = (pt.y - originY).abs();
      final bell = math.exp(-(dy * dy) / (2 * 0.25 * 0.25));
      pt.vx += clampedFlick * (0.4 + 0.75 * bell);
    }
  }

  void tick(double dtSeconds) {
    final dt = dtSeconds.clamp(0.001, 0.033);
    if (!isDragging) {
      _phaseTime += dt;
    }

    final prevX = List<double>.generate(count, (i) => _points[i].x);

    for (var i = 0; i < count; i++) {
      final pt = _points[i];
      final dy = (pt.y - originY).abs();

      final spread = isDragging ? 0.21 : 0.27;
      final bulge = math.exp(-(dy * dy) / (2 * spread * spread));
      final shoulder =
          math.exp(-math.pow(dy - 0.32, 2) / (2 * 0.13 * 0.13)) * 0.22;

      late final double targetX;
      late final double stiffness;
      late final double damping;

      if (isDragging) {
        final baseAdvance = math.pow(dragAdvance.clamp(0.0, 1.0), 1.65);
        final peakAdvance = (dragAdvance * 1.42).clamp(0.0, 1.18);
        final organicOffset =
            (peakAdvance - baseAdvance) * bulge - dragAdvance * shoulder * 0.65;
        targetX = (baseAdvance + organicOffset).clamp(0.0, 1.18);
        stiffness = 210.0 + 180.0 * bulge;
        damping = 8.2 + 2.0 * bulge;
      } else if (completing) {
        final edgeDelay = dy * 0.16;
        final localT = ((_phaseTime - edgeDelay) / 0.32).clamp(0.0, 1.0);
        final eased = 1.0 - math.pow(1.0 - localT, 2.3).toDouble();
        final envelope = math.sin(math.pi * localT);
        final ripple =
            0.10 *
            envelope *
            math.sin(pt.y * math.pi * 3.0 - _phaseTime * 11.0);

        targetX = 1.09 * eased + ripple + 0.08 * bulge * envelope;
        stiffness = 155.0 + 115.0 * bulge;
        damping = 8.0 + 1.8 * bulge;
      } else {
        targetX = 0.0;
        stiffness = 220.0 + 60.0 * (1.0 - bulge);
        damping = 8.2;
      }

      final leftNeighbor = i > 0 ? prevX[i - 1] : prevX[i];
      final rightNeighbor = i < count - 1 ? prevX[i + 1] : prevX[i];
      final neighborAvg = (leftNeighbor + rightNeighbor) * 0.5;
      final couplingForce = (neighborAvg - prevX[i]) * 260.0;

      final springForce = (targetX - prevX[i]) * stiffness;
      final dampingForce = -pt.vx * damping;

      pt.vx += (springForce + couplingForce + dampingForce) * dt;
      pt.x = prevX[i] + pt.vx * dt;

      if (!completing && pt.x < 0.0) {
        pt.x = 0.0;
        if (pt.vx < 0) {
          pt.vx = -pt.vx * 0.25;
        }
      }
    }
  }

  Path buildPath(Size size) {
    if (isFullyCovered) {
      return Path()..addRect(Offset.zero & size);
    }

    final width = size.width;
    final height = size.height;
    final screenPts = List<Offset>.generate(count, (i) {
      final pt = _points[i];
      final clampedAdvance = pt.x.clamp(0.0, 1.18);
      final px = side == FluidEdgeSide.right
          ? width * (1.0 - clampedAdvance)
          : width * clampedAdvance;
      return Offset(px, pt.y * height);
    });

    final path = Path()..moveTo(screenPts.first.dx, 0);

    for (var i = 0; i < screenPts.length - 1; i++) {
      final p0 = screenPts[i];
      final p1 = screenPts[i + 1];
      final mid = Offset((p0.dx + p1.dx) * 0.5, (p0.dy + p1.dy) * 0.5);
      path.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
    }

    path.lineTo(screenPts.last.dx, height);

    if (side == FluidEdgeSide.right) {
      path
        ..lineTo(width, height)
        ..lineTo(width, 0);
    } else {
      path
        ..lineTo(0, height)
        ..lineTo(0, 0);
    }
    path.close();
    return path;
  }
}

class FluidEdgeClipper extends CustomClipper<Path> {
  const FluidEdgeClipper(this.edge, {required this.repaintVersion});

  final FluidEdge edge;
  final int repaintVersion;

  @override
  Path getClip(Size size) => edge.buildPath(size);

  @override
  bool shouldReclip(covariant FluidEdgeClipper oldClipper) =>
      repaintVersion != oldClipper.repaintVersion || edge != oldClipper.edge;
}
