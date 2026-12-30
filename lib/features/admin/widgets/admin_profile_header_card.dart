import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../auth/landing/honeycomb_background.dart';

/// The profile header card used on the Admin "مراجعة طلب التحقق" and
/// "تفاصيل الحساب" screens: a medium-to-sky-blue gradient with the app's
/// existing honeycomb (the same HoneycombBackground used by the landing
/// page and the Provider "حسابي" screen) and a small, faint cloud in the
/// top-left corner. Everything decorative sits behind [child].
///
/// Text on this card should be dark (AppColors.textBrown): the blue is
/// light enough that white text would be hard to read.
///
/// Admin-only on purpose: the shared HeroCard (Dashboard and Provider
/// screens) keeps its own solid blue look.
class AdminProfileHeaderCard extends StatelessWidget {
  const AdminProfileHeaderCard({super.key, required this.child});

  final Widget child;

  static const double _radius = 26;

  /// Medium blue -> sky blue, top-left to bottom-right.
  static const LinearGradient _gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF5AB2FB), Color(0xFF7DC2FC), Color(0xFFBFE2FE)],
    stops: [0.0, 0.45, 1.0],
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: _gradient,
        borderRadius: BorderRadius.circular(_radius),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryBlue.withValues(alpha: 0.22),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // The app's honeycomb, drawn with code (no image asset).
          const Positioned.fill(
            child: HoneycombBackground(enterDelay: Duration.zero),
          ),
          // A small, faint cloud in the top-left corner -- an accent,
          // not an overlay. Three soft puffs that fade to transparent.
          const Positioned(
            left: -14,
            top: -12,
            width: 118,
            height: 62,
            child: IgnorePointer(child: _Cloud()),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
            child: child,
          ),
        ],
      ),
    );
  }
}

class _Cloud extends StatelessWidget {
  const _Cloud();

  @override
  Widget build(BuildContext context) {
    return const Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(left: 8, top: 10, child: _Puff(size: 54, opacity: 0.38)),
        Positioned(left: 40, top: 2, child: _Puff(size: 50, opacity: 0.32)),
        Positioned(left: 70, top: 14, child: _Puff(size: 42, opacity: 0.24)),
      ],
    );
  }
}

/// One misty puff: white in the middle, fading to transparent.
class _Puff extends StatelessWidget {
  const _Puff({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            Colors.white.withValues(alpha: opacity),
            Colors.white.withValues(alpha: 0),
          ],
        ),
      ),
    );
  }
}
