import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../services/rating_service.dart';
import '../work/work_widgets.dart';
import 'rate_person_sheet.dart';
import 'rating_models.dart';

/// The card on an approved work: «قيّم الباحث» / «قيّم مقدم الفرصة».
///
///   * already rated        -> the stars that were given;
///   * inside the 14 days   -> a button that opens the rating sheet;
///   * after the 14 days    -> «انتهت مهلة التقييم».
///
/// Shown nothing when the approval date is unknown (older data).
class RatingPrompt extends StatefulWidget {
  const RatingPrompt({
    super.key,
    required this.applicationId,
    required this.opportunityId,
    required this.ratedId,
    required this.toSeeker,
    required this.personLabel,
    required this.approvedAt,
    this.personName,
  });

  final String applicationId;
  final String opportunityId;
  final String ratedId;
  final bool toSeeker;

  /// «الباحث» or «مقدم الفرصة».
  final String personLabel;
  final String? personName;
  final DateTime? approvedAt;

  @override
  State<RatingPrompt> createState() => _RatingPromptState();
}

class _RatingPromptState extends State<RatingPrompt> {
  final RatingService _service = RatingService();
  late Future<RatingModel?> _mine;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _mine = _service.getMyRating(
      widget.applicationId,
      toSeeker: widget.toSeeker,
    );
  }

  Future<void> _open() async {
    final sent = await RatingFlow.show(
      context,
      applicationId: widget.applicationId,
      opportunityId: widget.opportunityId,
      ratedId: widget.ratedId,
      toSeeker: widget.toSeeker,
      personLabel: widget.personLabel,
      personName: widget.personName,
      approvedAt: widget.approvedAt,
    );
    if (sent && mounted) setState(_load);
  }

  @override
  Widget build(BuildContext context) {
    final approvedAt = widget.approvedAt;
    if (approvedAt == null) return const SizedBox.shrink();
    // The Provider rates from the «مكتملة» card now, not from this page.
    if (widget.toSeeker) return const SizedBox.shrink();

    return FutureBuilder<RatingModel?>(
      future: _mine,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox.shrink();
        }
        final mine = snapshot.data;

        final Widget child;
        if (mine != null) {
          child = Row(
            children: [
              for (var i = 1; i <= RatingRules.maxStars; i++)
                Icon(
                  Icons.star_rounded,
                  size: 24,
                  color: i <= mine.stars ? AppColors.honey : AppColors.lightGrey,
                ),
              const SizedBox(width: 10),
              Text('تم التقييم', style: AppTextStyles.caption),
            ],
          );
        } else if (RatingRules.isOpen(approvedAt)) {
          final left = RatingRules.daysLeft(approvedAt);
          child = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ElevatedButton.icon(
                onPressed: _open,
                icon: const Icon(Icons.star_rounded),
                label: Text('قيّم ${widget.personLabel}'),
              ),
              const SizedBox(height: 8),
              Text(
                left <= 0
                    ? 'اليوم آخر يوم للتقييم'
                    : 'تبقّى $left يومًا للتقييم',
                style: AppTextStyles.caption,
                textAlign: TextAlign.center,
              ),
            ],
          );
        } else {
          child = Text(
            'انتهت مهلة التقييم (14 يومًا)',
            style: AppTextStyles.caption,
          );
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: WorkSectionCard(
            title: 'تقييم ${widget.personLabel}',
            icon: Icons.star_outline_rounded,
            child: child,
          ),
        );
      },
    );
  }
}