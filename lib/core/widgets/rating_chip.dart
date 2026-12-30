import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// "★ 0.0 / 5.0" in a small white chip with a honey border.
///
/// Laid out left-to-right as ONE unit, so inside the app's RTL layout
/// the slash and the 5.0 always stay after the score.
///
/// Usage:
///   RatingChip(rating: provider.rating)
class RatingChip extends StatelessWidget {
  const RatingChip({super.key, required this.rating});

  final double rating;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.honey.withValues(alpha: 0.9)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.star_rounded, color: AppColors.honey, size: 18),
            const SizedBox(width: 4),
            Text(rating.toStringAsFixed(1), style: AppTextStyles.labelBold),
            const SizedBox(width: 4),
            Text(
              '/ 5.0',
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
