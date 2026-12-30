import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/validators/field_validators.dart';
import '../features/chat/models/chat_model.dart';
import '../features/payments/payment_helpers.dart';
import '../features/payments/payment_model.dart';
import '../features/seeker/models/seeker_application_model.dart';
import '../features/work/work_rules.dart';
import '../features/work/work_submission_model.dart';
import 'chat_service.dart';
import 'notification_service.dart';
import 'payment_service.dart';

/// Thrown with a ready-to-show Arabic message.
class WorkException implements Exception {
  const WorkException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Every sentence the work flow can show, in one place.
class WorkMessages {
  WorkMessages._();

  // -- Any call --
  static const String sessionExpired =
      'انتهت الجلسة، يرجى تسجيل الدخول مرة أخرى';
  static const String noConnection =
      'تعذر الاتصال بالخادم، يرجى التحقق من الاتصال بالإنترنت';
  static const String slowConnection =
      'الاتصال بطيء، يرجى المحاولة مرة أخرى';
  static const String noPermission = 'لا توجد صلاحية لتنفيذ هذا الإجراء';
  static const String unexpected = 'حدث خطأ غير متوقع، يرجى المحاولة مرة أخرى';

  // -- The application --
  static const String applicationGone = 'الطلب لم يعد موجودًا';
  static const String opportunityGone = 'الفرصة لم تعد موجودة';
  static const String notYourApplication = 'هذا الطلب لا يخص حسابك';
  static const String notYourOpportunity = 'هذه الفرصة لا تخص حسابك';
  static const String notAccepted = 'يمكن تسليم العمل فقط بعد قبول طلبك';

  // -- Delivering --
  static const String deliveryEmpty = 'أضف صورة أو رابطًا واحدًا على الأقل';
  static const String tooManyImages =
      'الحد الأقصى ${WorkRules.maxImages} صور';
  static const String tooManyLinks =
      'الحد الأقصى ${WorkRules.maxLinks} روابط';
  static const String imageTooLarge =
      'حجم الصورة يتجاوز ${WorkRules.maxImageBytes ~/ 1024} كيلوبايت';
  static const String invalidLink =
      'أحد الروابط غير صحيح، يجب أن يبدأ بـ https://';
  static const String noteTooLong =
      'الملاحظة طويلة، الحد الأقصى ${WorkRules.maxNoteLength} حرف';
  static const String imageUnreadable =
      'تعذر تجهيز إحدى الصور، اختر صورة أخرى بصيغة JPG أو PNG';
  static const String alreadyWaitingReview =
      'سُلّمت هذه النسخة وهي بانتظار مراجعة مقدم الفرصة';
  static const String alreadyApproved = 'اعتُمد هذا العمل مسبقًا';
  static const String deadlinePassed =
      'انتهى موعد التسليم، ولا يمكن رفع العمل الآن';

  // -- Reviewing --
  static const String nothingToReview = 'لا يوجد تسليم بانتظار المراجعة';
  static const String reviewWindowPassed =
      'مرّت مدة المراجعة، فاعتُمد العمل تلقائيًا';
  static const String noRevisionsLeft =
      'استُخدمت كل التعديلات المتفق عليها، ويُعتمد العمل بعد النسخة الأخيرة';
  static const String revisionNoteTooShort =
      'اكتب ما تريد تعديله بوضوح (${WorkRules.minRevisionNoteLength} أحرف على الأقل)';
  static const String revisionNoteTooLong =
      'الطلب طويل، الحد الأقصى ${WorkRules.maxRevisionNoteLength} حرف';
  static const String lastRevisionNeedsPoints =
      'التعديل الأخير يحتاج نقطة واحدة على الأقل';
  static const String revisionPointInvalid =
      'كل نقطة بين ${WorkRules.minRevisionPointLength} و${WorkRules.maxRevisionPointLength} حرفًا';
  static const String tooManyPoints =
      'الحد الأقصى ${WorkRules.maxRevisionPoints} نقاط';
  static const String paymentNotHeld =
      'لا يمكن اعتماد العمل لأن قيمة الفرصة غير محجوزة';

  // -- Disputing a revision request (the Seeker) --
  static const String disputeReasonRequired = 'اختر سبب الاعتراض';
  static const String disputeNoteRequired =
      'اشرح سبب اعتراضك ليفهمه فريق الإدارة';
  static const String disputeNoteSpacesOnly =
      'سبب الاعتراض لا يمكن أن يحتوي على مسافات فقط';
  static const String disputeNoteTooShort =
      'اشرح السبب بوضوح (${WorkRules.minDisputeNoteLength} أحرف على الأقل)';
  static const String disputeNoteTooLong =
      'الشرح طويل، الحد الأقصى ${WorkRules.maxDisputeNoteLength} حرف';
  static const String noRevisionToDispute =
      'لا يوجد طلب تعديل يمكن الاعتراض عليه الآن';
  static const String alreadyDisputed =
      'سبق الاعتراض على طلب التعديل هذا، ولا يمكن الاعتراض عليه مرة أخرى';
  static const String disputeWindowPassed =
      'انتهت مدة الاعتراض (${WorkRules.disputeWindowHours} ساعة من وصول طلب التعديل)';
  // Why «الاعتراض على طلب التعديل» is greyed out (under the button).
  static const String disputeUnderReview =
      'اعتراضك على طلب التعديل قيد مراجعة الإدارة';
  static const String disputeDecided =
      'تم البت في اعتراضك على طلب التعديل هذا';
  static const String disputeOpen =
      'اعتراضك على طلب التعديل قيد مراجعة الإدارة، ولا يمكن رفع نسخة حتى يصدر القرار';

  // -- Files after approval --
  static const String filesLocked =
      'الملفات الأصلية مقفلة، وتُفتح فور اعتماد العمل';
}

/// What a delivery led to.
class WorkSubmitResult {
  const WorkSubmitResult({required this.version, required this.approved});

  final int version;

  /// The last version after the last revision: approved by itself.
  final bool approved;
}

/// What a revision request led to.
class RevisionResult {
  const RevisionResult({required this.revisionsUsed, this.extendedTo});

  final int revisionsUsed;

  /// Set when the deadline was extended because the request came late.
  final DateTime? extendedTo;
}

/// The work after acceptance: delivering versions, asking for revisions,
/// approving (by the Provider or by itself), and missed deadlines.
///
/// Every change is one Firestore transaction together with what follows
/// from it (the chat closing or opening, the money moving to the wallet,
/// the notification), so nothing is ever half done.
///
/// There is no server job (Cloud Functions needs the paid plan), so the
/// changes that depend only on time -- approval after
/// [WorkRules.reviewWindow] and failure after the deadline -- are written
/// by whichever side opens the app first ([settle]). The Firestore rules
/// check the time against the server clock, so neither side can do them
/// early.
class WorkService {
  WorkService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static const Duration _timeout = Duration(seconds: 20);
  static const Duration _uploadTimeout = Duration(seconds: 90);

  /// Time-based changes wait this much longer than the rules require, so
  /// a phone whose clock runs a little fast is never refused.
  static const Duration _clockMargin = Duration(minutes: 2);

  CollectionReference<Map<String, dynamic>> get _applications =>
      _firestore.collection('applications');

  CollectionReference<Map<String, dynamic>> get _opportunities =>
      _firestore.collection('opportunities');

  String? get currentUserId => _auth.currentUser?.uid;

  // ---------------------------------------------------------------
  // Reading
  // ---------------------------------------------------------------

  /// One application, live.
  Stream<SeekerApplicationModel?> watchApplication(String applicationId) {
    return _applications.doc(applicationId).snapshots().map((snapshot) {
      final data = snapshot.data();
      return data == null
          ? null
          : SeekerApplicationModel.fromMap(data, snapshot.id);
    });
  }

  /// One application, from the server when possible.
  Future<SeekerApplicationModel?> getApplication(String applicationId) {
    return _guard(() async {
      final snapshot = await _readFresh(_applications.doc(applicationId));
      final data = snapshot.data();
      return data == null
          ? null
          : SeekerApplicationModel.fromMap(data, snapshot.id);
    });
  }

  /// Every delivered version, newest first.
  Future<List<WorkSubmission>> getSubmissions(String applicationId) {
    return _guard(() async {
      final snapshot = await _applications
          .doc(applicationId)
          .collection(WorkSubmission.collection)
          .get()
          .timeout(_timeout);
      final list = snapshot.docs
          .map((doc) => WorkSubmission.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) => b.version.compareTo(a.version));
      return list;
    });
  }

  /// The links and original images of [version]. The Seeker can always
  /// read their own; the Provider only after approval -- before that the
  /// rules refuse and this throws [WorkMessages.filesLocked].
  Future<WorkOriginals> getOriginals({
    required String applicationId,
    required int version,
    required int imageCount,
  }) {
    return _guard(() async {
      final originals = _applications
          .doc(applicationId)
          .collection(WorkOriginals.collection);
      try {
        final linksDoc = await originals
            .doc(WorkOriginals.linksDocId(version))
            .get()
            .timeout(_timeout);
        final links = linksDoc.data()?['links'];

        final images = <Uint8List>[];
        for (var i = 0; i < imageCount; i++) {
          final imageDoc = await originals
              .doc(WorkOriginals.imageDocId(version, i))
              .get()
              .timeout(_timeout);
          final data = imageDoc.data()?['data'];
          if (data is String) {
            try {
              images.add(base64Decode(data));
            } catch (_) {
              // Skip an unreadable image, keep the rest.
            }
          }
        }

        return WorkOriginals(
          version: version,
          links: links is List ? links.whereType<String>().toList() : const [],
          images: images,
        );
      } on FirebaseException catch (e) {
        if (e.code == 'permission-denied') {
          throw const WorkException(WorkMessages.filesLocked);
        }
        rethrow;
      }
    });
  }

  // ---------------------------------------------------------------
  // The Seeker delivers
  // ---------------------------------------------------------------

  /// Checks a delivery before anything is uploaded. Returns the Arabic
  /// reason it can't be sent, or null.
  static String? validateDelivery(WorkDelivery delivery) {
    if (delivery.isEmpty) return WorkMessages.deliveryEmpty;
    if (delivery.originals.length > WorkRules.maxImages) {
      return WorkMessages.tooManyImages;
    }
    if (delivery.links.length > WorkRules.maxLinks) {
      return WorkMessages.tooManyLinks;
    }
    for (final image in delivery.originals) {
      if (image.lengthInBytes > WorkRules.maxImageBytes) {
        return WorkMessages.imageTooLarge;
      }
    }
    for (final link in delivery.links) {
      if (!isValidLink(link)) return WorkMessages.invalidLink;
    }
    if (delivery.note.trim().length > WorkRules.maxNoteLength) {
      return WorkMessages.noteTooLong;
    }
    if (delivery.previews.length != delivery.originals.length) {
      return WorkMessages.imageUnreadable;
    }
    return null;
  }

  static bool isValidLink(String link) {
    final uri = Uri.tryParse(link.trim());
    return uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.contains('.');
  }

  /// Uploads the next version. The chat closes with it (it opens again
  /// only if a revision is asked for). If this is the version after the
  /// last revision, the work is approved in the same transaction and the
  /// money moves to the Seeker's wallet.
  Future<WorkSubmitResult> submitWork({
    required String applicationId,
    required WorkDelivery delivery,
  }) {
    return _guard(() async {
      final uid = _requireUid();

      final problem = validateDelivery(delivery);
      if (problem != null) throw WorkException(problem);

      final applicationRef = _applications.doc(applicationId);

      return _firestore
          .runTransaction<WorkSubmitResult>((transaction) async {
            final applicationSnapshot = await transaction.get(applicationRef);
            final data = applicationSnapshot.data();
            if (data == null) {
              throw const WorkException(WorkMessages.applicationGone);
            }
            final application = SeekerApplicationModel.fromMap(
              data,
              applicationSnapshot.id,
            );
            if (application.seekerId != uid) {
              throw const WorkException(WorkMessages.notYourApplication);
            }
            if (!application.isAccepted) {
              throw const WorkException(WorkMessages.notAccepted);
            }

            final opportunityRef = _opportunities.doc(
              application.opportunityId,
            );
            final opportunitySnapshot = await transaction.get(opportunityRef);
            final opportunity = opportunitySnapshot.data();
            if (opportunity == null) {
              throw const WorkException(WorkMessages.opportunityGone);
            }

            switch (application.storedStage) {
              case WorkStage.submitted:
                throw const WorkException(WorkMessages.alreadyWaitingReview);
              case WorkStage.approved:
                throw const WorkException(WorkMessages.alreadyApproved);
              case WorkStage.failed:
                throw const WorkException(WorkMessages.deadlinePassed);
            }
            if (application.isDisputeOpen) {
              throw const WorkException(WorkMessages.disputeOpen);
            }

            final due = application.dueOr(_readTime(opportunity, 'deadline'));
            if (due != null && DateTime.now().isAfter(due)) {
              throw const WorkException(WorkMessages.deadlinePassed);
            }

            // From the stored field (the rules count the same way); an
            // application delivered before versions existed has none.
            final storedVersion = data['version'];
            final version =
                (storedVersion is num ? storedVersion.toInt() : 0) + 1;
            final isFinal = application.nextDeliveryIsFinal;

            final paymentRef = _firestore
                .collection('payments')
                .doc(applicationId);
            PaymentModel? payment;
            if (isFinal) {
              final paymentSnapshot = await transaction.get(paymentRef);
              final paymentData = paymentSnapshot.data();
              payment = paymentData == null
                  ? null
                  : PaymentModel.fromMap(paymentData, paymentSnapshot.id);
            }

            final chatRef = _chatRef(application);
            final chatSnapshot = await transaction.get(chatRef);

            // -- Writes --
            final submissions = applicationRef.collection(
              WorkSubmission.collection,
            );
            final originals = applicationRef.collection(
              WorkOriginals.collection,
            );

            transaction.set(submissions.doc('$version'), {
              'version': version,
              'note': delivery.note.trim(),
              'previews': delivery.previews.map(base64Encode).toList(),
              'linkCount': delivery.links.length,
              'imageCount': delivery.originals.length,
              'isFinal': isFinal,
              'submittedAt': FieldValue.serverTimestamp(),
            });

            transaction.set(originals.doc(WorkOriginals.linksDocId(version)), {
              'version': version,
              'links': delivery.links.map((l) => l.trim()).toList(),
              'imageCount': delivery.originals.length,
            });

            for (var i = 0; i < delivery.originals.length; i++) {
              transaction.set(
                originals.doc(WorkOriginals.imageDocId(version, i)),
                {
                  'version': version,
                  'index': i,
                  'data': base64Encode(delivery.originals[i]),
                },
              );
            }

            transaction.update(applicationRef, {
              'workStage': isFinal ? WorkStage.approved : WorkStage.submitted,
              'version': version,
              'submittedAt': FieldValue.serverTimestamp(),
              if (isFinal) ...{
                'workApproved': true,
                'approvedAt': FieldValue.serverTimestamp(),
                'autoApproved': true,
                'approvalReason': ApprovalReason.revisionsExhausted,
              },
            });

            if (chatSnapshot.exists) {
              transaction.update(chatRef, {
                'isClosed': true,
                'closedReason': isFinal
                    ? ChatModel.closedFinished
                    : ChatModel.closedSubmitted,
                'updatedAt': FieldValue.serverTimestamp(),
              });
            }

            final providerId = _providerOf(application, opportunity);
            final title = _readString(opportunity, 'title');

            if (isFinal) {
              _writeCompletion(
                transaction: transaction,
                opportunityRef: opportunityRef,
                opportunity: opportunity,
                payment: payment,
              );
              transaction.set(
                _newNotification(),
                NotificationService.workEvent(
                  userId: providerId,
                  applicationId: applicationId,
                  type: NotificationService.typeWorkAutoApproved,
                  title: 'اعتُمد العمل تلقائيًا',
                  body:
                      '«$title»: وصلت النسخة الأخيرة بعد استنفاد التعديلات '
                      'المتفق عليها، فاعتُمد العمل وفُتحت الملفات الأصلية.',
                ),
              );
            } else {
              final reviewBy = WorkRules.autoApprovalAt(DateTime.now());
              transaction.set(
                _newNotification(),
                NotificationService.workEvent(
                  userId: providerId,
                  applicationId: applicationId,
                  type: NotificationService.typeWorkSubmitted,
                  title: 'وصل تسليم جديد',
                  body:
                      '«$title»: وصلت ${WorkLabels.version(version)}. '
                      'راجعها قبل ${_formatDate(reviewBy)}، وبعدها يُعتمد '
                      'العمل تلقائيًا.',
                ),
              );
            }

            return WorkSubmitResult(version: version, approved: isFinal);
          })
          // Up to six full images go up with it: more time than a click.
          .timeout(_uploadTimeout);
    });
  }

  // ---------------------------------------------------------------
  // The Provider decides
  // ---------------------------------------------------------------

  /// Checks a revision request. [points] are used for the last allowed
  /// revision (a numbered list), [note] for the others.
  static String? validateRevision({
    required bool isLast,
    required String note,
    required List<String> points,
  }) {
    if (isLast) {
      final cleaned = points.map((p) => p.trim()).where((p) => p.isNotEmpty);
      if (cleaned.isEmpty) return WorkMessages.lastRevisionNeedsPoints;
      if (cleaned.length > WorkRules.maxRevisionPoints) {
        return WorkMessages.tooManyPoints;
      }
      for (final point in cleaned) {
        if (point.length < WorkRules.minRevisionPointLength ||
            point.length > WorkRules.maxRevisionPointLength) {
          return WorkMessages.revisionPointInvalid;
        }
      }
      return null;
    }
    final text = note.trim();
    if (text.length < WorkRules.minRevisionNoteLength) {
      return WorkMessages.revisionNoteTooShort;
    }
    if (text.length > WorkRules.maxRevisionNoteLength) {
      return WorkMessages.revisionNoteTooLong;
    }
    return null;
  }

  /// Asks for a revision of the delivered version. In one transaction:
  /// the stage becomes «مطلوب تعديل», the chat opens again with the
  /// request as a message, the Seeker is notified, and -- if less than
  /// [WorkRules.extensionThreshold] is left -- the deadline is extended.
  Future<RevisionResult> requestRevision({
    required String applicationId,
    String note = '',
    List<String> points = const [],
  }) {
    return _guard(() async {
      final uid = _requireUid();

      // The chat must exist to carry the request; it normally does
      // since the acceptance. Best effort: the request is valid without.
      final before = await getApplication(applicationId);
      if (before == null) {
        throw const WorkException(WorkMessages.applicationGone);
      }
      try {
        await ChatService(firestore: _firestore, auth: _auth)
            .getOrCreateOpportunityChat(
              opportunityId: before.opportunityId,
              seekerId: before.seekerId,
            );
      } catch (_) {}

      final applicationRef = _applications.doc(applicationId);

      return _firestore
          .runTransaction<RevisionResult>((transaction) async {
            final applicationSnapshot = await transaction.get(applicationRef);
            final data = applicationSnapshot.data();
            if (data == null) {
              throw const WorkException(WorkMessages.applicationGone);
            }
            final application = SeekerApplicationModel.fromMap(
              data,
              applicationSnapshot.id,
            );

            final opportunityRef = _opportunities.doc(
              application.opportunityId,
            );
            final opportunitySnapshot = await transaction.get(opportunityRef);
            final opportunity = opportunitySnapshot.data();
            if (opportunity == null) {
              throw const WorkException(WorkMessages.opportunityGone);
            }
            if (_providerOf(application, opportunity) != uid) {
              throw const WorkException(WorkMessages.notYourOpportunity);
            }
            if (!application.isAccepted ||
                application.storedStage != WorkStage.submitted) {
              throw const WorkException(WorkMessages.nothingToReview);
            }

            final now = DateTime.now();
            final submittedAt = application.submittedAt;
            if (submittedAt != null &&
                now.isAfter(WorkRules.autoApprovalAt(submittedAt))) {
              throw const WorkException(WorkMessages.reviewWindowPassed);
            }

            final used = application.revisionsUsed + 1;
            if (used > application.maxRevisions) {
              throw const WorkException(WorkMessages.noRevisionsLeft);
            }
            final isLast = used >= application.maxRevisions;

            final problem = validateRevision(
              isLast: isLast,
              note: note,
              points: points,
            );
            if (problem != null) throw WorkException(problem);

            final cleanedPoints = isLast
                ? points
                      .map((p) => p.trim())
                      .where((p) => p.isNotEmpty)
                      .toList()
                : <String>[];
            final text = isLast
                ? [
                    for (var i = 0; i < cleanedPoints.length; i++)
                      '${i + 1}. ${cleanedPoints[i]}',
                  ].join('\n')
                : note.trim();

            final chatRef = _chatRef(application);
            final chatSnapshot = await transaction.get(chatRef);

            final currentDue =
                application.dueOr(_readTime(opportunity, 'deadline')) ?? now;
            final newDue = WorkRules.dueAfterRevision(
              currentDue: currentDue,
              now: now,
            );
            final extended = newDue != currentDue;

            // -- Writes --
            transaction.update(applicationRef, {
              'workStage': WorkStage.revision,
              'revisionsUsed': used,
              'revisionNote': text,
              'revisionPoints': cleanedPoints,
              'revisionRequestedAt': FieldValue.serverTimestamp(),
              if (extended) ...{
                'dueAt': Timestamp.fromDate(newDue),
                'extendedAt': FieldValue.serverTimestamp(),
              },
            });

            if (chatSnapshot.exists) {
              final chat = ChatModel.fromDoc(chatSnapshot);
              // The Provider's words go to the chat as an ordinary
              // message, with no header.
              var message = text;
              if (message.length > 1000) {
                message = '${message.substring(0, 997)}...';
              }
              transaction.set(chatRef.collection('messages').doc(), {
                'senderId': uid,
                'text': message,
                'type': 'text',
                'createdAt': FieldValue.serverTimestamp(),
              });
              transaction.update(chatRef, {
                'isClosed': false,
                'closedReason': '',
                'lastMessageText': message,
                'lastMessageSenderId': uid,
                'lastMessageAt': FieldValue.serverTimestamp(),
                'updatedAt': FieldValue.serverTimestamp(),
                'unreadCounts.${chat.seekerId}': FieldValue.increment(1),
                'unreadCounts.$uid': 0,
              });
            }

            final title = _readString(opportunity, 'title');
            transaction.set(
              _newNotification(),
              NotificationService.workEvent(
                userId: application.seekerId,
                applicationId: applicationId,
                type: NotificationService.typeRevisionRequested,
                title: isLast ? 'مطلوب التعديل الأخير' : 'مطلوب تعديل',
                body:
                    '«$title»: طلب مقدم الفرصة تعديلًا، وتفاصيله في المحادثة'
                    '${isLast ? '، وبعد النسخة القادمة يُعتمد العمل تلقائيًا' : ''}.',
              ),
            );

            if (extended) {
              final body =
                  '«$title»: طُلب التعديل قرب الموعد، فمُدّد موعد التسليم '
                  '${WorkRules.extensionLength.inHours} ساعة حتى ${_formatDateTime(newDue)}.';
              for (final userId in {application.seekerId, uid}) {
                transaction.set(
                  _newNotification(),
                  NotificationService.workEvent(
                    userId: userId,
                    applicationId: applicationId,
                    type: NotificationService.typeDeadlineExtended,
                    title: 'تم تمديد موعد التسليم',
                    body: body,
                  ),
                );
              }
            }

            return RevisionResult(
              revisionsUsed: used,
              extendedTo: extended ? newDue : null,
            );
          })
          .timeout(_timeout);
    });
  }

  /// The Provider approves the delivered version: the files open, the
  /// chat closes for good, the opportunity is completed and the held
  /// money moves to the Seeker's wallet -- all in one transaction.
  Future<void> approveByProvider({required String applicationId}) {
    return _guard(() async {
      final uid = _requireUid();
      await _approve(
        applicationId: applicationId,
        reason: ApprovalReason.provider,
        check: (application, opportunity) {
          if (_providerOf(application, opportunity) != uid) {
            throw const WorkException(WorkMessages.notYourOpportunity);
          }
        },
      );
    });
  }

  // ---------------------------------------------------------------
  // The Seeker disputes a revision request
  // ---------------------------------------------------------------

  /// Checks a dispute before it is sent. Returns the Arabic reason it
  /// can't be sent, or null. The note is required whatever the reason:
  /// it is what the Admin reads.
  static String? validateDispute({
    required String? reason,
    required String note,
  }) {
    if (reason == null || !DisputeReason.values.contains(reason)) {
      return WorkMessages.disputeReasonRequired;
    }
    return validateDisputeNote(note);
  }

  /// Why the Seeker can't dispute the current revision request right
  /// now (the button is shown greyed out with this under it), or null
  /// when they can.
  static String? disputeUnavailableReason(
    SeekerApplicationModel application, {
    DateTime? now,
  }) {
    if (application.isDisputeOpen) return WorkMessages.disputeUnderReview;
    if (application.currentRevisionDisputed) {
      return WorkMessages.disputeDecided;
    }
    if (!application.canDisputeAt(now ?? DateTime.now())) {
      return WorkMessages.disputeWindowPassed;
    }
    return null;
  }

  /// The dispute note on its own (also shown under the field).
  static String? validateDisputeNote(String? note) {
    final required = FieldValidators.validateRequiredText(
      note,
      emptyMessage: WorkMessages.disputeNoteRequired,
      spacesOnlyMessage: WorkMessages.disputeNoteSpacesOnly,
    );
    if (required != null) return required;
    final text = note!.trim();
    if (text.length < WorkRules.minDisputeNoteLength) {
      return WorkMessages.disputeNoteTooShort;
    }
    if (text.length > WorkRules.maxDisputeNoteLength) {
      return WorkMessages.disputeNoteTooLong;
    }
    return null;
  }

  /// The Seeker disputes the current revision request. In one
  /// transaction: the dispute is saved as open (the application shows
  /// «معلّق» and its deadline stops running), the time left is kept so
  /// it can be given back, and the Provider is notified. The Admin
  /// decides it from «الاعتراضات».
  Future<void> openDispute({
    required String applicationId,
    required String reason,
    required String note,
  }) {
    return _guard(() async {
      final uid = _requireUid();

      final problem = validateDispute(reason: reason, note: note);
      if (problem != null) throw WorkException(problem);

      final applicationRef = _applications.doc(applicationId);

      await _firestore
          .runTransaction((transaction) async {
            final applicationSnapshot = await transaction.get(applicationRef);
            final data = applicationSnapshot.data();
            if (data == null) {
              throw const WorkException(WorkMessages.applicationGone);
            }
            final application = SeekerApplicationModel.fromMap(
              data,
              applicationSnapshot.id,
            );
            if (application.seekerId != uid) {
              throw const WorkException(WorkMessages.notYourApplication);
            }
            if (!application.isAccepted) {
              throw const WorkException(WorkMessages.notAccepted);
            }

            final opportunityRef = _opportunities.doc(
              application.opportunityId,
            );
            final opportunitySnapshot = await transaction.get(opportunityRef);
            final opportunity = opportunitySnapshot.data();
            if (opportunity == null) {
              throw const WorkException(WorkMessages.opportunityGone);
            }

            switch (application.storedStage) {
              case WorkStage.approved:
                throw const WorkException(WorkMessages.alreadyApproved);
              case WorkStage.failed:
                throw const WorkException(WorkMessages.deadlinePassed);
            }
            if (application.isDisputeOpen) {
              throw const WorkException(WorkMessages.disputeOpen);
            }
            if (application.storedStage != WorkStage.revision ||
                application.revisionsUsed == 0) {
              throw const WorkException(WorkMessages.noRevisionToDispute);
            }
            if (application.currentRevisionDisputed) {
              throw const WorkException(WorkMessages.alreadyDisputed);
            }

            final now = DateTime.now();
            if (!application.canDisputeAt(now)) {
              throw const WorkException(WorkMessages.disputeWindowPassed);
            }
            final due = application.dueOr(_readTime(opportunity, 'deadline'));
            if (due != null && now.isAfter(due)) {
              throw const WorkException(WorkMessages.deadlinePassed);
            }
            final left = due == null ? 0 : due.difference(now).inSeconds;
            final secondsLeft = left < 0 ? 0 : left;

            // The chat closes while the Admin reviews (reads come before
            // the writes in a transaction).
            final chatRef = _chatRef(application);
            final chatSnapshot = await transaction.get(chatRef);

            // -- Writes --
            transaction.update(applicationRef, {
              'disputeStatus': DisputeStatus.open,
              'disputeReason': reason,
              'disputeNote': note.trim(),
              'disputeRevision': application.revisionsUsed,
              'disputeRevisionNote': application.revisionNote,
              'disputeOpenedAt': FieldValue.serverTimestamp(),
              'disputeSecondsLeft': secondsLeft,
              'disputeDecidedAt': null,
              'disputeDecidedBy': '',
              'disputeAdminNote': '',
            });

            if (chatSnapshot.exists) {
              transaction.update(chatRef, {
                'isClosed': true,
                'closedReason': ChatModel.closedDisputed,
                'updatedAt': FieldValue.serverTimestamp(),
              });
            }

            final title = _readString(opportunity, 'title');
            transaction.set(
              _newNotification(),
              NotificationService.workEvent(
                userId: _providerOf(application, opportunity),
                applicationId: applicationId,
                type: NotificationService.typeDisputeOpened,
                title: 'اعتراض على طلب التعديل',
                body:
                    '«$title»: اعترض الباحث على طلب التعديل '
                    '(${WorkLabels.disputeReason(reason)}). الطلب معلّق '
                    'والموعد متوقف حتى تقرر الإدارة.',
              ),
            );
          })
          .timeout(_timeout);
    });
  }

  // ---------------------------------------------------------------
  // Time-based changes (either side, whoever opens the app first)
  // ---------------------------------------------------------------

  /// Brings the stored stage up to date with the clock and returns the
  /// application as it is now:
  ///   - a delivery not reviewed within [WorkRules.reviewWindow] is
  ///     approved (the money moves to the wallet);
  ///   - a deadline passed with nothing delivered is a failure (the
  ///     opportunity becomes «غير مكتملة» and the chat closes). The
  ///     Provider's phone then refunds the payment.
  ///
  /// Best effort: on any error the application is returned as read.
  Future<SeekerApplicationModel?> settle(String applicationId) async {
    final uid = currentUserId;
    if (uid == null) return null;

    SeekerApplicationModel? application;
    try {
      application = await getApplication(applicationId);
    } catch (_) {
      return null;
    }
    if (application == null || !application.isAccepted) return application;

    try {
      final opportunitySnapshot = await _opportunities
          .doc(application.opportunityId)
          .get()
          .timeout(_timeout);
      final deadline = _readTime(
        opportunitySnapshot.data() ?? const {},
        'deadline',
      );
      final stage = application.stageAt(
        opportunityDeadline: deadline,
        now: DateTime.now().subtract(_clockMargin),
      );

      if (stage == WorkStage.approved &&
          application.storedStage == WorkStage.submitted) {
        await _approve(
          applicationId: applicationId,
          reason: ApprovalReason.noReview,
        );
      } else if (stage == WorkStage.failed &&
          WorkStage.canSubmit(application.storedStage)) {
        await _markFailed(applicationId);
      }

      // The Provider gets the money back once the work failed.
      final latest = await getApplication(applicationId);
      if (latest != null &&
          latest.storedStage == WorkStage.failed &&
          _isProviderOf(latest, opportunitySnapshot.data(), uid)) {
        await _refundIfHeld(applicationId);
      }
      return latest ?? application;
    } catch (_) {
      return application;
    }
  }

  /// [settle] for several applications, one after the other (lists).
  Future<void> settleAll(Iterable<String> applicationIds) async {
    for (final id in applicationIds) {
      await settle(id);
    }
  }

  // ---------------------------------------------------------------
  // Shared writes
  // ---------------------------------------------------------------

  Future<void> _approve({
    required String applicationId,
    required String reason,
    void Function(
      SeekerApplicationModel application,
      Map<String, dynamic> opportunity,
    )?
    check,
  }) async {
    final uid = _requireUid();
    final applicationRef = _applications.doc(applicationId);

    await _firestore
        .runTransaction((transaction) async {
          final applicationSnapshot = await transaction.get(applicationRef);
          final data = applicationSnapshot.data();
          if (data == null) {
            throw const WorkException(WorkMessages.applicationGone);
          }
          final application = SeekerApplicationModel.fromMap(
            data,
            applicationSnapshot.id,
          );

          final opportunityRef = _opportunities.doc(application.opportunityId);
          final opportunitySnapshot = await transaction.get(opportunityRef);
          final opportunity = opportunitySnapshot.data();
          if (opportunity == null) {
            throw const WorkException(WorkMessages.opportunityGone);
          }

          check?.call(application, opportunity);

          final providerId = _providerOf(application, opportunity);
          if (uid != providerId && uid != application.seekerId) {
            throw const WorkException(WorkMessages.noPermission);
          }
          if (application.storedStage == WorkStage.approved ||
              application.workApproved) {
            throw const WorkException(WorkMessages.alreadyApproved);
          }
          if (!application.isAccepted ||
              application.storedStage != WorkStage.submitted) {
            throw const WorkException(WorkMessages.nothingToReview);
          }

          final now = DateTime.now();
          final submittedAt = application.submittedAt;
          var finalReason = reason;
          if (reason == ApprovalReason.noReview) {
            if (submittedAt == null ||
                !now
                    .subtract(_clockMargin)
                    .isAfter(WorkRules.autoApprovalAt(submittedAt))) {
              // Not yet: nothing to do.
              return;
            }
          } else if (submittedAt != null &&
              now
                  .subtract(_clockMargin)
                  .isAfter(WorkRules.autoApprovalAt(submittedAt))) {
            // The Provider pressed approve after the window: it is the
            // automatic approval that applies.
            finalReason = ApprovalReason.noReview;
          }

          final paymentRef = _firestore
              .collection('payments')
              .doc(applicationId);
          final paymentSnapshot = await transaction.get(paymentRef);
          final paymentData = paymentSnapshot.data();
          final payment = paymentData == null
              ? null
              : PaymentModel.fromMap(paymentData, paymentSnapshot.id);
          if (payment != null && payment.status != PaymentStatus.paid) {
            throw const WorkException(WorkMessages.paymentNotHeld);
          }

          final chatRef = _chatRef(application);
          final chatSnapshot = await transaction.get(chatRef);

          // -- Writes --
          final automatic = finalReason != ApprovalReason.provider;
          transaction.update(applicationRef, {
            'workStage': WorkStage.approved,
            'workApproved': true,
            'approvedAt': FieldValue.serverTimestamp(),
            'autoApproved': automatic,
            'approvalReason': finalReason,
          });

          if (chatSnapshot.exists) {
            transaction.update(chatRef, {
              'isClosed': true,
              'closedReason': ChatModel.closedFinished,
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }

          _writeCompletion(
            transaction: transaction,
            opportunityRef: opportunityRef,
            opportunity: opportunity,
            payment: payment,
          );

          final title = _readString(opportunity, 'title');
          if (automatic) {
            transaction.set(
              _newNotification(),
              NotificationService.workEvent(
                userId: providerId,
                applicationId: applicationId,
                type: NotificationService.typeWorkAutoApproved,
                title: 'اعتُمد العمل تلقائيًا',
                body:
                    '«$title»: مرّت ${WorkRules.reviewWindow.inDays} أيام على '
                    'التسليم دون مراجعة، فاعتُمد العمل وفُتحت الملفات الأصلية.',
              ),
            );
          }
          if (payment == null) {
            // With a payment, the Seeker hears about it from the release
            // («وصلتك دفعة جديدة»).
            transaction.set(
              _newNotification(),
              NotificationService.workEvent(
                userId: application.seekerId,
                applicationId: applicationId,
                type: NotificationService.typeWorkApproved,
                title: 'تم اعتماد عملك',
                body: '«$title»: اعتُمد العمل واكتملت الفرصة.',
              ),
            );
          }
        })
        .timeout(_timeout);
  }

  /// The opportunity is completed and the held money released.
  void _writeCompletion({
    required Transaction transaction,
    required DocumentReference<Map<String, dynamic>> opportunityRef,
    required Map<String, dynamic> opportunity,
    required PaymentModel? payment,
  }) {
    if (opportunity['status'] != 'completed') {
      transaction.update(opportunityRef, {'status': 'completed'});
    }
    if (payment != null && payment.status == PaymentStatus.paid) {
      PaymentService.writeRelease(
        transaction: transaction,
        firestore: _firestore,
        payment: payment,
      );
    }
  }

  /// The deadline passed with nothing delivered.
  Future<void> _markFailed(String applicationId) async {
    final applicationRef = _applications.doc(applicationId);

    await _firestore
        .runTransaction((transaction) async {
          final applicationSnapshot = await transaction.get(applicationRef);
          final data = applicationSnapshot.data();
          if (data == null) return;
          final application = SeekerApplicationModel.fromMap(
            data,
            applicationSnapshot.id,
          );
          if (!application.isAccepted ||
              !WorkStage.canSubmit(application.storedStage)) {
            return;
          }
          // The deadline is paused while a dispute is open.
          if (application.isDisputeOpen) return;

          final opportunityRef = _opportunities.doc(application.opportunityId);
          final opportunitySnapshot = await transaction.get(opportunityRef);
          final opportunity = opportunitySnapshot.data();
          if (opportunity == null) return;

          final due = application.dueOr(_readTime(opportunity, 'deadline'));
          if (due == null ||
              !DateTime.now().subtract(_clockMargin).isAfter(due)) {
            return;
          }

          final chatRef = _chatRef(application);
          final chatSnapshot = await transaction.get(chatRef);

          transaction.update(applicationRef, {
            'workStage': WorkStage.failed,
            'failedAt': FieldValue.serverTimestamp(),
          });

          if (opportunity['status'] == 'inProgress') {
            transaction.update(opportunityRef, {'status': 'expired'});
          }

          if (chatSnapshot.exists) {
            transaction.update(chatRef, {
              'isClosed': true,
              'closedReason': ChatModel.closedFinished,
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }

          final title = _readString(opportunity, 'title');
          transaction.set(
            _newNotification(),
            NotificationService.workEvent(
              userId: application.seekerId,
              applicationId: applicationId,
              type: NotificationService.typeWorkFailed,
              title: 'انتهى موعد التسليم',
              body:
                  '«$title»: انتهى الموعد دون تسليم، فسُجّل إخفاق على حسابك. '
                  'عند ${WorkRules.failuresToSuspend} إخفاقات يتوقف الحساب.',
            ),
          );
          transaction.set(
            _newNotification(),
            NotificationService.workEvent(
              userId: _providerOf(application, opportunity),
              applicationId: applicationId,
              type: NotificationService.typeWorkNotDelivered,
              title: 'لم يُسلَّم العمل',
              body:
                  '«$title»: انتهى الموعد دون تسليم. يُعاد المبلغ كاملًا إلى '
                  'وسيلة الدفع، ويمكنك إعادة نشر الفرصة.',
            ),
          );
        })
        .timeout(_timeout);
  }

  Future<void> _refundIfHeld(String applicationId) async {
    try {
      final payments = PaymentService();
      final payment = await payments.getPayment(applicationId);
      if (payment == null || payment.status != PaymentStatus.paid) return;
      await payments.refundPayment(
        applicationId: applicationId,
        reason: PaymentService.refundReasonMissedDeadline,
      );
    } catch (_) {
      // Tried again the next time the Provider opens the opportunity.
    }
  }

  // ---------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------

  DocumentReference<Map<String, dynamic>> _chatRef(
    SeekerApplicationModel application,
  ) {
    return _firestore
        .collection(ChatModel.collection)
        .doc(
          ChatModel.opportunityChatId(
            opportunityId: application.opportunityId,
            seekerId: application.seekerId,
          ),
        );
  }

  DocumentReference<Map<String, dynamic>> _newNotification() =>
      _firestore.collection(NotificationService.collection).doc();

  static String _providerOf(
    SeekerApplicationModel application,
    Map<String, dynamic> opportunity,
  ) {
    if (application.providerId.isNotEmpty) return application.providerId;
    return _readString(opportunity, 'providerId');
  }

  static bool _isProviderOf(
    SeekerApplicationModel application,
    Map<String, dynamic>? opportunity,
    String uid,
  ) {
    if (application.providerId.isNotEmpty) {
      return application.providerId == uid;
    }
    return opportunity != null && opportunity['providerId'] == uid;
  }

  static String _readString(Map<String, dynamic> map, String key) {
    final value = map[key];
    return value is String ? value.trim() : '';
  }

  static DateTime? _readTime(Map<String, dynamic> map, String key) {
    final value = map[key];
    return value is Timestamp ? value.toDate() : null;
  }

  static String _formatDate(DateTime date) =>
      '${date.day}/${date.month}/${date.year}';

  static String _formatDateTime(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour < 12 ? 'ص' : 'م';
    return '${_formatDate(date)} $hour:$minute $period';
  }

  /// Reads from the server, falling back to the device's copy offline.
  Future<DocumentSnapshot<Map<String, dynamic>>> _readFresh(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    try {
      return await ref
          .get(const GetOptions(source: Source.server))
          .timeout(_timeout);
    } catch (_) {
      return ref.get().timeout(_timeout);
    }
  }

  String _requireUid() {
    final uid = currentUserId;
    if (uid == null) throw const WorkException(WorkMessages.sessionExpired);
    return uid;
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on WorkException {
      rethrow;
    } on PaymentException catch (e) {
      throw WorkException(e.message);
    } on FirebaseException catch (e) {
      throw WorkException(_messageFor(e.code));
    } on TimeoutException {
      throw const WorkException(WorkMessages.slowConnection);
    } catch (_) {
      throw const WorkException(WorkMessages.unexpected);
    }
  }

  static String _messageFor(String code) {
    switch (code) {
      case 'permission-denied':
        return WorkMessages.noPermission;
      case 'unauthenticated':
        return WorkMessages.sessionExpired;
      case 'unavailable':
      case 'network-request-failed':
        return WorkMessages.noConnection;
      case 'deadline-exceeded':
        return WorkMessages.slowConnection;
      case 'not-found':
        return WorkMessages.applicationGone;
      default:
        return WorkMessages.unexpected;
    }
  }

  /// Amount text for screens: 80000 -> «800 ريال».
  static String sar(int halalas) => '${PaymentHelpers.formatSar(halalas)} ريال';
}
