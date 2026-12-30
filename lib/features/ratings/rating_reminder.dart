import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../services/rating_service.dart';
import 'rating_models.dart';

/// A small line on an approved work's card: «بانتظار تقييمك · تبقّى N يومًا».
/// Shown only while the rating is still possible and not yet given.
/// Covers automatic approvals too: it depends on the approval date only.
class RatingReminder extends StatefulWidget {
  const RatingReminder({
    super.key,
    required this.applicationId,
    required this.toSeeker,
    required this.approvedAt,
  });

  final String applicationId;
  final bool toSeeker;
  final DateTime? approvedAt;

  @override
  State<RatingReminder> createState() => _RatingReminderState();
}

class _RatingReminderState extends State<RatingReminder> {
  late final Future<RatingModel?> _mine = RatingService().getMyRating(
    widget.applicationId,
    toSeeker: widget.toSeeker,
  );

  @override
  Widget build(BuildContext context) {
    final approvedAt = widget.approvedAt;
    if (approvedAt == null || !RatingRules.isOpen(approvedAt)) {
      return const SizedBox.shrink();
    }
    return FutureBuilder<RatingModel?>(
      future: _mine,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done ||
            snapshot.data != null) {
          return const SizedBox.shrink();
        }
        final left = RatingRules.daysLeft(approvedAt);
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.honey.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.star_rounded,
                  size: 18,
                  color: AppColors.honeyDark,
                ),
                const SizedBox(width: 6),
                Text(
                  left <= 0
                      ? 'بانتظار تقييمك · اليوم آخر يوم'
                      : 'بانتظار تقييمك · تبقّى $left يومًا',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textBrown,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}