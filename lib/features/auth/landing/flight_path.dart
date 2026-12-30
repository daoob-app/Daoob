import 'dart:ui';

/// The curve the bee flies along, from off-screen at the bottom left to
/// the spot where she lands. The dotted trail and the bee both use it,
/// so they always match.
///
/// The curve was designed on a 390 x 844 screen and is scaled to fit
/// the real screen. [landing] is the centre of the bee's final spot.
Path buildFlightPath(Size screen, Offset landing) {
  final sx = screen.width / 390;
  final sy = screen.height / 844;
  Offset p(double x, double y) => Offset(x * sx, y * sy);

  final start = p(-60, 560);
  final c1 = p(30, 480);
  final c2 = p(130, 610);
  final mid = p(165, 450);
  final c3 = p(200, 290);
  final c4 = p(320, 300);

  return Path()
    ..moveTo(start.dx, start.dy)
    ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, mid.dx, mid.dy)
    ..cubicTo(c3.dx, c3.dy, c4.dx, c4.dy, landing.dx, landing.dy);
}