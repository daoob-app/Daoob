import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../features/provider/models/provider_opportunity_model.dart';
import '../features/seeker/models/seeker_application_model.dart';
import '../features/work/work_rules.dart';

/// Why an account can't be used, shown on the suspension screen.
class SuspensionInfo {
  const SuspensionInfo({
    required this.reason,
    required this.isFailureBased,
    this.failures = 0,
  });

  final String reason;

  /// Suspended because of [WorkRules.failuresToSuspend] missed deadlines
  /// (an Admin can forgive one if the excuse is proven).
  final bool isFailureBased;
  final int failures;
}

/// Work accepted before the suspension that is not finished yet. A
/// suspended account may still complete it (deliver / review the
/// delivery), but can't start anything new.
class OngoingCommitment {
  const OngoingCommitment({
    required this.application,
    required this.opportunity,
  });

  final SeekerApplicationModel application;
  final ProviderOpportunityModel? opportunity;

  String get title {
    final value = opportunity?.title.trim() ?? '';
    return value.isNotEmpty ? value : 'فرصة';
  }

  /// The work stage right now (see WorkClock).
  String get stage =>
      application.stageAt(opportunityDeadline: opportunity?.deadline);
}

/// Decides at sign-in (and when the Seeker's home opens) whether the
/// account is suspended:
///   - an Admin suspended it (`users/{uid}.accountStatus == 'suspended'`);
///   - a Seeker reached [WorkRules.failuresToSuspend] missed deadlines.
///     The count is worked out from the applications themselves (no
///     counter that could drift): failed ones, plus accepted ones whose
///     deadline already passed with nothing delivered, minus those an
///     Admin forgave (`excused`). It never resets, e.g. by withdrawing.
class SuspensionService {
  SuspensionService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static const Duration _timeout = Duration(seconds: 15);

  static const String failureReason = 'تكرار عدم التسليم في الموعد';

  /// Null when the account can be used. By default never blocks on an
  /// error (the rules still protect every action). With [failOpen] false
  /// a read error is thrown instead, so a caller that would LIFT the
  /// restriction (the suspended screen's refresh) never lets someone in
  /// just because the network failed.
  Future<SuspensionInfo?> check({
    required String role,
    bool failOpen = true,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return null;
    try {
      final user = await _firestore
          .collection('users')
          .doc(uid)
          .get()
          .timeout(_timeout);
      final data = user.data() ?? const {};
      if (data['accountStatus'] == 'suspended') {
        final reason = data['suspensionReason'];
        return SuspensionInfo(
          reason: reason is String && reason.trim().isNotEmpty
              ? reason.trim()
              : 'أوقف فريق دؤوب الحساب',
          isFailureBased: false,
        );
      }

      if (role != 'seeker') return null;

      final failures = await countFailures(uid);
      if (failures >= WorkRules.failuresToSuspend) {
        return SuspensionInfo(
          reason: failureReason,
          isFailureBased: true,
          failures: failures,
        );
      }
      return null;
    } catch (_) {
      if (!failOpen) rethrow;
      return null;
    }
  }

  // ---------------------------------------------------------------
  // Suspended account
  // ---------------------------------------------------------------

  /// The signed-in account's accepted work that is still running, so a
  /// suspended user can finish what they committed to before the
  /// suspension -- and nothing else.
  ///
  ///   seeker   -> their accepted applications;
  ///   provider -> the accepted application of each of their
  ///               opportunities.
  ///
  /// Only stages where something is still owed are listed (working,
  /// submitted, revision -- also while a dispute is open). Approved and
  /// failed work is over. Reads only; never throws (an empty list on
  /// error -- the suspension screen still works without it).
  Future<List<OngoingCommitment>> ongoingCommitments({
    required String role,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return const [];
    try {
      final list = role == 'provider'
          ? await _providerCommitments(uid)
          : role == 'seeker'
          ? await _seekerCommitments(uid)
          : const <OngoingCommitment>[];
      return list
          .where(
            (c) =>
                c.application.isAccepted &&
                c.stage.isNotEmpty &&
                !WorkStage.isFinal(c.stage),
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<OngoingCommitment>> _seekerCommitments(String uid) async {
    final snapshot = await _firestore
        .collection('applications')
        .where('seekerId', isEqualTo: uid)
        .get()
        .timeout(_timeout);
    final accepted = snapshot.docs
        .map((doc) => SeekerApplicationModel.fromMap(doc.data(), doc.id))
        .where((a) => a.isAccepted)
        .toList();
    return Future.wait(
      accepted.map(
        (application) async => OngoingCommitment(
          application: application,
          opportunity: await _readOpportunity(application.opportunityId),
        ),
      ),
    );
  }

  Future<List<OngoingCommitment>> _providerCommitments(String uid) async {
    final snapshot = await _firestore
        .collection('opportunities')
        .where('providerId', isEqualTo: uid)
        .get()
        .timeout(_timeout);
    final filled = snapshot.docs
        .map((doc) => ProviderOpportunityModel.fromMap(doc.data(), doc.id))
        .where((o) => o.acceptedApplicationId != null)
        .toList();
    final results = await Future.wait(
      filled.map((opportunity) async {
        final doc = await _firestore
            .collection('applications')
            .doc(opportunity.acceptedApplicationId)
            .get()
            .timeout(_timeout);
        final data = doc.data();
        if (data == null) return null;
        return OngoingCommitment(
          application: SeekerApplicationModel.fromMap(data, doc.id),
          opportunity: opportunity,
        );
      }),
    );
    return results.whereType<OngoingCommitment>().toList();
  }

  Future<ProviderOpportunityModel?> _readOpportunity(String id) async {
    if (id.isEmpty) return null;
    try {
      final doc = await _firestore
          .collection('opportunities')
          .doc(id)
          .get()
          .timeout(_timeout);
      final data = doc.data();
      return data == null ? null : ProviderOpportunityModel.fromMap(data, id);
    } catch (_) {
      return null;
    }
  }

  /// Missed deadlines of [seekerId] that count against them.
  Future<int> countFailures(String seekerId) async {
    final snapshot = await _firestore
        .collection('applications')
        .where('seekerId', isEqualTo: seekerId)
        .get()
        .timeout(_timeout);

    var count = 0;
    for (final doc in snapshot.docs) {
      final application = SeekerApplicationModel.fromMap(doc.data(), doc.id);
      if (!application.isAccepted || application.excused) continue;
      if (application.storedStage == WorkStage.failed) {
        count++;
        continue;
      }
      // Failed by the clock but not written yet: read the deadline.
      if (!WorkStage.canSubmit(application.storedStage)) continue;
      // A dispute is open: the deadline is paused, nothing is missed.
      if (application.isDisputeOpen) continue;
      var due = application.dueAt;
      if (due == null) {
        final opportunity = await _firestore
            .collection('opportunities')
            .doc(application.opportunityId)
            .get()
            .timeout(_timeout);
        final deadline = opportunity.data()?['deadline'];
        due = deadline is Timestamp ? deadline.toDate() : null;
      }
      if (due != null && DateTime.now().isAfter(due)) count++;
    }
    return count;
  }

  // ---------------------------------------------------------------
  // Admin
  // ---------------------------------------------------------------

  /// The missed deadlines of [seekerId] that still count, newest first
  /// (for the Admin's user details).
  Future<List<SeekerApplicationModel>> countedFailures(String seekerId) async {
    final snapshot = await _firestore
        .collection('applications')
        .where('seekerId', isEqualTo: seekerId)
        .get()
        .timeout(_timeout);
    final list = snapshot.docs
        .map((doc) => SeekerApplicationModel.fromMap(doc.data(), doc.id))
        .where(
          (a) =>
              a.isAccepted &&
              !a.excused &&
              a.storedStage == WorkStage.failed,
        )
        .toList();
    list.sort((a, b) {
      final aTime = a.failedAt ?? DateTime(2000);
      final bTime = b.failedAt ?? DateTime(2000);
      return bTime.compareTo(aTime);
    });
    return list;
  }

  /// The excuse was proven: this failure no longer counts. Below
  /// [WorkRules.failuresToSuspend] the Seeker can sign in again.
  Future<void> excuseFailure(String applicationId) {
    return _firestore
        .collection('applications')
        .doc(applicationId)
        .update({'excused': true})
        .timeout(_timeout);
  }
}
