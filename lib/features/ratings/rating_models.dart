import 'package:cloud_firestore/cloud_firestore.dart';

/// The rules of ratings, in one place (the Firestore rules enforce the
/// same numbers: 1-5 stars, a note up to 300 characters, 14 days).
class RatingRules {
  RatingRules._();

  static const int minStars = 1;
  static const int maxStars = 5;
  static const int maxNoteLength = 300;

  /// How long after approval a rating can still be written.
  static const Duration window = Duration(days: 14);

  /// `ratings/{applicationId}_toSeeker`: the Provider rates the Seeker.
  /// `ratings/{applicationId}_toProvider`: the Seeker rates the Provider.
  static String ratingId(String applicationId, {required bool toSeeker}) =>
      '${applicationId}_${toSeeker ? 'toSeeker' : 'toProvider'}';

  /// Last moment a rating is accepted for a work approved at [approvedAt].
  static DateTime deadlineFor(DateTime approvedAt) => approvedAt.add(window);

  /// Whole days left in the window (0 when it is the last day or over).
  static int daysLeft(DateTime approvedAt, {DateTime? now}) {
    final left = deadlineFor(approvedAt).difference(now ?? DateTime.now());
    return left.isNegative ? 0 : left.inDays;
  }

  static bool isOpen(DateTime approvedAt, {DateTime? now}) =>
      !(now ?? DateTime.now()).isAfter(deadlineFor(approvedAt));
}

/// One rating, `ratings/{id}`. Written once, never edited. The note is
/// private: only the rater, the rated person and an Admin can read it.
class RatingModel {
  const RatingModel({
    required this.id,
    required this.applicationId,
    required this.opportunityId,
    required this.raterId,
    required this.ratedId,
    required this.stars,
    required this.note,
    this.createdAt,
  });

  static const String collection = 'ratings';

  final String id;
  final String applicationId;
  final String opportunityId;
  final String raterId;
  final String ratedId;
  final int stars;
  final String note;
  final DateTime? createdAt;

  factory RatingModel.fromMap(Map<String, dynamic> map, String id) {
    final created = map['createdAt'];
    return RatingModel(
      id: id,
      applicationId: map['applicationId'] as String? ?? '',
      opportunityId: map['opportunityId'] as String? ?? '',
      raterId: map['raterId'] as String? ?? '',
      ratedId: map['ratedId'] as String? ?? '',
      stars: map['stars'] is num ? (map['stars'] as num).toInt() : 0,
      note: map['note'] as String? ?? '',
      createdAt: created is Timestamp ? created.toDate() : null,
    );
  }
}

/// The totals behind someone's average, `reputation/{uid}`.
/// Average = [ratingSum] / [ratingCount]. No document (or a count of 0)
/// means «جديد»: never show 0.0.
class ReputationModel {
  const ReputationModel({this.ratingSum = 0, this.ratingCount = 0});

  static const String collection = 'reputation';

  /// Nobody rated them yet.
  static const ReputationModel none = ReputationModel();

  final int ratingSum;
  final int ratingCount;

  bool get hasRatings => ratingCount > 0;

  /// 0 when there are no ratings (check [hasRatings] before showing it).
  double get average => ratingCount == 0 ? 0 : ratingSum / ratingCount;

  /// «4.8», or «جديد» when there are no ratings yet.
  String get averageLabel => hasRatings ? average.toStringAsFixed(1) : 'جديد';

  /// The value the applicant match score uses: a neutral 4.0 when there
  /// are no ratings, so a new person is neither punished nor favoured.
  double get averageForMatch => hasRatings ? average : neutralAverage;

  static const double neutralAverage = 4.0;

  factory ReputationModel.fromMap(Map<String, dynamic>? map) {
    if (map == null) return none;
    return ReputationModel(
      ratingSum: map['ratingSum'] is num ? (map['ratingSum'] as num).toInt() : 0,
      ratingCount:
          map['ratingCount'] is num ? (map['ratingCount'] as num).toInt() : 0,
    );
  }
}