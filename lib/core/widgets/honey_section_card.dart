import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_decorations.dart';

/// White section card used across the app: a [SectionIcon] tile + [title]
/// (and an optional [trailing] widget), then [child].
///
/// It was cream ("honey") before; it is now white so every info card
/// matches the white cards on the Seeker and Provider screens. The name
/// is kept so no screen has to change.
///
/// Usage:
///   HoneySectionCard(
///     title: 'معلومات الحساب',
///     icon: Icons.badge_outlined,
///     child: DetailRows([...]),
///   )
class HoneySectionCard extends StatelessWidget {
  const HoneySectionCard({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
    this.isError = false,
  });

  final String title;
  final IconData icon;
  final Widget child;

  /// Shown at the end of the heading row (e.g. a count).
  final Widget? trailing;

  /// Switches the heading icon to the error colours.
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SectionIcon(icon, isError: isError),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: AppDecorations.sectionTitle)),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// The one section-heading icon used across the honey cards: a 36x36
/// white tile (radius 12) with a honey border and a 20 pt blue icon.
/// [isError] switches it to the error colours (e.g. a missing document).
class SectionIcon extends StatelessWidget {
  const SectionIcon(this.icon, {super.key, this.isError = false});

  final IconData icon;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: isError
            ? AppColors.error.withValues(alpha: 0.10)
            : AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isError
              ? AppColors.error.withValues(alpha: 0.35)
              : AppDecorations.honeyBorder,
        ),
      ),
      alignment: Alignment.center,
      child: Icon(
        icon,
        size: 20,
        color: isError ? AppColors.error : AppColors.primaryBlue,
      ),
    );
  }
}
