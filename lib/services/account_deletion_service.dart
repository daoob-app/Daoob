import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../features/payments/wallet_model.dart';
import '../features/seeker/models/seeker_application_model.dart';
import '../features/work/work_rules.dart';
import 'auth_service.dart';
import 'phone_index_service.dart';
import 'cr_index_service.dart';

/// The reason for preventing the seeker from deleting his account. null = There is nothing preventing it.
class DeletionBlock {
  const DeletionBlock({required this.title, required this.message});

  final String title;
  final String message;
}


/// Deletes a signed-in user's account -- shared by both Seeker and
/// Provider delete-account flows, so the steps (and their order) live
/// in exactly one place instead of being copied per role.
///
/// Order matters: the Firestore documents are removed WHILE still
/// authenticated (security rules key off request.auth.uid matching
/// the signed-in user), and the Firebase Auth user is deleted last,
/// since that also signs the user out.
class AccountDeletionService {
  final AuthService _authService = AuthService();
  static const String _blockedTitle = 'لا يمكن حذف الحساب حاليًا';

  /// The same sentence for every commitment, as agreed for the app.
  static const String _commitmentMessage =
      'لا يمكن حذف الحساب أثناء وجود عمل قيد التنفيذ. أكمل التزاماتك أو '
      'اسحب رصيدك أولًا.';

  /// Why a Seeker can't delete their account now, or null:
  ///   - money in the wallet, or a transfer still being reviewed;
  ///   - accepted work not finished (being done, delivered and waiting
  ///     for review, or being revised) -- deleting would leave the
  ///     Provider with no work and nobody to talk to;
  ///   - an application still under review.
  /// Rejected, closed, approved and failed applications don't block.
  Future<DeletionBlock?> seekerDeletionBlock() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    final firestore = FirebaseFirestore.instance;

    final walletSnapshot = await firestore
        .collection('wallets')
        .doc(user.uid)
        .get(const GetOptions(source: Source.server));
    final wallet = WalletModel.fromMap(
      walletSnapshot.data() ?? const {},
      user.uid,
    );
    if (wallet.balance > 0) {
      return const DeletionBlock(
        title: _blockedTitle,
        message:
            'في محفظتك رصيد لم يُحوَّل بعد. اطلب تحويله إلى حسابك البنكي من '
            '«المحفظة» أولًا، ثم احذف حسابك.',
      );
    }

    final snapshot = await firestore
        .collection('applications')
        .where('seekerId', isEqualTo: user.uid)
        .get(const GetOptions(source: Source.server));

    var hasPending = false;
    var hasOngoing = false;

    for (final doc in snapshot.docs) {
      final application = SeekerApplicationModel.fromMap(doc.data(), doc.id);
      if (application.status == 'pending') {
        if (!hasPending &&
            await _opportunityStillOpen(firestore, application.opportunityId)) {
          hasPending = true;
        }
      } else if (application.isAccepted &&
          !WorkStage.isFinal(application.storedStage)) {
        hasOngoing = true;
      }
    }

    if (hasOngoing) {
      return const DeletionBlock(
        title: _blockedTitle,
        message: _commitmentMessage,
      );
    }
    if (hasPending) {
      return const DeletionBlock(
        title: _blockedTitle,
        message:
            'لديك طلب تقديم قيد المراجعة. يمكنك حذف حسابك بعد اتخاذ قرار نهائي بشأن الطلب أو إلغائه من «طلباتي»',
      );
    }
    return null;
  }

  /// An application under review only blocks while its opportunity is
  /// still open (published and before its deadline).
  Future<bool> _opportunityStillOpen(
    FirebaseFirestore firestore,
    String opportunityId,
  ) async {
    if (opportunityId.isEmpty) return false;
    try {
      final snapshot = await firestore
          .collection('opportunities')
          .doc(opportunityId)
          .get(const GetOptions(source: Source.server));
      final data = snapshot.data();
      if (data == null || data['status'] != 'published') return false;
      final deadline = data['deadline'];
      return deadline is! Timestamp || deadline.toDate().isAfter(DateTime.now());
    } on FirebaseException {
      // Can't tell: keep blocking, as before.
      return true;
    }
  }

  /// Why a Provider can't delete their account now, or null:
  ///   - an opportunity still published (open for applications, the
  ///     deadline not passed yet);
  ///   - an opportunity with an accepted Seeker still being worked on;
  ///   - money they paid still held by Daoob.
  Future<DeletionBlock?> providerDeletionBlock() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    final firestore = FirebaseFirestore.instance;

    final opportunities = await firestore
        .collection('opportunities')
        .where('providerId', isEqualTo: user.uid)
        .get(const GetOptions(source: Source.server));
    final now = DateTime.now();
    final inProgress = opportunities.docs.any(
      (doc) => doc.data()['status'] == 'inProgress',
    );
    // Published and still open. One whose deadline passed with nobody
    // accepted shows «انتهت دون قبول» and does not block.
    final published = opportunities.docs.any((doc) {
      final data = doc.data();
      if (data['status'] != 'published') return false;
      final deadline = data['deadline'];
      return deadline is! Timestamp || deadline.toDate().isAfter(now);
    });

    final payments = await firestore
        .collection('payments')
        .where('payerId', isEqualTo: user.uid)
        .get(const GetOptions(source: Source.server));
    final held = payments.docs.any((doc) => doc.data()['status'] == 'paid');

    if (published || inProgress || held) {
      return const DeletionBlock(
        title: _blockedTitle,
        message:
            'لا يمكن حذف الحساب أثناء وجود فرصة منشورة أو قيد التنفيذ. '
            'انتظر انتهاء فرصك أولًا، ثم احذف حسابك.',
      );
    }
    return null;
  }

  /// [roleCollection] is 'seekers' or 'providers' -- the role-specific
  /// Firestore collection this account's document lives in. Returns
  /// null on success, or an Arabic error message on failure.
  Future<String?> deleteAccount({
    required String currentPassword,
    required String roleCollection,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) {
      return 'حدث خطأ، الرجاء تسجيل الدخول مرة أخرى';
    }

    final uid = user.uid;
    final email = user.email!.trim().toLowerCase();

    try {
      await _authService.reauthenticate(currentPassword);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        return 'كلمة المرور غير صحيحة';
      }
      return AuthService.messageForError(e);
    }

    // Check again immediately before deleting
    try {
      final block = roleCollection == 'seekers'
          ? await seekerDeletionBlock()
          : await providerDeletionBlock();
      if (block != null) return block.message;
    } catch (_) {
      return 'تعذر التحقق من التزاماتك، حاول مرة أخرى';
    }


    try {
      final firestore = FirebaseFirestore.instance;

      // The phone index entry is freed too, so the number can be used
      // for a new account -- but only if it is this account's entry.
      final userDoc = await firestore.collection('users').doc(uid).get();
      final phone = (userDoc.data()?['phone'] as String?)?.trim() ?? '';
      final phoneRef = PhoneIndexService().ref(phone);
      final ownsPhone = phone.isNotEmpty &&
          ((await phoneRef.get()).data()?['uid'] == uid);

      final providerDoc = roleCollection == 'providers'
          ? await firestore.collection('providers').doc(uid).get()
          : null;
      final providerData = providerDoc?.data();
      final crNumber = providerData?['identityType'] == 'company'
          ? (providerData?['commercialRegistrationNumber'] as String? ?? '')
          : '';
      final crRef = crNumber.isEmpty ? null : CrIndexService().ref(crNumber);
      final ownsCr = crRef != null &&
          ((await crRef.get()).data()?['uid'] == uid);

      final batch = firestore.batch();
      if (ownsCr) batch.delete(crRef);
      if (ownsPhone) batch.delete(phoneRef);
      batch.delete(firestore.collection(roleCollection).doc(uid));
      batch.delete(firestore.collection('users').doc(uid));
      batch.delete(firestore.collection('emailIndex').doc(email));
      // All three succeed together or none do -- no more half-deleted
      // accounts if one of them is rejected by a security rule.
      await batch.commit();

      await user.delete();
      return null;
    } on FirebaseAuthException catch (e) {
      return AuthService.messageForError(e);
    } catch (_) {
      return 'تعذر حذف الحساب، حاول مرة أخرى';
    }
  }
}