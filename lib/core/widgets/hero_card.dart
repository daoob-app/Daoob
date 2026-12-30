import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_decorations.dart';

/// Daoob's blue gradient card (as on the Admin Dashboard and the
/// profile headers): [child] on top of soft decorative circles.
///
/// [decorations] are painted behind [child] -- usually
/// [PositionedDirectional] widgets inside the card's Stack. The default
/// is two soft circles; pass your own list to add an illustration or
/// move them.
///
/// Usage:
///   HeroCard(
///     child: Text('...', style: TextStyle(color: AppColors.white)),
///   )
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
    this.radius = 26,
    this.decorations = defaultDecorations,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final List<Widget> decorations;

  /// One large white circle at the bottom end and a small honey circle
  /// near the top.
  static const List<Widget> defaultDecorations = [
    PositionedDirectional(
      end: -50,
      bottom: -70,
      child: DecorativeCircle(size: 190, color: DecorativeCircle.softWhite),
    ),
    PositionedDirectional(
      end: 60,
      top: -46,
      child: DecorativeCircle(size: 110, color: DecorativeCircle.softHoney),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppDecorations.heroCard(radius: radius),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          ...decorations,
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

/// A plain filled circle, used as a soft background decoration.
class DecorativeCircle extends StatelessWidget {
  const DecorativeCircle({super.key, required this.size, required this.color});

  /// White at 10% -- for use on the blue hero card.
  static const Color softWhite = Color(0x1AFFFFFF);

  /// [AppColors.honey] at 22% -- for use on the blue hero card.
  static const Color softHoney = Color(0x38FACA78);

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// Round profile picture with a honey background and a white ring, as
/// used on the blue hero cards. Shows [assetPath] when it is set (and
/// loads), otherwise [fallback].
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.fallback,
    this.assetPath = '',
    this.size = 78,
  });

  final String assetPath;
  final Widget fallback;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.honey,
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.white.withValues(alpha: 0.9),
          width: 4,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x400A3264),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: assetPath.isEmpty
          ? fallback
          : Padding(
              padding: const EdgeInsets.all(6),
              child: Image.asset(
                assetPath,
                fit: BoxFit.contain,
                // A saved path that no longer exists in assets must
                // never crash the screen.
                errorBuilder: (context, error, stackTrace) => fallback,
              ),
            ),
    );
  }
}
