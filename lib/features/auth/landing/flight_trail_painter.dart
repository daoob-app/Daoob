import 'package:flutter/material.dart';

import 'flight_path.dart';

/// The dotted trail the bee leaves behind her. [progress] goes from 0 to 1
/// and reveals the dots along the flight path.
class FlightTrail extends StatelessWidget {
  const FlightTrail({
    super.key,
    required this.progress,
    required this.landing,
  });

  final Animation<double> progress;

  /// The centre of the bee's final spot.
  final Offset landing;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _TrailPainter(progress, landing),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _TrailPainter extends CustomPainter {
  _TrailPainter(this.progress, this.landing) : super(repaint: progress);

  final Animation<double> progress;
  final Offset landing;

  static const double _spacing = 12; // distance between two dots
  static const double _dotRadius = 2;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t <= 0) return;

    final metrics = buildFlightPath(size, landing).computeMetrics().toList();
    if (metrics.isEmpty) return;

    final metric = metrics.first;
    final reach = metric.length * t;
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.9);

    for (double d = 0; d <= reach; d += _spacing) {
      final position = metric.getTangentForOffset(d)?.position;
      if (position != null) canvas.drawCircle(position, _dotRadius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TrailPainter oldDelegate) =>
      oldDelegate.landing != landing;
}