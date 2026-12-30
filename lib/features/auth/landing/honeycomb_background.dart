import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The honeycomb behind the landing page: tone-on-tone cells that fade
/// out behind the text, with a few cells that slowly twinkle. It is drawn
/// with code, so there is no image to load.
class HoneycombBackground extends StatefulWidget {
  const HoneycombBackground({
    super.key,
    this.enterDelay = const Duration(milliseconds: 3200),
  });

  /// How long to wait before the honeycomb fades in.
  final Duration enterDelay;

  @override
  State<HoneycombBackground> createState() => _HoneycombBackgroundState();
}

class _HoneycombBackgroundState extends State<HoneycombBackground>
    with TickerProviderStateMixin {
  late final AnimationController _twinkle = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  late final Animation<double> _fade = CurvedAnimation(
    parent: _enter,
    curve: Curves.easeOut,
  );

  Timer? _delay;

  @override
  void initState() {
    super.initState();
    _delay = Timer(widget.enterDelay, () {
      if (mounted) _enter.forward();
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    _twinkle.dispose();
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: FadeTransition(
        opacity: _fade,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _HoneycombPainter(_twinkle),
          ),
        ),
      ),
    );
  }
}

class _HoneycombPainter extends CustomPainter {
  _HoneycombPainter(this.twinkle) : super(repaint: twinkle);

  final Animation<double> twinkle;

  static const double _size = 44; // cell radius before the gap
  static const double _gap = 3; // space between neighbouring cells
  static const List<double> _whiteAlphas = [0.10, 0.22, 0.16, 0.30, 0.12];

  static const Color _deepBlue = Color(0xFF1E88E5);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final cellRadius = _size - _gap;
    final cellHeight = math.sqrt(3) * _size;
    final cols = (size.width / (1.5 * _size)).ceil() + 1;
    final rows = (size.height / cellHeight).ceil() + 1;

    // Everything is drawn on one layer, so the fade-out behind the text
    // can be applied to the whole honeycomb at the end.
    canvas.saveLayer(rect, Paint());

    for (var i = 0; i <= cols; i++) {
      final cx = i * 1.5 * _size;
      for (var j = -1; j <= rows; j++) {
        final cy = j * cellHeight + (i.isOdd ? cellHeight / 2 : 0);
        if (cy < -cellHeight || cy > size.height + cellHeight) continue;

        final lower = cy > size.height * 0.616;
        Color color;
        double alpha;
        if (!lower && (i * 3 + j) % 5 == 1) {
          color = _deepBlue;
          alpha = 0.12;
        } else {
          color = Colors.white;
          alpha = _whiteAlphas[(i * 7 + j * 13) % 5] * (lower ? 1.6 : 1.0);
        }

        // A few cells slowly fade in and out.
        if ((i + 2 * j) % 6 == 0) {
          final phase = ((i * 3 + j * 5) % 9) * 0.7; // seconds
          final u = ((twinkle.value * 6 - phase) / 6) % 1.0;
          alpha *= 0.6 + 0.4 * math.cos(2 * math.pi * u);
        }

        final path = Path();
        for (var k = 0; k < 6; k++) {
          final angle = k * math.pi / 3;
          final x = cx + cellRadius * math.cos(angle);
          final y = cy + cellRadius * math.sin(angle);
          if (k == 0) {
            path.moveTo(x, y);
          } else {
            path.lineTo(x, y);
          }
        }
        path.close();

        canvas.drawPath(path, Paint()..color = color.withValues(alpha: alpha));
      }
    }

    // Fade the honeycomb to about a third of its strength in the band
    // where the badge, the name and the tagline sit.
    final mask = Paint()
      ..blendMode = BlendMode.dstIn
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white,
          Colors.white,
          Colors.white.withValues(alpha: 0.30),
          Colors.white.withValues(alpha: 0.30),
          Colors.white,
          Colors.white,
          Colors.white.withValues(alpha: 0.45),
          Colors.white.withValues(alpha: 0.45),
        ],
        stops: const [0.0, 0.32, 0.40, 0.57, 0.66, 0.76, 0.82, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, mask);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HoneycombPainter oldDelegate) => false;
}
