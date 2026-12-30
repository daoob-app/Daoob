import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../features/seeker/models/seeker_application_model.dart';
import 'notification_service.dart';
class ApplicationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<void> applyForOpportunity({
    required String opportunityId,
    required bool serviceAgreementAccepted,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('.يجب تسجيل الدخول للتقديم على الفرصة');
    }

    if (!serviceAgreementAccepted) {
      throw Exception('.يجب الموافقة على اتفاقية الخدمة للمتابعة');
    }

    final opportunityRef = _firestore
        .collection('opportunities')
        .doc(opportunityId);

    final applicationId = '${opportunityId}_${user.uid}';

    final applicationRef = _firestore
        .collection('applications')
        .doc(applicationId);

    await _firestore.runTransaction((transaction) async {
      final opportunitySnapshot = await transaction.get(opportunityRef);

      final applicationSnapshot = await transaction.get(applicationRef);

      if (!opportunitySnapshot.exists) {
        throw Exception('.الفرصة غير موجودة');
      }

      final opportunity = opportunitySnapshot.data()!;

      if (opportunity['status'] != 'published') {
        throw Exception('.هذه الفرصة غير متاحة للتقديم');
      }

      final deadline = opportunity['deadline'];

      if (deadline is! Timestamp ||
          !deadline.toDate().isAfter(DateTime.now())) {
        throw Exception('.انتهت مدة التقديم على هذه الفرصة');
      }

      if (opportunity['acceptedSeekerId'] != null) {
        throw Exception('.تم قبول متقدم آخر لهذه الفرصة');
      }

      if (opportunity['providerId'] == user.uid) {
        throw Exception('.لا يمكنك التقديم على فرصتك الخاصة');
      }

      if (applicationSnapshot.exists) {
        throw Exception('.لقد تقدمت لهذه الفرصة مسبقًا');
      }

      final application = SeekerApplicationModel(
        id: applicationId,
        opportunityId: opportunityId,
        seekerId: user.uid,
        status: 'pending',
        appliedAt: DateTime.now(),      
                  serviceAgreementAccepted: true,
      );

      transaction.set(applicationRef, application.toMap());
            final title = (opportunity['title'] as String?)?.trim() ?? '';
      transaction.set(
        _firestore.collection(NotificationService.collection).doc(),
        NotificationService.workEvent(
          userId: opportunity['providerId'] as String,
          applicationId: applicationId,
          type: NotificationService.typeNewApplication,
          title: 'طلب تقديم جديد',
          body: 'تقدّم باحث على فرصتك «$title».',
        ),
      );
    });
  }

  Future<List<SeekerApplicationModel>> getSeekerApplications() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('يجب تسجيل الدخول لعرض طلباتك.');
    }

    final snapshot = await _firestore
        .collection('applications')
        .where('seekerId', isEqualTo: user.uid)
        .get(const GetOptions(source: Source.server));
    final applications = snapshot.docs.map((doc) {
      return SeekerApplicationModel.fromMap(doc.data(), doc.id);
    }).toList();

    applications.sort((a, b) => b.appliedAt.compareTo(a.appliedAt));

    return applications;
  }

  Future<bool> hasAppliedToOpportunity(String opportunityId) async {
    final user = _auth.currentUser;

    if (user == null) {
      return false;
    }

    final applicationId = '${opportunityId}_${user.uid}';

    final doc = await _firestore
        .collection('applications')
        .doc(applicationId)
        .get();

    return doc.exists;
  }

  Future<void> cancelApplication(String applicationId) async {
    final applicationRef = _firestore
        .collection('applications')
        .doc(applicationId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(applicationRef);

      if (!snapshot.exists) {
        throw Exception('الطلب غير موجود.');
      }

      if (snapshot.data()!['status'] != 'pending') {
        throw Exception('لا يمكن إلغاء الطلب بعد مراجعته.');
      }

      transaction.delete(applicationRef);
    });
  }

  // Delivering the work (versions, previews, locked originals) lives in
  // WorkService.submitWork.
}
