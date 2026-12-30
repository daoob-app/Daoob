import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Slow clouds drifting across the sky. Put it behind the honeycomb.
/// Positions are designed on a 390 x 844 screen and scaled to fit.
class LandingSkyLife extends StatefulWidget {
  const LandingSkyLife.clouds({super.key});

  @override
  State<LandingSkyLife> createState() => _LandingSkyLifeState();
}

class _LandingSkyLifeState extends State<LandingSkyLife>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _seconds = ValueNotifier(0);
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) => _seconds.value = d.inMicroseconds / 1e6)
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _seconds.dispose();
    super.dispose();
  }

  // Each cloud: top, width, seconds per crossing, head start, opacity.
  static const List<List<double>> _clouds = [
    [70, 110, 26, 0, 0.85],
    [170, 80, 34, 14, 0.60],
  ];

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, box) {
            final sx = box.biggest.width / 390;
            final sy = box.biggest.height / 844;

            return ValueListenableBuilder<double>(
              valueListenable: _seconds,
              builder: (context, t, _) {
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final c in _clouds)
                      Positioned(
                        // Slides from -160 to 560 (design px), then again.
                        left: (-160 + 720 * (((t + c[3]) % c[2]) / c[2])) * sx,
                        top: c[0] * sy,
                        child: Opacity(
                          opacity: c[4],
                          child: _cloud(c[1] * sx, sx),
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _pill() => const DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.all(Radius.circular(30)),
        ),
      );

  Widget _cloud(double w, double s) {
    return SizedBox(
      width: w,
      height: 26 * s,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: _pill()),
          Positioned(
            left: w * 0.18,
            top: -14 * s,
            width: w * 0.42,
            height: 30 * s,
            child: _pill(),
          ),
          Positioned(
            left: w * 0.46,
            top: -9 * s,
            width: w * 0.30,
            height: 22 * s,
            child: _pill(),
          ),
        ],
      ),
    );
  }
}