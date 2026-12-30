import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../features/ratings/rating_models.dart';
import 'dart:async';

/// Thrown with a ready-to-show Arabic message, so screens never see a
/// Firebase error string.
class RatingException implements Exception {
  const RatingException(this.message);

  final String message;

  @override
  String toString() => message;
}

class RatingMessages {
  RatingMessages._();

  static const String notSignedIn = 'انتهت الجلسة، يرجى تسجيل الدخول مرة أخرى';
  static const String invalidStars = 'اختر عدد النجوم أولًا';
  static const String noteTooLong = 'الملاحظة يجب ألا تتجاوز 300 حرف';
  static const String alreadyRated = 'سبق أن قيّمت هذا العمل';
  static const String windowClosed = 'انتهت مهلة التقييم (14 يومًا)';
  static const String noConnection =
      'تعذر الاتصال بالخادم، يرجى التحقق من الاتصال والمحاولة مرة أخرى';
  static const String failed = 'تعذر إرسال التقييم، يرجى المحاولة مرة أخرى';
}

/// Ratings and averages.
///
/// A rating is written together with the new totals of the rated person
/// in ONE batch (`ratings/{id}` + `reputation/{uid}`), and the Firestore
/// rules check the arithmetic. It is a step on its own: if it fails,
/// the approval and the payment are not affected (call it AFTER them,
/// never inside their transaction).
class RatingService {
  RatingService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _db = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  /// The average of one person (Seeker or Provider). [ReputationModel.none]
  /// when nobody rated them yet.
  Future<ReputationModel> getReputation(String uid) async {
    try {
      final doc = await _db
          .collection(ReputationModel.collection)
          .doc(uid)
          .get();
      return ReputationModel.fromMap(doc.data());
    } on FirebaseException {
      return ReputationModel.none;
    }
  }

  /// Several averages at once (for a list of applicants). Missing ones
  /// come back as [ReputationModel.none].
  Future<Map<String, ReputationModel>> getReputations(
    Iterable<String> uids,
  ) async {
    final ids = uids.toSet().toList();
    final results = await Future.wait(ids.map(getReputation));
    return {for (var i = 0; i < ids.length; i++) ids[i]: results[i]};
  }

  /// The rating the signed-in user already wrote for this application
  /// (null if none yet). Used to show «تم التقييم» instead of the button.
  Future<RatingModel?> getMyRating(
    String applicationId, {
    required bool toSeeker,
  }) async {
    final id = RatingRules.ratingId(applicationId, toSeeker: toSeeker);
    try {
      final doc = await _db.collection(RatingModel.collection).doc(id).get();
      final data = doc.data();
      if (!doc.exists || data == null) return null;
      return RatingModel.fromMap(data, doc.id);
    } on FirebaseException {
      // A missing document is answered as «not allowed» by the rules.
      return null;
    }
  }

  /// Writes one rating and updates the totals.
  ///
  /// [toSeeker] true: the Provider rates the Seeker. false: the Seeker
  /// rates the Provider. [approvedAt] is only used to give a clear
  /// message when the 14 days have passed (the rules enforce it anyway).
  Future<void> submitRating({
    required String applicationId,
    required String opportunityId,
    required String ratedId,
    required bool toSeeker,
    required int stars,
    String note = '',
    DateTime? approvedAt,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const RatingException(RatingMessages.notSignedIn);
    if (stars < RatingRules.minStars || stars > RatingRules.maxStars) {
      throw const RatingException(RatingMessages.invalidStars);
    }
    final cleanNote = note.trim();
    if (cleanNote.length > RatingRules.maxNoteLength) {
      throw const RatingException(RatingMessages.noteTooLong);
    }
    if (approvedAt != null && !RatingRules.isOpen(approvedAt)) {
      throw const RatingException(RatingMessages.windowClosed);
    }

    final ratingId = RatingRules.ratingId(applicationId, toSeeker: toSeeker);
    if (await getMyRating(applicationId, toSeeker: toSeeker) != null) {
      throw const RatingException(RatingMessages.alreadyRated);
    }

    try {
      final batch = _db.batch();

      batch.set(_db.collection(RatingModel.collection).doc(ratingId), {
        'applicationId': applicationId,
        'opportunityId': opportunityId,
        'raterId': uid,
        'ratedId': ratedId,
        'stars': stars,
        'note': note,
        'note': cleanNote,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // increment: the rules see the final numbers, and this phone never
      // has to read someone else's totals first (same idea as the wallet).
      batch.set(_db.collection(ReputationModel.collection).doc(ratedId), {
        'ratingSum': FieldValue.increment(stars),
        'ratingCount': FieldValue.increment(1),
        'lastRatingId': ratingId,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // The Provider's stars for THIS job also go onto the Seeker's
      // portfolio item, if it already exists (same write as the rating).
      if (toSeeker) {
        final itemRef = _db.collection('portfolio').doc(applicationId);
        try {
          final item = await itemRef.get();
          if (item.exists && item.data()?['stars'] == null) {
            batch.update(itemRef, {'stars': stars});
          }
        } on FirebaseException {
          // No item (or not readable): the Seeker's phone copies the
          // stars when the item is created.
        }
      }

      await batch.commit().timeout(const Duration(seconds: 10));
    } on TimeoutException {
      throw const RatingException(RatingMessages.noConnection);
    } on FirebaseException catch (e) {
      throw RatingException(_messageFor(e));
    }
  }
  

  String _messageFor(FirebaseException e) {
    switch (e.code) {
      case 'unavailable':
      case 'deadline-exceeded':
        return RatingMessages.noConnection;
      case 'permission-denied':
      case 'already-exists':
        // Already rated, the 14 days passed, or the work is not approved.
        return RatingMessages.windowClosed;
      default:
        return RatingMessages.failed;
    }
  }
}