import 'package:flutter/material.dart';

/// The Daoob bee with her three poses:
///  - pointing, while she flies in;
///  - hands on hips, once she has landed (with a small squash);
///  - arms up and jumping, for a moment every few seconds.
///
/// The pictures are trimmed to the bee, so everything is laid out on a
/// 150 x 190 box and scaled to [height].
class LandingBee extends StatelessWidget {
  const LandingBee({
    super.key,
    required this.height,
    required this.landing,
    required this.joy,
  });

  final double height;

  /// 0 -> 1 as she lands.
  final Animation<double> landing;

  /// Loops 0 -> 1; the jump for joy happens inside the loop.
  final Animation<double> joy;

  static const String flyingPose = 'assets/images/landing/bee_pointing.png';
  static const String standingPose =
      'assets/images/landing/bee_hands_on_hips.png';
  static const String happyPose = 'assets/images/landing/bee_happy.png';
  static const List<String> poses = [flyingPose, standingPose, happyPose];

  /// The width of her box for a given height.
  static double widthFor(double height) => height * 150 / 190;

  static const List<List<double>> _standingOpacity = [
    [0.0, 1.0], [0.68, 1.0], [0.70, 0.0], [0.95, 0.0], [0.97, 1.0], [1.0, 1.0],
  ];
  static const List<List<double>> _happyOpacity = [
    [0.0, 0.0], [0.68, 0.0], [0.70, 1.0], [0.95, 1.0], [0.97, 0.0], [1.0, 0.0],
  ];
  // The jump, as a fraction of her height (negative = up).
  static const List<List<double>> _jump = [
    [0.0, 0.0], [0.68, 0.0], [0.70, -0.02], [0.76, -0.137],
    [0.83, 0.0], [0.89, -0.063], [0.94, 0.0], [1.0, 0.0],
  ];

  @override
  Widget build(BuildContext context) {
    final s = height / 190; // design px -> real px

    return SizedBox(
      width: widthFor(height),
      height: height,
      child: AnimatedBuilder(
        animation: Listenable.merge([landing, joy]),
        builder: (context, _) {
          final l = landing.value;
          final j = joy.value;

          final flyOpacity = (1 - l * 2).clamp(0.0, 1.0);

          final standIn = (l / 0.55).clamp(0.0, 1.0);
          final standOpacity = standIn * _piecewise(j, _standingOpacity);
          final double sx;
          final double sy;
          if (l < 0.55) {
            final u = l / 0.55;
            sx = 0.8 + (1.07 - 0.8) * u;
            sy = 1.12 + (0.93 - 1.12) * u;
          } else {
            final u = (l - 0.55) / 0.45;
            sx = 1.07 + (1.0 - 1.07) * u;
            sy = 0.93 + (1.0 - 0.93) * u;
          }

          final happyOpacity = _piecewise(j, _happyOpacity);
          final jumpDy = _piecewise(j, _jump) * height;

          return Stack(
            clipBehavior: Clip.none,
            children: [
              if (flyOpacity > 0)
                Positioned(
                  left: 13.5 * s,
                  top: 22 * s,
                  width: 123 * s,
                  height: 150 * s,
                  child: Opacity(
                    opacity: flyOpacity,
                    child: Image.asset(flyingPose, fit: BoxFit.fill),
                  ),
                ),
              if (standOpacity > 0)
                Positioned(
                  left: 13 * s,
                  top: 0,
                  width: 124 * s,
                  height: 190 * s,
                  child: Opacity(
                    opacity: standOpacity,
                    child: Transform(
                      alignment: Alignment.bottomCenter,
                      transform: Matrix4.diagonal3Values(sx, sy, 1),
                      child: Image.asset(standingPose, fit: BoxFit.fill),
                    ),
                  ),
                ),
              if (happyOpacity > 0)
                Positioned(
                  left: 19 * s,
                  top: -10 * s + jumpDy,
                  width: 113 * s,
                  height: 200 * s,
                  child: Opacity(
                    opacity: happyOpacity,
                    child: Image.asset(happyPose, fit: BoxFit.fill),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Reads a value off a list of [time, value] points, in a straight line
/// between neighbouring points.
double _piecewise(double t, List<List<double>> keys) {
  for (var i = 1; i < keys.length; i++) {
    if (t <= keys[i][0]) {
      final a = keys[i - 1];
      final b = keys[i];
      final span = b[0] - a[0];
      if (span == 0) return b[1];
      return a[1] + (b[1] - a[1]) * ((t - a[0]) / span);
    }
  }
  return keys.last[1];
}