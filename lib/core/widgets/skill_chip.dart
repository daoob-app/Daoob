import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// How a skill chip is coloured.
enum SkillChipTone {
  /// The look used on the Seeker's own profile.
  normal,

  /// A required skill the Seeker has (applicant profile).
  matched,

  /// A required skill the Seeker doesn't have (applicant profile).
  missing,
}

/// The one skill chip used wherever a Seeker's skills are listed, so the
/// Seeker's own profile and the profile a Provider opens look the same:
/// padding 12 x 7, radius 20, label text style.
class SkillChip extends StatelessWidget {
  const SkillChip(this.label, {super.key, this.tone = SkillChipTone.normal});

  final String label;
  final SkillChipTone tone;

  @override
  Widget build(BuildContext context) {
    final (Color background, Color foreground, IconData? icon) = switch (tone) {
      SkillChipTone.normal => (
        AppColors.honey.withValues(alpha: 0.4),
        AppColors.textBrown,
        null,
      ),
      SkillChipTone.matched => (
        AppColors.successLight,
        AppColors.successDark,
        Icons.check_rounded,
      ),
      SkillChipTone.missing => (
        AppColors.lightGrey,
        AppColors.grey,
        null,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: foreground),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              style: AppTextStyles.label.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}
