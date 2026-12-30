import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/count_text.dart';
import 'applicant_labels.dart';

/// Circular match indicator with the applicant's initial inside it.
/// The ring fills in proportion to [score] (0-100).
class ApplicantMatchRing extends StatelessWidget {
  const ApplicantMatchRing({
    super.key,
    required this.score,
    required this.initial,
    this.avatarAsset = '',
    this.size = 58,
    this.trackColor,
  });

  final int score;
  final String initial;

  /// The avatar the Seeker picked on their own profile. Empty (or a
  /// path that no longer exists) falls back to their first letter.
  final String avatarAsset;

  final double size;

  /// Ring background. Defaults to white on the light screens; the blue
  /// hero card passes a translucent white so the ring stays visible.
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final color = ApplicantLabels.matchColor(score);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: CircularProgressIndicator(
              value: score / 100,
              strokeWidth: 5,
              strokeCap: StrokeCap.round,
              backgroundColor: AppColors.white,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          Container(
            width: size - 14,
            height: size - 14,
            decoration: const BoxDecoration(
              color: AppColors.honey,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            clipBehavior: Clip.antiAlias,
            child: avatarAsset.isEmpty
                ? Text(initial, style: AppTextStyles.titleBold)
                : Padding(
                    padding: EdgeInsets.all(size * 0.09),
                    child: Image.asset(
                      avatarAsset,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) =>
                          Text(initial, style: AppTextStyles.titleBold),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Horizontal match bar with the percentage beside it.
class ApplicantMatchBar extends StatelessWidget {
  const ApplicantMatchBar({super.key, required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    final color = ApplicantLabels.matchColor(score);

    return Row(
      children: [
        Text('التطابق', style: AppTextStyles.captionSemiBold),
        const SizedBox(width: 10),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: score / 100,
              minHeight: 8,
              backgroundColor: AppColors.white,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          '${CountText.digits(score)}%',
          style: CountText.style(size: 14, color: color),
        ),
      ],
    );
  }
}
