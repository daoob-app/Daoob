import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../features/portfolio/portfolio_item_model.dart';

/// Thrown with a ready-to-show Arabic message.
class PortfolioException implements Exception {
  const PortfolioException(this.message);

  final String message;

  @override
  String toString() => message;
}

class PortfolioMessages {
  PortfolioMessages._();

  static const String notSignedIn = 'انتهت الجلسة، يرجى تسجيل الدخول مرة أخرى';
  static const String notAllowed = 'لم يسمح مقدم الفرصة بعرض هذا العمل';
  static const String noImages = 'لا توجد صور في العمل المعتمد لإضافتها';
  static const String revoked = 'سحب مقدم الفرصة إذن العرض';
  static const String notFound = 'لم يتم العثور على العمل';
  static const String noConnection =
      'تعذر الاتصال بالخادم، يرجى التحقق من الاتصال والمحاولة مرة أخرى';
  static const String failed = 'تعذر تنفيذ الطلب، يرجى المحاولة مرة أخرى';
}

/// The Seekers' portfolios.
///
/// An item exists only for an approved job where the Provider allowed it
/// on the opportunity, and only if the final approved version has at
/// least one image. It starts hidden; the Seeker's eye icon shows it.
class PortfolioService {
  PortfolioService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _db = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _items =>
      _db.collection(PortfolioItem.collection);

  /// Can this approved work be offered for the portfolio at all?
  /// (The Provider allowed it, did not withdraw it, and there is an image.)
  Future<bool> canOffer(String applicationId) async {
    try {
      final app = (await _db.collection('applications').doc(applicationId).get())
          .data();
      if (app == null || app['workApproved'] != true) return false;
      if (app['portfolioRevoked'] == true) return false;
      final opp = (await _db
              .collection('opportunities')
              .doc(app['opportunityId'] as String)
              .get())
          .data();
      if (opp == null || opp['allowPortfolio'] != true) return false;
      final version = app['version'];
      final sub = (await _db
              .collection('applications')
              .doc(applicationId)
              .collection('submissions')
              .doc('${version is num ? version.toInt() : 1}')
              .get())
          .data();
      final previews = sub?['previews'];
      return previews is List && previews.isNotEmpty;
    } on FirebaseException {
      return false;
    }
  }

  /// Does the Seeker already have this item?
  Future<bool> exists(String applicationId) async {
    try {
      return (await _items.doc(applicationId).get()).exists;
    } on FirebaseException {
      return false;
    }
  }

  /// The Seeker chose «نعم، أضفه إلى معرضي»: creates the item (hidden).
  Future<void> addApprovedWork(String applicationId) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const PortfolioException(PortfolioMessages.notSignedIn);

    try {
      final app = (await _db.collection('applications').doc(applicationId).get())
          .data();
      if (app == null) {
        throw const PortfolioException(PortfolioMessages.notFound);
      }
      if (app['portfolioRevoked'] == true) {
        throw const PortfolioException(PortfolioMessages.revoked);
      }
      final opportunityId = app['opportunityId'] as String;
      final opp =
          (await _db.collection('opportunities').doc(opportunityId).get())
              .data();
      if (opp == null || opp['allowPortfolio'] != true) {
        throw const PortfolioException(PortfolioMessages.notAllowed);
      }

      final version = app['version'];
      final sub = (await _db
              .collection('applications')
              .doc(applicationId)
              .collection('submissions')
              .doc('${version is num ? version.toInt() : 1}')
              .get())
          .data();
      final previews = sub?['previews'];
      if (previews is! List || previews.isEmpty) {
        throw const PortfolioException(PortfolioMessages.noImages);
      }

      // Shown instead of the Provider's name.
      var providerType = 'normalPerson';
      try {
        final profile = (await _db
                .collection('provider_public_profiles')
                .doc(opp['providerId'] as String)
                .get())
            .data();
        final type = profile?['identityType'];
        if (type == 'company' || type == 'expert' || type == 'normalPerson') {
          providerType = type as String;
        }
      } on FirebaseException {
        // keep the neutral value
      }

      // The stars the Provider already gave for this job, if any.
      int? stars;
      String? note;
      try {
        final rating = (await _db
                .collection('ratings')
                .doc('${applicationId}_toSeeker')
                .get())
            .data();
        if (rating != null && rating['stars'] is num) {
          stars = (rating['stars'] as num).toInt();
          note = (rating['note'] as String?) ?? '';
        }
      } on FirebaseException {
        // none yet (a missing document is answered as «not allowed»)
      }

      await _items.doc(applicationId).set({
        'seekerId': uid,
        'applicationId': applicationId,
        'opportunityId': opportunityId,
        'title': opp['title'],
        'skills': List<String>.from(opp['requiredSkills'] ?? const []),
        'previews': previews,
        'completedAt': app['approvedAt'],
        'stars': stars,
        'note': note,
        'providerType': providerType,
        'visible': false,
        'revoked': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on PortfolioException {
      rethrow;
    } on FirebaseException catch (e) {
      throw PortfolioException(_messageFor(e));
    }
  }
  
    /// Works added before the Provider rated have no review yet: copies it
  /// from the rating (the Seeker may read it) when the page opens.
  Future<void> syncReviews() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    try {
      final snap = await _items.where('seekerId', isEqualTo: uid).get();
      for (final doc in snap.docs) {
        final data = doc.data();
        if (data['note'] != null || data['revoked'] == true) continue;
        try {
          final rating = (await _db
                  .collection('ratings')
                  .doc('${doc.id}_toSeeker')
                  .get())
              .data();
          if (rating == null || rating['stars'] is! num) continue;
          await doc.reference.update({
            'stars': (rating['stars'] as num).toInt(),
            'note': (rating['note'] as String?) ?? '',
          });
        } on FirebaseException {
          // The Provider has not rated yet.
        }
      }
    } on FirebaseException {
      // Try again next time the page opens.
    }
  }
  /// The Seeker's eye icon. Not allowed once the Provider withdrew.
  Future<void> setVisible(String applicationId, bool visible) async {
    try {
      await _items.doc(applicationId).update({'visible': visible});
    } on FirebaseException catch (e) {
      throw PortfolioException(_messageFor(e));
    }
  }

  /// The Seeker's own portfolio (everything, hidden ones too), newest
  /// first.
  Stream<List<PortfolioItem>> watchMine() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return const Stream.empty();
    return _items.where('seekerId', isEqualTo: uid).snapshots().map(
      (snap) => _sorted([
        for (final doc in snap.docs) PortfolioItem.fromMap(doc.data(), doc.id),
      ]),
    );
  }

  /// What others see on a Seeker's profile: visible and not withdrawn.
  Future<List<PortfolioItem>> listPublicOf(String seekerId) async {
    try {
      final snap = await _items
          .where('seekerId', isEqualTo: seekerId)
          .where('visible', isEqualTo: true)
          .where('revoked', isEqualTo: false)
          .get();
      return _sorted([
        for (final doc in snap.docs) PortfolioItem.fromMap(doc.data(), doc.id),
      ]);
    } on FirebaseException {
      return const [];
    }
  }

  /// The Provider withdraws the permission (only from on to off): marks
  /// the application, and locks the item if the Seeker already added it.
  Future<void> revokePermission(String applicationId) async {
    try {
      final batch = _db.batch();
      batch.update(_db.collection('applications').doc(applicationId), {
        'portfolioRevoked': true,
        'portfolioRevokedAt': FieldValue.serverTimestamp(),
      });

      final itemRef = _items.doc(applicationId);
      final item = await itemRef.get();
      if (item.exists && item.data()?['revoked'] != true) {
        batch.update(itemRef, {'revoked': true, 'visible': false});
      }
      await batch.commit();
    } on FirebaseException catch (e) {
      throw PortfolioException(_messageFor(e));
    }
  }

  List<PortfolioItem> _sorted(List<PortfolioItem> items) {
    items.sort((a, b) {
      final x = a.completedAt, y = b.completedAt;
      if (x == null && y == null) return 0;
      if (x == null) return 1;
      if (y == null) return -1;
      return y.compareTo(x);
    });
    return items;
  }

  String _messageFor(FirebaseException e) {
    switch (e.code) {
      case 'unavailable':
      case 'deadline-exceeded':
        return PortfolioMessages.noConnection;
      case 'permission-denied':
        return PortfolioMessages.revoked;
      default:
        return PortfolioMessages.failed;
    }
  }
}