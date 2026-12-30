import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../features/admin/models/admin_provider_verification_model.dart';
import 'admin_service.dart';
import 'notification_service.dart';

/// The result of an approve/reject attempt that reached the server.
enum AdminVerificationOutcome {
  /// verificationStatus was changed from 'pending' to the decision.
  updated,

  /// The request was no longer pending (e.g. another Admin decided it
  /// first). Nothing was written.
  alreadyDecided,

  /// providers/{uid} no longer exists. Nothing was written.
  notFound,

  /// The Provider's identityType is not the one this action is for
  /// (e.g. a CR decision on an Expert). Nothing was written.
  typeMismatch,

  /// Approval was attempted but no document is stored. Nothing was
  /// written.
  missingDocument,
}

/// Firestore reads and writes for the Admin verification screens
/// (R87 - R95).
///
/// Kept separate from AdminService so the Sprint 1 Admin code stays
/// untouched; it reuses AdminService's result/exception types and its
/// Arabic error messages so every Admin screen behaves the same way.
///
/// The only field this service ever writes is providers/{uid}
/// .verificationStatus, and only from 'pending' to 'approved' or
/// 'rejected'.
class AdminVerificationService {
  /// Same hard limit AdminService uses for every request.
  static const Duration _timeout = Duration(seconds: 15);

  final CollectionReference<Map<String, dynamic>> _providers = FirebaseFirestore
      .instance
      .collection('providers');

  // ---------------------------------------------------------------
  // Reads
  // ---------------------------------------------------------------

  /// Every Company and Expert Provider (the two types that submit a
  /// verification document), sorted by name. The screens filter this
  /// list by Pending / Approved / Rejected locally, so switching
  /// filters needs no extra read.
  ///
  /// Normal Person Providers are excluded: they submit no document and
  /// are verified by phone OTP at registration.
  ///
  /// A single-field `whereIn` query, so no composite index is needed.
  Future<AdminReadResult<List<AdminProviderVerificationModel>>>
  getVerificationRequests() {
    return _guard(() async {
      final snapshot = await _providers
          .where(
            'identityType',
            whereIn: AdminProviderVerificationModel.reviewableTypes,
          )
          .get()
          .timeout(_timeout);

      final requests = snapshot.docs
          .map(
            (doc) => AdminProviderVerificationModel.fromMap(doc.id, doc.data()),
          )
          .toList();
      requests.sort((a, b) => a.sortKey.compareTo(b.sortKey));

      return AdminReadResult(
        requests,
        isFromCache: snapshot.metadata.isFromCache,
      );
    });
  }

  /// One Provider's request, read fresh so the Admin never decides on
  /// stale data. Returns null if providers/{uid} no longer exists.
  Future<AdminReadResult<AdminProviderVerificationModel?>>
  getVerificationRequest(String uid) {
    return _guard(() async {
      final doc = await _providers.doc(uid).get().timeout(_timeout);
      final data = doc.data();
      return AdminReadResult(
        data == null
            ? null
            : AdminProviderVerificationModel.fromMap(doc.id, data),
        isFromCache: doc.metadata.isFromCache,
      );
    });
  }

  // ---------------------------------------------------------------
  // Decisions
  // ---------------------------------------------------------------

  /// R90 -- approve a Company's request based on its CR.
  Future<AdminVerificationOutcome> approveCompany(String uid) => _decide(
    uid: uid,
    expectedType: AdminProviderVerificationModel.typeCompany,
    newStatus: AdminProviderVerificationModel.statusApproved,
  );

  /// R91 -- reject a Company's request based on its CR.
  Future<AdminVerificationOutcome> rejectCompany(String uid) => _decide(
    uid: uid,
    expectedType: AdminProviderVerificationModel.typeCompany,
    newStatus: AdminProviderVerificationModel.statusRejected,
  );

  /// R93 -- approve an Expert's request based on their credentials.
  Future<AdminVerificationOutcome> approveExpert(String uid) => _decide(
    uid: uid,
    expectedType: AdminProviderVerificationModel.typeExpert,
    newStatus: AdminProviderVerificationModel.statusApproved,
  );

  /// R94 -- reject an Expert's request based on their credentials.
  Future<AdminVerificationOutcome> rejectExpert(String uid) => _decide(
    uid: uid,
    expectedType: AdminProviderVerificationModel.typeExpert,
    newStatus: AdminProviderVerificationModel.statusRejected,
  );

  /// Changes verificationStatus from 'pending' to [newStatus] inside a
  /// transaction, so the check and the write happen together on the
  /// server:
  ///   - nothing is written unless the request is STILL pending (two
  ///     Admins can't both decide it, and a decided request can't be
  ///     flipped);
  ///   - nothing is written if the account type changed or doesn't
  ///     match the action, or (for approval) no document is stored;
  ///   - only the verificationStatus field is updated -- update(), not
  ///     set(), so every other field stays exactly as it was.
  ///
  /// Transactions need the server, so offline this fails with an error
  /// instead of being queued and applied later.
  Future<AdminVerificationOutcome> _decide({
    required String uid,
    required String expectedType,
    required String newStatus,
  }) {
    return _guard(
      () => FirebaseFirestore.instance.runTransaction<AdminVerificationOutcome>(
        (transaction) async {
          final ref = _providers.doc(uid);
          final snapshot = await transaction.get(ref);
          final data = snapshot.data();
          if (data == null) return AdminVerificationOutcome.notFound;

          final current = AdminProviderVerificationModel.fromMap(uid, data);

          if (current.identityType != expectedType) {
            return AdminVerificationOutcome.typeMismatch;
          }
          // Uses the stored value, not the 'approved' fallback: only an
          // explicit 'pending' may be decided.
          if (current.storedVerificationStatus !=
              AdminProviderVerificationModel.statusPending) {
            return AdminVerificationOutcome.alreadyDecided;
          }
          if (newStatus == AdminProviderVerificationModel.statusApproved &&
              !current.hasDocument) {
            return AdminVerificationOutcome.missingDocument;
          }

          transaction.update(ref, {'verificationStatus': newStatus});

          // Tell the Provider, in the same transaction: the decision and
          // its notification are saved together or not at all.
          transaction.set(
            NotificationService().newRef(),
            NotificationService.verificationDecision(
              providerId: uid,
              approved:
                  newStatus == AdminProviderVerificationModel.statusApproved,
            ),
          );
          return AdminVerificationOutcome.updated;
        },
        timeout: _timeout,
      ),
      isWrite: true,
    );
  }

  // ---------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------

  /// Runs [action] and converts any failure into an AdminDataException
  /// with a clear Arabic message (same messages as AdminService).
  Future<T> _guard<T>(
    Future<T> Function() action, {
    bool isWrite = false,
  }) async {
    try {
      return await action();
    } on AdminDataException {
      rethrow;
    } on FirebaseException catch (e) {
      if (isWrite && e.code == 'permission-denied') {
        throw const AdminDataException('ليس لديك صلاحية لتنفيذ هذا الإجراء');
      }
      throw AdminDataException(AdminService.messageForError(e.code));
    } on TimeoutException {
      throw const AdminDataException(
        'استغرق التحميل وقتًا طويلًا، تحققي من اتصالك بالإنترنت وحاولي مرة أخرى',
      );
    } catch (_) {
      throw const AdminDataException('حدث خطأ غير متوقع، حاولي مرة أخرى');
    }
  }
}
