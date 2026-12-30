import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../features/provider/models/opportunity_applicant_model.dart';
import '../features/provider/models/provider_opportunity_model.dart';
import '../features/seeker/models/seeker_application_model.dart';
import '../features/seeker/models/seeker_model.dart';
import '../features/payments/payment_model.dart';
import '../features/work/work_rules.dart';
import 'chat_service.dart';
import 'notification_service.dart';
import 'skill_service.dart';
import 'work_service.dart';

/// The result of one read: the data, plus whether Firestore served it
/// from the offline cache instead of the server (so the screens can
/// warn that a status may be out of date before a decision is taken).
class ApplicantReadResult<T> {
  const ApplicantReadResult(this.data, {this.isFromCache = false});

  final T data;
  final bool isFromCache;
}

/// Thrown with a ready-to-show Arabic message, so controllers never
/// need to know about Firebase error types.
class ApplicantReviewException implements Exception {
  const ApplicantReviewException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Every message this feature can show. They live here, in one block,
/// so the wording is written by us and reviewed in one place -- a
/// Firebase error string must never reach a screen.
///
/// All of them are written in neutral Arabic (no masculine or feminine
class ApplicantMessages {
  ApplicantMessages._();

  // -- Failures that can happen in any call --
  static const String unexpectedError =
      'حدث خطأ غير متوقع، يرجى المحاولة مرة أخرى';
  static const String noPermission = 'لا توجد صلاحية لتنفيذ هذا الإجراء';
  static const String sessionExpired =
      'انتهت الجلسة، يرجى تسجيل الدخول مرة أخرى';
  static const String noConnection =
      'تعذر الاتصال بالخادم، يرجى التحقق من الاتصال بالإنترنت';
  static const String slowConnection =
      'استغرق التحميل وقتًا طويلًا، يرجى التحقق من الاتصال والمحاولة مرة أخرى';
  static const String quotaExceeded =
      'تم تجاوز حد الاستخدام المؤقت، يرجى المحاولة لاحقًا';
  static const String notFound = 'لم يتم العثور على البيانات المطلوبة';

  // -- Why a decision was refused --
  static const String opportunityGone = 'الفرصة لم تعد موجودة';
  static const String applicationGone = 'الطلب لم يعد موجودًا';
  static const String notYourOpportunity =
      'لا يمكن اتخاذ قرار على فرصة غير تابعة لهذا الحساب';
  static const String alreadyFilled = 'تم قبول متقدم آخر لهذه الفرصة';
  static const String alreadyDecided = 'تمت معالجة هذا الطلب مسبقًا';
  static const String wrongOpportunity = 'هذا الطلب لا يخص هذه الفرصة';

  // -- Loading states shown on screen --
  static const String loadApplicantsFailed = 'تعذر تحميل المتقدمين';
  static const String loadApplicantFailed = 'تعذر تحميل الطلب';
  static const String applicationNotFound = 'الطلب غير موجود';
  static const String applicationNotFoundHint =
      'ربما ألغى المتقدم طلبه بعد فتح القائمة.';
  static const String noApplicantsYet = 'لا يوجد متقدمون بعد';
  static const String noApplicantsYetHint =
      'سيظهر هنا كل من يتقدم على هذه الفرصة.';
  static const String noApplicantsInTab = 'لا توجد طلبات هنا';

  /// Shown when a filter has no requests in it.
  static String noApplicantsInTabHint(String tabLabel) =>
      'لا توجد طلبات $tabLabel.';
  static const String staleData =
      'هذه البيانات من النسخة المحفوظة على الجهاز وقد لا تكون محدثة.';
  static const String staleDataRefresh =
      '$staleData يرجى التحقق من الاتصال ثم السحب للأسفل للتحديث.';
  static const String staleDataBeforeDecision =
      '$staleData يرجى التحقق من الاتصال قبل اتخاذ القرار.';

  // -- Sentences shown on the decision sheets --
  static String acceptTitle(String name) => 'قبول $name؟';
  static const String acceptExplanation =
      'الفرصة لمتقدم واحد فقط. بعد التأكيد تدفع قيمة الفرصة، وتُحفظ لدى دؤوب '
      'حتى اعتماد العمل. ثم يصل إشعار بالقبول وتُفتح المحادثة، وتُعتذر بقية '
      'الطلبات تلقائيًا.';
  static const String acceptDeadlineSoon =
      'يتبقى أقل من يوم على موعد التسليم. تأكد أن الوقت يكفي المتقدم، '
      'فإن انتهى الموعد دون تسليم يُعاد المبلغ إليك.';
  static String rejectTitle(String name) => 'رفض $name؟';
  static const String rejectIntro =
      'يرجى اختيار سبب للرفض. سيصل السبب إلى المتقدم ليعرف كيف يحسّن طلبه القادم.';


  // -- Successful actions --
  static String applicantAccepted(String name) => 'تم قبول $name';
  static const String applicantRejected = 'تم رفض الطلب';
  static const String applicantAcceptedHint =
      'تم الدفع ووصل إشعار القبول للمتقدم، وفُتحت المحادثة معه، واعتُذر لبقية '
      'المتقدمين تلقائيًا.';
  static const String applicantRejectedHint =
      'وصل سبب الرفض للمتقدم، ويبقى الطلب ظاهرًا في قائمة المرفوضين.';

  // -- Approving the delivered work --
  static const String approveTitle = 'اعتماد العمل المُسلّم؟';
  static const String approveExplanation =
      'بعد الاعتماد تُفتح الملفات الأصلية، ويُحوَّل المبلغ إلى محفظة الباحث، '
      'وتُغلق المحادثة والفرصة نهائيًا. لا يمكن التراجع عن ذلك.';
  static const String workApproved = 'تم اعتماد العمل';
  static const String workApprovedHint =
      'فُتحت الملفات الأصلية، وأُضيف المبلغ إلى محفظة الباحث.';
  static const String workNotReady = 'لا يوجد عمل مُسلّم لاعتماده';
  static const String workAlreadyApproved = 'تم اعتماد هذا العمل مسبقًا';
  static const String paymentNotHeld =
      'لا يمكن اعتماد العمل لأن قيمة الفرصة غير محجوزة';
  static const String paymentRequired =
      'يجب إتمام دفع قيمة الفرصة قبل قبول المتقدم';
  static const String deadlinePassed =
      'انتهى موعد هذه الفرصة، فلا يمكن قبول متقدم الآن. يمكنك إعادة نشرها بموعد جديد.';
  static const String applicationCancelled =
      'ألغى المتقدم طلبه قبل إتمام القبول.';


  // -- Rejection sheet --
  static const String rejectionReasonRequired = 'يرجى كتابة سبب الرفض';
  static const String rejectionReasonTooLong =
      'يرجى اختصار السبب ليكون ضمن الحد المسموح';

  // -- Submitted work --
  static const String loadWorkFailed = 'تعذر تحميل العمل المُسلّم';
  static const String workNotSubmittedYet = 'لم يُسلّم العمل بعد';
  static const String workNotSubmittedHint =
      'سيظهر العمل هنا فور رفعه، ويمكن الرجوع إليه في أي وقت.';
  static const String imageUnreadable = 'تعذر عرض هذه الصورة';
  static const String workKeptForBoth =
      'هذا التسليم محفوظ للطرفين، ويمكن الرجوع إليه في أي وقت.';

  // -- The applicant with no readable profile --
  static const String profileUnavailable =
      'تعذر تحميل ملف هذا المتقدم، ربما حُذف حسابه. الرفض هو الإجراء المتاح فقط.';

  // -- Read-only footers on the profile --
  static const String opportunityAlreadyFilled =
      'تم قبول متقدم آخر لهذه الفرصة.';
  static String alreadyHandled(String statusLabel) =>
      'تمت معالجة هذا الطلب ($statusLabel).';
}

/// Everything the Provider's "applicants" screens read and write.
///
/// Kept separate from ApplicationService (which is the Seeker's side of
/// the same `applications` collection) so the two sides can be worked
/// on without stepping on each other.
class ApplicantReviewService {
  static const Duration _timeout = Duration(seconds: 15);

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _applications =>
      _firestore.collection('applications');

  CollectionReference<Map<String, dynamic>> get _opportunities =>
      _firestore.collection('opportunities');

  CollectionReference<Map<String, dynamic>> get _seekers =>
      _firestore.collection('seekers');

  // ---------------------------------------------------------------
  // Reading
  // ---------------------------------------------------------------

  /// Every applicant on [opportunity], newest-profile data included,
  /// sorted by match score (highest first) then by application date.
  ///
  /// Reads the applications first, then the Seeker profiles in one go
  /// (whereIn, 10 ids per query) instead of one read per applicant.
  Future<ApplicantReadResult<List<OpportunityApplicantModel>>> getApplicants(
    ProviderOpportunityModel opportunity,
  ) {
    return _guard(() async {
      final snapshot = await _applications
          .where('opportunityId', isEqualTo: opportunity.id)
          .get()
          .timeout(_timeout);

      if (snapshot.docs.isEmpty) {
        return ApplicantReadResult(
          <OpportunityApplicantModel>[],
          isFromCache: snapshot.metadata.isFromCache,
        );
      }

      final applications = snapshot.docs
          .map((doc) => SeekerApplicationModel.fromMap(doc.data(), doc.id))
          .toList();

      final rejectionInfo = {
        for (final doc in snapshot.docs)
          doc.id: (
            reason: _readString(doc.data(), 'rejectionReason'),
            note: _readString(doc.data(), 'rejectionNote'),
          ),
      };

      final seekers = await _getSeekers(
        applications.map((a) => a.seekerId).toSet().toList(),
      );

      final skills = await _getSkillCatalog();

      final applicants = applications.map((application) {
        final info = rejectionInfo[application.id];
        return OpportunityApplicantModel.from(
          application: application,
          seeker: seekers[application.seekerId],
          requiredSkills: opportunity.requiredSkills,
          skills: skills,
          rejectionReason: info?.reason ?? '',
          rejectionNote: info?.note ?? '',
        );
      }).toList();

      applicants.sort((a, b) {
        final byScore = b.matchScore.compareTo(a.matchScore);
        if (byScore != 0) return byScore;
        return a.appliedAt.compareTo(b.appliedAt);
      });

      return ApplicantReadResult(
        applicants,
        isFromCache: snapshot.metadata.isFromCache,
      );
    });
  }

  /// One applicant, re-read from Firestore so the Provider never acts
  /// on a stale status. Returns null if the application no longer exists.
  Future<ApplicantReadResult<OpportunityApplicantModel?>> getApplicant({
    required String applicationId,
    required ProviderOpportunityModel opportunity,
  }) {
    return _guard(() async {
      final doc = await _applications
          .doc(applicationId)
          .get()
          .timeout(_timeout);

      final data = doc.data();
      if (data == null) {
        return ApplicantReadResult<OpportunityApplicantModel?>(
          null,
          isFromCache: doc.metadata.isFromCache,
        );
      }

      final application = SeekerApplicationModel.fromMap(data, doc.id);

      final seekerDoc = await _seekers
          .doc(application.seekerId)
          .get()
          .timeout(_timeout);

      final seekerData = seekerDoc.data();

      final skills = await _getSkillCatalog();

      return ApplicantReadResult<OpportunityApplicantModel?>(
        OpportunityApplicantModel.from(
          application: application,
          seeker: seekerData == null
              ? null
              : _safeSeeker(seekerData, application.seekerId),
          requiredSkills: opportunity.requiredSkills,
          skills: skills,
          rejectionReason: _readString(data, 'rejectionReason'),
          rejectionNote: _readString(data, 'rejectionNote'),
        ),
        isFromCache: doc.metadata.isFromCache || seekerDoc.metadata.isFromCache,
      );
    });
  }

  // ---------------------------------------------------------------
  // Decisions
  // ---------------------------------------------------------------

  /// Checks, before any payment, that [applicationId] can still be
  /// accepted: the application is pending, the opportunity is this
  /// Provider's, nobody else was accepted, and the deadline hasn't
  /// passed. Throws ApplicantReviewException with the reason; nothing is
  /// charged when it fails.
  Future<void> checkCanAccept({
    required String applicationId,
    required String opportunityId,
  }) {
    return _guard(() async {
      final uid = _requireUid();
      final opportunity = await _opportunities
          .doc(opportunityId)
          .get(const GetOptions(source: Source.server))
          .timeout(_timeout);
      final application = await _applications
          .doc(applicationId)
          .get(const GetOptions(source: Source.server))
          .timeout(_timeout);
      _checkAcceptable(
        uid: uid,
        opportunityId: opportunityId,
        opportunity: opportunity.data(),
        application: application.data(),
      );
    });
  }

  /// Accepts one applicant, AFTER the payment for this application is
  /// held ('paid'). An opportunity can only ever have one accepted
  /// Seeker, so this runs in a transaction that re-checks everything.
  ///
  /// The application starts its work: the deadline (`dueAt`), the
  /// allowed revisions and the version counter are copied onto it, the
  /// Seeker is notified and the chat opens. The remaining pending
  /// applications are then rejected with the reason 'filled'.
  Future<void> acceptApplicant({
    required String applicationId,
    required String opportunityId,
  }) {
    return _guard(() async {
      final uid = _requireUid();

      final applicationRef = _applications.doc(applicationId);
      final opportunityRef = _opportunities.doc(opportunityId);
      final paymentRef = _firestore.collection('payments').doc(applicationId);

      final seekerId = await _firestore
          .runTransaction<String>((transaction) async {
            final opportunitySnapshot = await transaction.get(opportunityRef);
            final applicationSnapshot = await transaction.get(applicationRef);
            final paymentSnapshot = await transaction.get(paymentRef);

            final opportunity = opportunitySnapshot.data();
            final application = applicationSnapshot.data();

            _checkAcceptable(
              uid: uid,
              opportunityId: opportunityId,
              opportunity: opportunity,
              application: application,
            );

            final paymentData = paymentSnapshot.data();
            if (paymentData == null ||
                PaymentModel.fromMap(paymentData, paymentSnapshot.id).status !=
                    PaymentStatus.paid) {
              throw const ApplicantReviewException(
                ApplicantMessages.paymentRequired,
              );
            }

            final seekerId = _readString(application!, 'seekerId');
            final title = _readString(opportunity!, 'title');
            final deadline = opportunity['deadline'] as Timestamp;
            final maxRevisions = opportunity['maxRevisions'] is num
                ? (opportunity['maxRevisions'] as num).toInt().clamp(
                    WorkRules.minRevisions,
                    WorkRules.maxRevisionsAllowed,
                  )
                : WorkRules.defaultMaxRevisions;

            transaction.update(applicationRef, {
              'status': OpportunityApplicantModel.statusAccepted,
              'decidedAt': FieldValue.serverTimestamp(),
              'providerId': uid,
              'workStage': WorkStage.working,
              'dueAt': deadline,
              'version': 0,
              'revisionsUsed': 0,
              'maxRevisions': maxRevisions,
            });

            transaction.update(opportunityRef, {
              'acceptedSeekerId': seekerId,
              'status': 'inProgress',
            });

            final due = deadline.toDate();
            transaction.set(
              _firestore.collection(NotificationService.collection).doc(),
              NotificationService.workEvent(
                userId: seekerId,
                applicationId: applicationId,
                type: NotificationService.typeApplicationAccepted,
                title: 'تم قبولك في فرصة',
                body:
                    '«$title»: قُبل طلبك وفُتحت المحادثة مع مقدم الفرصة. '
                    'موعد التسليم ${due.day}/${due.month}/${due.year}، ويمكنك '
                    'التسليم في أي وقت قبله.',
              ),
            );

            return seekerId;
          })
          .timeout(_timeout);

      // After the acceptance: if these fail, the accepted applicant is
      // still correct and both are repaired later (the others stay
      // pending, the chat is created when first opened).
      try {
        await _rejectRemainingApplications(
          opportunityId: opportunityId,
          acceptedApplicationId: applicationId,
        );
      } catch (_) {}
      try {
        await ChatService().getOrCreateOpportunityChat(
          opportunityId: opportunityId,
          seekerId: seekerId,
        );
      } catch (_) {}
    });
  }

  void _checkAcceptable({
    required String uid,
    required String opportunityId,
    required Map<String, dynamic>? opportunity,
    required Map<String, dynamic>? application,
  }) {
    if (opportunity == null) {
      throw const ApplicantReviewException(ApplicantMessages.opportunityGone);
    }
    if (application == null) {
      throw const ApplicantReviewException(
        ApplicantMessages.applicationCancelled,
      );
    }
    if (opportunity['providerId'] != uid) {
      throw const ApplicantReviewException(ApplicantMessages.notYourOpportunity);
    }
    if (opportunity['acceptedSeekerId'] != null) {
      throw const ApplicantReviewException(ApplicantMessages.alreadyFilled);
    }
    if (application['opportunityId'] != opportunityId) {
      throw const ApplicantReviewException(ApplicantMessages.wrongOpportunity);
    }
    if (application['status'] != OpportunityApplicantModel.statusPending) {
      throw const ApplicantReviewException(ApplicantMessages.alreadyDecided);
    }
    final deadline = opportunity['deadline'];
    if (deadline is! Timestamp || !deadline.toDate().isAfter(DateTime.now())) {
      throw const ApplicantReviewException(ApplicantMessages.deadlinePassed);
    }
  }

  /// Rejects one applicant with a reason. [note] is only required by the
  /// UI when the reason is 'other'; it is stored as given.
  Future<void> rejectApplicant({
    required String applicationId,
    required String opportunityId,
    required String reason,
    String note = '',
  }) {
    return _guard(() async {
      final uid = _requireUid();

      final applicationRef = _applications.doc(applicationId);
      final opportunityRef = _opportunities.doc(opportunityId);

      await _firestore
          .runTransaction((transaction) async {
            final opportunitySnapshot = await transaction.get(opportunityRef);
            final applicationSnapshot = await transaction.get(applicationRef);

            final opportunity = opportunitySnapshot.data();
            final application = applicationSnapshot.data();

            if (opportunity == null) {
              throw const ApplicantReviewException(ApplicantMessages.opportunityGone);
            }
            if (application == null) {
              throw const ApplicantReviewException(ApplicantMessages.applicationGone);
            }
            if (opportunity['providerId'] != uid) {
              throw const ApplicantReviewException(ApplicantMessages.notYourOpportunity);
            }
            if (application['status'] !=
                OpportunityApplicantModel.statusPending) {
              throw const ApplicantReviewException(ApplicantMessages.alreadyDecided);
            }

            transaction.update(applicationRef, {
              'status': OpportunityApplicantModel.statusRejected,
              'rejectionReason': reason,
              'rejectionNote': note,
              'decidedAt': FieldValue.serverTimestamp(),
            });
          })
          .timeout(_timeout);
    });
  }

  /// Approves the delivered version (see WorkService.approveByProvider:
  /// the files open, the money moves to the wallet, the chat and the
  /// opportunity close).
  Future<void> approveWork({
    required String applicationId,
    required String opportunityId,
  }) async {
    try {
      await WorkService().approveByProvider(applicationId: applicationId);
    } on WorkException catch (e) {
      throw ApplicantReviewException(e.message);
    }
  }

  // ---------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------

  /// Rejects every other pending application on the opportunity with
  /// the reason 'filled'. Runs after the accept transaction: if it
  /// fails, the accepted applicant is still correct and the rest stay
  /// pending, which is recoverable — the reverse order would not be.
  Future<void> _rejectRemainingApplications({
    required String opportunityId,
    required String acceptedApplicationId,
  }) async {
    final snapshot = await _applications
        .where('opportunityId', isEqualTo: opportunityId)
        .where('status', isEqualTo: OpportunityApplicantModel.statusPending)
        .get()
        .timeout(_timeout);

    final others = snapshot.docs
        .where((doc) => doc.id != acceptedApplicationId)
        .toList();

    if (others.isEmpty) return;

    final batch = _firestore.batch();

    for (final doc in others) {
      batch.update(doc.reference, {
        'status': OpportunityApplicantModel.statusRejected,
        'rejectionReason': OpportunityApplicantModel.rejectionFilled,
        'rejectionNote': '',
        'decidedAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit().timeout(_timeout);
  }

  /// Reads many Seeker profiles in chunks of 10 (Firestore's whereIn
  /// limit), returning them keyed by uid. A profile that can't be read
  /// is simply absent from the map.
  Future<Map<String, SeekerModel>> _getSeekers(List<String> ids) async {
    final result = <String, SeekerModel>{};

    for (var i = 0; i < ids.length; i += 10) {
      final chunk = ids.sublist(i, i + 10 > ids.length ? ids.length : i + 10);

      final snapshot = await _seekers
          .where(FieldPath.documentId, whereIn: chunk)
          .get()
          .timeout(_timeout);

      for (final doc in snapshot.docs) {
        final seeker = _safeSeeker(doc.data(), doc.id);
        if (seeker != null) result[doc.id] = seeker;
      }
    }

    return result;
  }

  /// Skill ids -> names. If the `skills` collection can't be read the
  /// screen still opens: matching then compares the stored values as
  /// they are.
  Future<SkillCatalog> _getSkillCatalog() async {
    try {
      return await SkillService().getCatalog().timeout(_timeout);
    } catch (_) {
      return SkillCatalog.empty;
    }
  }

  /// SeekerModel.fromMap casts dateOfBirth, which throws on older or
  /// half-written documents. One bad profile must not break the whole
  /// applicants list.
  SeekerModel? _safeSeeker(Map<String, dynamic> data, String uid) {
    try {
      return SeekerModel.fromMap(data, uid);
    } catch (_) {
      return null;
    }
  }

  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const ApplicantReviewException(ApplicantMessages.sessionExpired);
    }
    return uid;
  }

  static String _readString(Map<String, dynamic> map, String key) {
    final value = map[key];
    return value is String ? value.trim() : '';
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on ApplicantReviewException {
      rethrow;
    } on FirebaseException catch (e) {
      throw ApplicantReviewException(messageForError(e.code));
    } on TimeoutException {
      throw const ApplicantReviewException(ApplicantMessages.slowConnection);
    } catch (_) {
      throw const ApplicantReviewException(
        'حدث خطأ غير متوقع، يرجى المحاولة مرة أخرى',
      );
    }
  }

  /// Firebase error codes never reach a screen: they are translated
  /// here into the app's own wording (AppMessages).
  static String messageForError(String code) {
    switch (code) {
      case 'permission-denied':
        return ApplicantMessages.noPermission;
      case 'unauthenticated':
        return ApplicantMessages.sessionExpired;
      case 'unavailable':
      case 'deadline-exceeded':
        return ApplicantMessages.noConnection;
      case 'resource-exhausted':
        return ApplicantMessages.quotaExceeded;
      case 'not-found':
        return ApplicantMessages.notFound;
      default:
        return ApplicantMessages.unexpectedError;
    }
  }
}
