import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../services/rating_service.dart';
import 'rate_person_sheet.dart';
import 'rating_models.dart';
import 'rating_refresh.dart';

const Color _cream = Color(0xFFFEF9EF);

String _starsLabel(int stars) => switch (stars) {
  1 => 'ضعيف',
  2 => 'مقبول',
  3 => 'جيد',
  4 => 'جيد جدًا',
  5 => 'ممتاز',
  _ => '',
};

/// Loads «my rating» of one application and reloads after any rating.
abstract class _MineState<T extends StatefulWidget> extends State<T> {
  final RatingService service = RatingService();
  late Future<RatingModel?> mine;

  String get applicationId;
  bool get toSeeker => true;

  @override
  void initState() {
    super.initState();
    mine = service.getMyRating(applicationId, toSeeker: toSeeker);
    RatingRefresh.tick.addListener(_reload);
  }

  @override
  void dispose() {
    RatingRefresh.tick.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      mine = service.getMyRating(applicationId, toSeeker: toSeeker);
    });
  }
}

/// «★ 4» next to the status badge on a completed card, once I rated.
/// Shows nothing before that.
class RatedBadge extends StatefulWidget {
  const RatedBadge({
    super.key,
    required this.applicationId,
    this.toSeeker = true,
    this.padding = const EdgeInsetsDirectional.only(end: 8),
  });

  final String applicationId;

  /// true: the Provider's rating of the Seeker. false: the Seeker's rating
  /// of the Provider.
  final bool toSeeker;
  final EdgeInsetsGeometry padding;

  @override
  State<RatedBadge> createState() => _RatedBadgeState();
}

class _RatedBadgeState extends _MineState<RatedBadge> {
  @override
  String get applicationId => widget.applicationId;

  @override
  bool get toSeeker => widget.toSeeker;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<RatingModel?>(
      future: mine,
      builder: (context, snapshot) {
        final rating = snapshot.data;
        if (snapshot.connectionState != ConnectionState.done ||
            rating == null) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: widget.padding,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: _cream,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.honey.withValues(alpha: 0.55),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Icon(
                  Icons.star_rounded,
                  size: 15,
                  color: AppColors.honey,
                ),
                const SizedBox(width: 3),
                // height 1 with even leading keeps the number on the same
                // line as the star (the Arabic font adds extra space on top).
                Text(
                  '${rating.stars}',
                  style: AppTextStyles.captionBold.copyWith(
                    color: AppColors.honeyDark,
                    height: 1,
                    leadingDistribution: TextLeadingDistribution.even,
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

/// The small «★ قيّم» button next to «عرض العمل» on the Provider's card
/// (a quarter of the width). Put it inside a Row. Gone once rated or
/// after the 14 days.
class RateSmallButton extends StatefulWidget {
  const RateSmallButton({
    super.key,
    required this.applicationId,
    required this.opportunityId,
    required this.ratedId,
    required this.approvedAt,
    this.personName,
  });

  final String applicationId;
  final String opportunityId;
  final String ratedId;
  final DateTime? approvedAt;
  final String? personName;

  @override
  State<RateSmallButton> createState() => _RateSmallButtonState();
}

class _RateSmallButtonState extends _MineState<RateSmallButton> {
  @override
  String get applicationId => widget.applicationId;

  @override
  Widget build(BuildContext context) {
    final approvedAt = widget.approvedAt;
    if (approvedAt == null || !RatingRules.isOpen(approvedAt)) {
      return const SizedBox.shrink();
    }
    return FutureBuilder<RatingModel?>(
      future: mine,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done ||
            snapshot.data != null) {
          return const SizedBox.shrink();
        }
        return Expanded(
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 8),
            child: FilledButton.tonalIcon(
              onPressed: () => RatingFlow.show(
                context,
                applicationId: widget.applicationId,
                opportunityId: widget.opportunityId,
                ratedId: widget.ratedId,
                toSeeker: true,
                personLabel: 'الباحث',
                personName: widget.personName,
                approvedAt: approvedAt,
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.honey.withValues(alpha: 0.25),
                foregroundColor: AppColors.honeyDark,
                minimumSize: const Size.fromHeight(48),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(Icons.star_rounded, size: 18),
              // One line always: the button is only a quarter of the row,
              // so the word shrinks a little instead of breaking in two.
              label: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('قيّم', maxLines: 1, softWrap: false),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The Seeker's full-width cream button «★ قيّم مقدم الفرصة» on the
/// approved card, with the days left under it. Gone once rated or
/// after the 14 days.
class RateWideButton extends StatefulWidget {
  const RateWideButton({
    super.key,
    required this.applicationId,
    required this.opportunityId,
    required this.ratedId,
    required this.approvedAt,
  });

  final String applicationId;
  final String opportunityId;
  final String ratedId;
  final DateTime? approvedAt;

  @override
  State<RateWideButton> createState() => _RateWideButtonState();
}

class _RateWideButtonState extends _MineState<RateWideButton> {
  @override
  String get applicationId => widget.applicationId;

  @override
  bool get toSeeker => false;

  @override
  Widget build(BuildContext context) {
    final approvedAt = widget.approvedAt;
    if (approvedAt == null || !RatingRules.isOpen(approvedAt)) {
      return const SizedBox.shrink();
    }
    return FutureBuilder<RatingModel?>(
      future: mine,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done ||
            snapshot.data != null) {
          return const SizedBox.shrink();
        }
        final left = RatingRules.daysLeft(approvedAt);
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.tonalIcon(
                onPressed: () => RatingFlow.show(
                  context,
                  applicationId: widget.applicationId,
                  opportunityId: widget.opportunityId,
                  ratedId: widget.ratedId,
                  toSeeker: false,
                  personLabel: 'مقدم الفرصة',
                  approvedAt: approvedAt,
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.honey.withValues(alpha: 0.25),
                  foregroundColor: AppColors.honeyDark,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.star_rounded, size: 20),
                label: const Text('قيّم مقدم الفرصة'),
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
          ),
        );
      },
    );
  }
}

/// «تقييمك للباحث» (Provider) or «تقييمك لمقدم الفرصة» (Seeker) on the
/// details page: the stars and the note I wrote. Shows nothing when
/// there is no rating.
class MyRatingCard extends StatefulWidget {
  const MyRatingCard({
    super.key,
    required this.opportunityId,
    this.toSeeker = true,
    this.padding = const EdgeInsets.only(bottom: 12),
  });

  final String opportunityId;
  final bool toSeeker;

  /// Space around the card (only taken when there is a rating).
  final EdgeInsetsGeometry padding;

  @override
  State<MyRatingCard> createState() => _MyRatingCardState();
}

class _MyRatingCardState extends State<MyRatingCard> {
  late final Future<RatingModel?> _future = _load();

  Future<RatingModel?> _load() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    final suffix = widget.toSeeker ? '_toSeeker' : '_toProvider';
    try {
      final snap = await FirebaseFirestore.instance
          .collection(RatingModel.collection)
          .where('raterId', isEqualTo: uid)
          .where('opportunityId', isEqualTo: widget.opportunityId)
          .get();
      for (final doc in snap.docs) {
        if (doc.id.endsWith(suffix)) {
          return RatingModel.fromMap(doc.data(), doc.id);
        }
      }
    } on FirebaseException {
      // No rating to show.
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<RatingModel?>(
      future: _future,
      builder: (context, snapshot) {
        final rating = snapshot.data;
        if (snapshot.connectionState != ConnectionState.done ||
            rating == null) {
          return const SizedBox.shrink();
        }
        final at = rating.createdAt;
        return Padding(
          padding: widget.padding,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.07),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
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
                    const Icon(
                      Icons.star_border_rounded,
                      color: AppColors.primaryBlue,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      widget.toSeeker ? 'تقييمك للباحث' : 'تقييمك لمقدم الفرصة',
                      style: AppTextStyles.subheadingBold,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (var i = 1; i <= RatingRules.maxStars; i++)
                      Icon(
                        Icons.star_rounded,
                        size: 24,
                        color: i <= rating.stars
                            ? AppColors.honey
                            : AppColors.lightGrey,
                      ),
                    const SizedBox(width: 8),
                    Text(
                      _starsLabel(rating.stars),
                      style: AppTextStyles.labelBold.copyWith(
                        color: AppColors.honeyDark,
                      ),
                    ),
                  ],
                ),
                if (rating.note.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                      decoration: BoxDecoration(
                      color: AppColors.honey.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(rating.note, style: AppTextStyles.body),
                  ),
                ],
                if (at != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'قيّمته في ${at.day}/${at.month}/${at.year}',
                    style: AppTextStyles.caption,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}