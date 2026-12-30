import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/validators/field_validators.dart';
import '../features/admin/models/admin_dispute_model.dart';
import '../features/admin/models/admin_user_model.dart';
import '../features/chat/models/chat_model.dart';
import '../features/payments/payment_helpers.dart';
import '../features/payments/payment_model.dart';
import '../features/provider/models/provider_opportunity_model.dart';
import '../features/seeker/models/seeker_application_model.dart';
import '../features/work/work_rules.dart';
import '../features/work/work_submission_model.dart';
import 'admin_service.dart';
import 'notification_service.dart';
import 'payment_service.dart';

/// The result of an Admin decision that reached the server.
enum AdminDisputeOutcome {
  /// The dispute was decided and everything that follows was saved.
  updated,

  /// The dispute was no longer open (another Admin decided it first).
  /// Nothing was written.
  alreadyDecided,

  /// The application no longer exists. Nothing was written.
  notFound,

  /// The opportunity was deleted. Nothing was written.
  opportunityGone,

  /// The work can't be approved because the opportunity's amount is not
  /// held any more (refunded, or never paid). Nothing was written.
  paymentNotHeld,
}

/// Every sentence the Admin dispute screens can show, in one place.
class AdminDisputeMessages {
  AdminDisputeMessages._();

  static const String decisionNoteRequired =
      'اكتب سبب القرار ليصل للطرفين';
  static const String decisionNoteSpacesOnly =
      'سبب القرار لا يمكن أن يحتوي على مسافات فقط';
  static const String decisionNoteTooShort =
      'اكتب السبب بوضوح (${WorkRules.minDisputeNoteLength} أحرف على الأقل)';
  static const String decisionNoteTooLong =
      'السبب طويل، الحد الأقصى ${WorkRules.maxDisputeNoteLength} حرف';

  static String? forOutcome(AdminDisputeOutcome outcome) {
    switch (outcome) {
      case AdminDisputeOutcome.updated:
        return null;
      case AdminDisputeOutcome.alreadyDecided:
        return 'تم البت في هذا الاعتراض مسبقًا، ولم يتم تغيير شيء.';
      case AdminDisputeOutcome.notFound:
        return 'لم يعد هذا الطلب موجودًا.';
      case AdminDisputeOutcome.opportunityGone:
        return 'حُذفت الفرصة، لذلك لم يتم حفظ القرار.';
      case AdminDisputeOutcome.paymentNotHeld:
        return 'لا يمكن قبول الاعتراض لأن قيمة الفرصة لم تعد محجوزة.';
    }
  }
}

/// Firestore reads and writes for the Admin's «الاعتراضات» tab.
///
/// A dispute is opened by the Seeker (WorkService.openDispute) on the
/// application itself. The Admin decides it here, in one transaction
/// with everything that follows:
///   - accepted (upheld): the delivered version is approved, the held
///     money moves to the Seeker's wallet, the opportunity is completed,
///     the chat closes and the revision does not count;
///   - rejected: the work goes on, with the time that was left when the
///     dispute was opened plus [WorkRules.disputeExtraTime], and the
///     chat (closed during the review) opens again.
/// Both sides are notified with the Admin's note.
///
/// Reuses AdminService's result/exception types and Arabic messages, so
/// this tab behaves like the other Admin screens.
class AdminDisputeService {
  AdminDisputeService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  /// Same hard limit AdminService uses for every request.
  static const Duration _timeout = Duration(seconds: 15);

  CollectionReference<Map<String, dynamic>> get _applications =>
      _firestore.collection('applications');

  CollectionReference<Map<String, dynamic>> get _opportunities =>
      _firestore.collection('opportunities');

  // ---------------------------------------------------------------
  // Validation
  // ---------------------------------------------------------------

  /// The Admin's note: required (both sides read it), with the same
  /// length limits as the Seeker's note.
  static String? validateDecisionNote(String? note) {
    final required = FieldValidators.validateRequiredText(
      note,
      emptyMessage: AdminDisputeMessages.decisionNoteRequired,
      spacesOnlyMessage: AdminDisputeMessages.decisionNoteSpacesOnly,
    );
    if (required != null) return required;
    final text = note!.trim();
    if (text.length < WorkRules.minDisputeNoteLength) {
      return AdminDisputeMessages.decisionNoteTooShort;
    }
    if (text.length > WorkRules.maxDisputeNoteLength) {
      return AdminDisputeMessages.decisionNoteTooLong;
    }
    return null;
  }

  // ---------------------------------------------------------------
  // Reads
  // ---------------------------------------------------------------

  /// Every dispute (open and decided), open ones first, newest first.
  /// The screen filters by status locally. A single-field `whereIn`
  /// query, so no composite index is needed.
  Future<AdminReadResult<List<AdminDisputeModel>>> getDisputes() {
    return _guard(() async {
      final snapshot = await _applications
          .where('disputeStatus', whereIn: AdminDisputeModel.storedStatuses)
          .get()
          .timeout(_timeout);

      final applications = snapshot.docs
          .map((doc) => SeekerApplicationModel.fromMap(doc.data(), doc.id))
          .toList();

      // Each opportunity and Seeker read once, even with several
      // disputes.
      final opportunityIds = applications.map((a) => a.opportunityId).toSet();
      final seekerIds = applications.map((a) => a.seekerId).toSet();
      final opportunities = await Future.wait(
        opportunityIds.map(_readOpportunity),
      );
      final names = await Future.wait(seekerIds.map(_readSeekerName));
      final opportunityById = {
        for (final o in opportunities.whereType<ProviderOpportunityModel>())
          o.id: o,
      };
      final nameById = Map.fromIterables(seekerIds, names);

      final disputes = applications
          .map(
            (application) => AdminDisputeModel(
              application: application,
              opportunity: opportunityById[application.opportunityId],
              seekerName: nameById[application.seekerId] ?? '',
            ),
          )
          .toList();
      disputes.sort((a, b) => a.compareTo(b));

      return AdminReadResult(
        disputes,
        isFromCache: snapshot.metadata.isFromCache,
      );
    });
  }

  /// One dispute, read fresh so the Admin never decides on stale data,
  /// with both names and the delivered version the request was about.
  /// Returns null if the application no longer exists or has no dispute.
  Future<AdminReadResult<AdminDisputeModel?>> getDispute(
    String applicationId,
  ) {
    return _guard(() async {
      final doc = await _applications
          .doc(applicationId)
          .get()
          .timeout(_timeout);
      final data = doc.data();
      if (data == null) {
        return AdminReadResult(null, isFromCache: doc.metadata.isFromCache);
      }
      final application = SeekerApplicationModel.fromMap(data, doc.id);
      if (!application.hasDispute) {
        return AdminReadResult(null, isFromCache: doc.metadata.isFromCache);
      }

      final results = await Future.wait<Object?>([
        _readOpportunity(application.opportunityId),
        _readSeekerName(application.seekerId),
        _readProviderName(application.providerId),
        _readLatestSubmission(applicationId),
      ]);

      return AdminReadResult(
        AdminDisputeModel(
          application: application,
          opportunity: results[0] as ProviderOpportunityModel?,
          seekerName: results[1] as String,
          providerName: results[2] as String,
          latestSubmission: results[3] as WorkSubmission?,
        ),
        isFromCache: doc.metadata.isFromCache,
      );
    });
  }

  // ---------------------------------------------------------------
  // Decisions
  // ---------------------------------------------------------------

  /// «قبول الاعتراض»: the request was outside the opportunity.
  Future<AdminDisputeOutcome> upholdDispute({
    required String applicationId,
    required String note,
  }) => _decide(applicationId: applicationId, uphold: true, note: note);

  /// «رفض الاعتراض»: the request was within the opportunity.
  Future<AdminDisputeOutcome> rejectDispute({
    required String applicationId,
    required String note,
  }) => _decide(applicationId: applicationId, uphold: false, note: note);

  /// Checks and writes together, on the server:
  ///   - nothing is written unless the dispute is STILL open (two Admins
  ///     can't both decide it, and a decision can't be flipped);
  ///   - accepting also needs the money to be held, like any approval.
  ///
  /// Transactions need the server, so offline this fails with an error
  /// instead of being queued and applied later.
  Future<AdminDisputeOutcome> _decide({
    required String applicationId,
    required bool uphold,
    required String note,
  }) {
    return _guard(() async {
      final problem = validateDecisionNote(note);
      if (problem != null) throw AdminDataException(problem);

      final adminId = _auth.currentUser?.uid;
      if (adminId == null) {
        throw AdminDataException(
          AdminService.messageForError('unauthenticated'),
        );
      }
      final adminNote = note.trim();
      final applicationRef = _applications.doc(applicationId);

      return _firestore.runTransaction<AdminDisputeOutcome>((
        transaction,
      ) async {
        final applicationSnapshot = await transaction.get(applicationRef);
        final data = applicationSnapshot.data();
        if (data == null) return AdminDisputeOutcome.notFound;
        final application = SeekerApplicationModel.fromMap(
          data,
          applicationSnapshot.id,
        );
        if (!application.isDisputeOpen ||
            !application.isAccepted ||
            application.storedStage != WorkStage.revision) {
          return AdminDisputeOutcome.alreadyDecided;
        }

        final opportunityRef = _opportunities.doc(application.opportunityId);
        final opportunitySnapshot = await transaction.get(opportunityRef);
        final opportunity = opportunitySnapshot.data();
        if (opportunity == null) return AdminDisputeOutcome.opportunityGone;

        final providerId = application.providerId.isNotEmpty
            ? application.providerId
            : _readString(opportunity, 'providerId');
        final title = _readString(opportunity, 'title');
        final chatRef = _firestore
            .collection(ChatModel.collection)
            .doc(
              ChatModel.opportunityChatId(
                opportunityId: application.opportunityId,
                seekerId: application.seekerId,
              ),
            );

        if (uphold) {
          final paymentRef = _firestore
              .collection('payments')
              .doc(applicationId);
          final paymentSnapshot = await transaction.get(paymentRef);
          final paymentData = paymentSnapshot.data();
          final payment = paymentData == null
              ? null
              : PaymentModel.fromMap(paymentData, paymentSnapshot.id);
          if (payment != null && payment.status != PaymentStatus.paid) {
            return AdminDisputeOutcome.paymentNotHeld;
          }
          final chatSnapshot = await transaction.get(chatRef);

          // -- Writes --
          final used = application.revisionsUsed - 1;
          transaction.update(applicationRef, {
            'workStage': WorkStage.approved,
            'workApproved': true,
            'approvedAt': FieldValue.serverTimestamp(),
            'autoApproved': false,
            'approvalReason': ApprovalReason.disputeUpheld,
            // The disputed request does not count.
            'revisionsUsed': used < 0 ? 0 : used,
            ..._decisionFields(DisputeStatus.upheld, adminId, adminNote),
          });

          if (opportunity['status'] != 'completed') {
            transaction.update(opportunityRef, {'status': 'completed'});
          }
          if (payment != null) {
            PaymentService.writeRelease(
              transaction: transaction,
              firestore: _firestore,
              payment: payment,
            );
          }
          if (chatSnapshot.exists) {
            transaction.update(chatRef, {
              'isClosed': true,
              'closedReason': ChatModel.closedFinished,
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }

          _notify(
            transaction,
            userId: application.seekerId,
            applicationId: applicationId,
            type: NotificationService.typeDisputeUpheld,
            title: 'قُبل اعتراضك',
            body:
                '«$title»: رأت الإدارة أن طلب التعديل خارج المتفق عليه، '
                'فاعتُمد عملك${payment != null ? ' وأُضيف المبلغ إلى محفظتك' : ''}. '
                'ملاحظة الإدارة: $adminNote',
          );
          _notify(
            transaction,
            userId: providerId,
            applicationId: applicationId,
            type: NotificationService.typeDisputeUpheld,
            title: 'قبلت الإدارة اعتراض الباحث',
            body:
                '«$title»: رأت الإدارة أن طلب التعديل خارج نطاق الفرصة، '
                'فاعتُمد العمل المسلَّم وفُتحت الملفات الأصلية. '
                'ملاحظة الإدارة: $adminNote',
          );
        } else {
          final newDue = WorkRules.dueAfterRejectedDispute(
            leftWhenOpened: Duration(seconds: application.disputeSecondsLeft),
            now: DateTime.now(),
          );
          final chatSnapshot = await transaction.get(chatRef);

          // -- Writes --
          transaction.update(applicationRef, {
            'dueAt': Timestamp.fromDate(newDue),
            ..._decisionFields(DisputeStatus.rejected, adminId, adminNote),
          });

          // The work goes on: the chat opens again (it was closed while
          // the dispute was reviewed).
          if (chatSnapshot.exists) {
            transaction.update(chatRef, {
              'isClosed': false,
              'closedReason': '',
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }

          final due = _formatDateTime(newDue);
          _notify(
            transaction,
            userId: application.seekerId,
            applicationId: applicationId,
            type: NotificationService.typeDisputeRejected,
            title: 'رُفض اعتراضك',
            body:
                '«$title»: رأت الإدارة أن طلب التعديل ضمن الاتفاق. ارفع النسخة '
                'المعدّلة قبل $due، وإن لم تسلّم يُسجَّل إخفاق. '
                'ملاحظة الإدارة: $adminNote',
          );
          _notify(
            transaction,
            userId: providerId,
            applicationId: applicationId,
            type: NotificationService.typeDisputeRejectedProvider,
            title: 'رفضت الإدارة اعتراض الباحث',
            body:
                '«$title»: رأت الإدارة أن طلب التعديل ضمن نطاق الفرصة، ويكمل '
                'الباحث التعديل حتى $due. ملاحظة الإدارة: $adminNote',
          );
        }
        return AdminDisputeOutcome.updated;
      }, timeout: _timeout);
    }, isWrite: true);
  }

  // ---------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------

  static Map<String, dynamic> _decisionFields(
    String status,
    String adminId,
    String note,
  ) => {
    'disputeStatus': status,
    'disputeDecidedAt': FieldValue.serverTimestamp(),
    'disputeDecidedBy': adminId,
    'disputeAdminNote': note,
  };

  void _notify(
    Transaction transaction, {
    required String userId,
    required String applicationId,
    required String type,
    required String title,
    required String body,
  }) {
    if (userId.isEmpty) return;
    transaction.set(
      _firestore.collection(NotificationService.collection).doc(),
      NotificationService.workEvent(
        userId: userId,
        applicationId: applicationId,
        type: type,
        title: title,
        body: body,
      ),
    );
  }

  Future<ProviderOpportunityModel?> _readOpportunity(String id) async {
    if (id.isEmpty) return null;
    final doc = await _opportunities.doc(id).get().timeout(_timeout);
    final data = doc.data();
    return data == null ? null : ProviderOpportunityModel.fromMap(data, doc.id);
  }

  /// From seekers/{uid}, through AdminUserModel so the name is built the
  /// same way as on the Users page. '' if it can't be read.
  Future<String> _readSeekerName(String uid) async {
    if (uid.isEmpty) return '';
    try {
      final doc = await _firestore
          .collection('seekers')
          .doc(uid)
          .get()
          .timeout(_timeout);
      return AdminUserModel.fromDocuments(
        uid: uid,
        profileData: doc.data(),
        roleHint: AdminUserModel.roleSeeker,
      ).fullName;
    } catch (_) {
      return '';
    }
  }

  /// From provider_public_profiles (small; providers/{uid} also holds
  /// the verification document). '' if it can't be read.
  Future<String> _readProviderName(String uid) async {
    if (uid.isEmpty) return '';
    try {
      final doc = await _firestore
          .collection('provider_public_profiles')
          .doc(uid)
          .get()
          .timeout(_timeout);
      final name = doc.data()?['name'];
      return name is String ? name.trim() : '';
    } catch (_) {
      return '';
    }
  }

  /// The newest delivered version (watermarked previews). Null if there
  /// is none or it can't be read: the screen still opens.
  Future<WorkSubmission?> _readLatestSubmission(String applicationId) async {
    try {
      final snapshot = await _applications
          .doc(applicationId)
          .collection(WorkSubmission.collection)
          .get()
          .timeout(_timeout);
      final list = snapshot.docs
          .map((doc) => WorkSubmission.fromMap(doc.data(), doc.id))
          .toList();
      if (list.isEmpty) return null;
      list.sort((a, b) => b.version.compareTo(a.version));
      return list.first;
    } catch (_) {
      return null;
    }
  }

  static String _readString(Map<String, dynamic> map, String key) {
    final value = map[key];
    return value is String ? value.trim() : '';
  }

  static String _formatDateTime(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour < 12 ? 'ص' : 'م';
    return '${date.day}/${date.month}/${date.year} $hour:$minute $period';
  }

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
    } on PaymentException catch (e) {
      throw AdminDataException(e.message);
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
