import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../features/provider/models/provider_opportunity_model.dart';

class OpportunityService {
  final CollectionReference _opportunities = FirebaseFirestore.instance
      .collection('opportunities');

  Future<void> publishOpportunity(ProviderOpportunityModel opportunity) async {
    await _opportunities.add(opportunity.toMap());
  }

  Future<List<ProviderOpportunityModel>> getProviderOpportunities(
    String providerId,
  ) async {
    final snapshot = await _opportunities
        .where('providerId', isEqualTo: providerId)
        .get();

    final opportunities = snapshot.docs.map((doc) {
      return ProviderOpportunityModel.fromMap(
        doc.data() as Map<String, dynamic>,
        doc.id,
      );
    }).toList();

    opportunities.sort((a, b) => b.postingDate.compareTo(a.postingDate));

    return opportunities;
  }
  /// Deletes an opportunity that has no accepted Seeker, and closes its
  /// pending applications in the same batch. Throws an Exception with an
  /// Arabic message when it can't be deleted.
  Future<void> deleteOpportunity(String opportunityId) async {
    final firestore = FirebaseFirestore.instance;
    final ref = _opportunities.doc(opportunityId);

    final snapshot = await ref.get(const GetOptions(source: Source.server));
    final data = snapshot.data() as Map<String, dynamic>?;

    if (data == null) {
      throw Exception('الفرصة غير موجودة.');
    }

    if (data['acceptedSeekerId'] != null || data['status'] != 'published') {
      throw Exception('لا يمكن حذف فرصة تم قبول باحث فيها.');
    }

    final pending = await firestore
        .collection('applications')
        .where('opportunityId', isEqualTo: opportunityId)
        .where('status', isEqualTo: 'pending')
        .get(const GetOptions(source: Source.server));

    final batch = firestore.batch();

    for (final doc in pending.docs) {
      batch.update(doc.reference, {
        'status': 'closed',
        'decidedAt': FieldValue.serverTimestamp(),
      });
    }

    batch.delete(ref);

    await batch.commit();
  }
  /// Opportunities a Seeker can browse: published, not yet taken, and
  /// whose deadline hasn't passed. Newest first.
  ///
  /// The query filters on a single field (status), so it needs no
  /// composite index; the rest is filtered here. The Firestore rule for
  /// `opportunities` must allow reading documents where
  /// status == 'published', otherwise this fails with permission-denied.
  Future<List<ProviderOpportunityModel>> getPublishedOpportunities() async {
    final snapshot = await _opportunities
        .where('status', isEqualTo: 'published')
        .get();

    final now = DateTime.now();

    final opportunities = snapshot.docs
        .map((doc) {
          return ProviderOpportunityModel.fromMap(
            doc.data() as Map<String, dynamic>,
            doc.id,
          );
        })
        .where((o) => o.acceptedSeekerId == null && o.deadline.isAfter(now))
        .toList();

    opportunities.sort((a, b) => b.postingDate.compareTo(a.postingDate));

    return opportunities;
  }

  /// Returns null if the opportunity is missing or can't be read.
  Future<ProviderOpportunityModel?> getOpportunityById(String id) async {
    try {
      final doc = await _opportunities.doc(id).get();

      if (!doc.exists) return null;

      return ProviderOpportunityModel.fromMap(
        doc.data() as Map<String, dynamic>,
        doc.id,
      );
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> getProviderPublicProfile(
    String providerId,
  ) async {
    final doc = await FirebaseFirestore.instance
        .collection('provider_public_profiles')
        .doc(providerId)
        .get();

    if (!doc.exists) {
      return null;
    }

    return doc.data();
  }
}
