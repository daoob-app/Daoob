import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Section heading used on the Seeker screens: the honey bar, an
/// optional blue icon, then the title (same bar as «تعديل المعلومات»).
///
/// Usage:
///   const BarSectionTitle('مسار العمل', icon: Icons.trending_up_rounded)
class BarSectionTitle extends StatelessWidget {
  const BarSectionTitle(this.title, {super.key, this.icon, this.trailing});

  final String title;
  final IconData? icon;

  /// Shown at the other end of the row (e.g. a count).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 6,
          height: 20,
          decoration: BoxDecoration(
            color: AppColors.honey,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        if (icon != null) ...[
          Icon(icon, color: AppColors.primaryBlue, size: 22),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            title,
            style: AppTextStyles.subheading.copyWith(
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}

/// White card (radius 22, soft shadow) with a [BarSectionTitle] on top.
///
/// Usage:
///   BarSectionCard(
///     title: 'وصف الفرصة',
///     icon: Icons.description_outlined,
///     child: Text(...),
///   )
class BarSectionCard extends StatelessWidget {
  const BarSectionCard({
    super.key,
    required this.title,
    required this.child,
    this.icon,
    this.trailing,
    this.error,
    this.margin = EdgeInsets.zero,
  });

  final String title;
  final IconData? icon;
  final Widget child;
  final Widget? trailing;

  /// Red line under the content (a validation message).
  final String? error;

  final EdgeInsetsGeometry margin;

  static const List<BoxShadow> shadow = [
    BoxShadow(color: Color(0x12000000), blurRadius: 10, offset: Offset(0, 2)),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: margin,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: shadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BarSectionTitle(title, icon: icon, trailing: trailing),
          const SizedBox(height: 14),
          child,
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                error!,
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
              ),
            ),
        ],
      ),
    );
  }
}

/// Small rounded-square tile with a tinted background and an icon
/// (notifications, info rows, tips).
class TintedIconTile extends StatelessWidget {
  const TintedIconTile({
    super.key,
    required this.icon,
    required this.color,
    this.background,
    this.size = 42,
    this.iconSize = 22,
    this.radius = 14,
  });

  final IconData icon;
  final Color color;

  /// Defaults to [color] at 14%.
  final Color? background;
  final double size;
  final double iconSize;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: Alignment.center,
      child: Icon(icon, color: color, size: iconSize),
    );
  }
}