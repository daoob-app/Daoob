import 'package:cloud_firestore/cloud_firestore.dart';

import '../../work/work_rules.dart';

/// One application, `applications/{opportunityId}_{seekerId}`.
///
/// After acceptance the application also carries the work itself:
///   providerId      -- the opportunity owner (written at acceptance)
///   workStage       -- see WorkStage
///   dueAt           -- the deadline for the next delivery (the
///                      opportunity's deadline, extended by late revisions)
///   version         -- how many versions were delivered (0 at acceptance)
///   revisionsUsed / maxRevisions
///   submittedAt     -- the LAST delivery
///   revisionNote, revisionPoints, revisionRequestedAt -- the last request
///   workApproved, approvedAt, autoApproved, approvalReason
///   failedAt        -- the deadline passed with nothing delivered
///   excused         -- an Admin forgave this failure
///   dispute*        -- the Seeker's dispute of the last revision request
///                      (see DisputeStatus): status, reason, note, the
///                      request it is about, when it was opened, the time
///                      that was left then, and the Admin's decision
///
/// The delivered files are NOT here: each version is in
/// `applications/{id}/submissions/{version}` (watermarked previews, open
/// to both) and `applications/{id}/originals/...` (links and original
/// images, locked for the Provider until approval).
class SeekerApplicationModel {
  final String id;
  final String opportunityId;
  final String seekerId;
  final String providerId;
  final String status;
  final DateTime appliedAt;
  final bool serviceAgreementAccepted;

  /// Only on applications delivered before versions existed.
  final List<String> submittedLinks;
  final List<String> submittedImages; // Base64

  final DateTime? submittedAt;
  final String rejectionReason;
  final String rejectionNote;

  final String storedStage;
  final DateTime? dueAt;
  final int version;
  final int revisionsUsed;
  final int maxRevisions;
  final String revisionNote;
  final List<String> revisionPoints;
  final DateTime? revisionRequestedAt;
  final DateTime? extendedAt;

  /// Set when the work is approved.
  final bool workApproved;
  final DateTime? approvedAt;
  final bool autoApproved;
  final String approvalReason;

  final DateTime? failedAt;
  final bool excused;

  /// The dispute of a revision request ('' when there was none).
  final String disputeStatus;
  final String disputeReason;
  final String disputeNote;

  /// The revision number it is about ([revisionsUsed] at the time). One
  /// dispute per request: no new one while this equals [revisionsUsed].
  final int disputeRevision;

  /// The request text as it was when disputed (a later revision
  /// replaces [revisionNote]).
  final String disputeRevisionNote;
  final DateTime? disputeOpenedAt;

  /// What was left before the deadline when the dispute was opened. The
  /// Seeker gets it back (plus [WorkRules.disputeExtraTime]) if the Admin
  /// rejects the dispute.
  final int disputeSecondsLeft;
  final DateTime? disputeDecidedAt;
  final String disputeAdminNote;

  const SeekerApplicationModel({
    required this.id,
    required this.opportunityId,
    required this.seekerId,
    required this.status,
    required this.appliedAt,
    required this.serviceAgreementAccepted,
    this.providerId = '',
    this.submittedLinks = const [],
    this.submittedImages = const [],
    this.submittedAt,
    this.rejectionReason = '',
    this.rejectionNote = '',
    this.storedStage = WorkStage.working,
    this.dueAt,
    this.version = 0,
    this.revisionsUsed = 0,
    this.maxRevisions = WorkRules.defaultMaxRevisions,
    this.revisionNote = '',
    this.revisionPoints = const [],
    this.revisionRequestedAt,
    this.extendedAt,
    this.workApproved = false,
    this.approvedAt,
    this.autoApproved = false,
    this.approvalReason = '',
    this.failedAt,
    this.excused = false,
    this.disputeStatus = '',
    this.disputeReason = '',
    this.disputeNote = '',
    this.disputeRevision = 0,
    this.disputeRevisionNote = '',
    this.disputeOpenedAt,
    this.disputeSecondsLeft = 0,
    this.disputeDecidedAt,
    this.disputeAdminNote = '',
  });

  factory SeekerApplicationModel.fromMap(Map<String, dynamic> map, String id) {
    DateTime? readTime(String key) {
      final value = map[key];
      return value is Timestamp ? value.toDate() : null;
    }

    String readString(String key) {
      final value = map[key];
      return value is String ? value : '';
    }

    int readInt(String key, int fallback) {
      final value = map[key];
      return value is num ? value.toInt() : fallback;
    }

    List<String> readList(String key) {
      final value = map[key];
      return value is List ? value.whereType<String>().toList() : <String>[];
    }

    final links = readList('submittedLinks');
    final images = readList('submittedImages');
    final submittedAt = readTime('submittedAt');
    final approved = map['workApproved'] == true;

    // Applications accepted before workStage existed: worked out from
    // the old fields, so they keep working.
    var stage = readString('workStage');
    if (stage.isEmpty) {
      if (approved) {
        stage = WorkStage.approved;
      } else if (submittedAt != null) {
        stage = WorkStage.submitted;
      } else {
        stage = WorkStage.working;
      }
    }

    final legacyVersion =
        (submittedAt != null || links.isNotEmpty || images.isNotEmpty) ? 1 : 0;

    return SeekerApplicationModel(
      id: id,
      opportunityId: readString('opportunityId'),
      seekerId: readString('seekerId'),
      providerId: readString('providerId'),
      status: map['status'] is String ? map['status'] as String : 'pending',
      appliedAt: readTime('appliedAt') ?? DateTime.now(),
      serviceAgreementAccepted: map['serviceAgreementAccepted'] == true,
      submittedLinks: links,
      submittedImages: images,
      submittedAt: submittedAt,
      rejectionReason: readString('rejectionReason'),
      rejectionNote: readString('rejectionNote'),
      storedStage: stage,
      dueAt: readTime('dueAt'),
      version: readInt('version', legacyVersion),
      revisionsUsed: readInt('revisionsUsed', 0),
      // Capped at the current limit, so requests accepted while it was
      // 3 follow the new limit of 2 as well.
      maxRevisions: readInt(
        'maxRevisions',
        WorkRules.defaultMaxRevisions,
      ).clamp(WorkRules.minRevisions, WorkRules.maxRevisionsAllowed),
      revisionNote: readString('revisionNote'),
      revisionPoints: readList('revisionPoints'),
      revisionRequestedAt: readTime('revisionRequestedAt'),
      extendedAt: readTime('extendedAt'),
      workApproved: approved,
      approvedAt: readTime('approvedAt'),
      autoApproved: map['autoApproved'] == true,
      approvalReason: readString('approvalReason'),
      failedAt: readTime('failedAt'),
      excused: map['excused'] == true,
      disputeStatus: readString('disputeStatus'),
      disputeReason: readString('disputeReason'),
      disputeNote: readString('disputeNote'),
      disputeRevision: readInt('disputeRevision', 0),
      disputeRevisionNote: readString('disputeRevisionNote'),
      disputeOpenedAt: readTime('disputeOpenedAt'),
      disputeSecondsLeft: readInt('disputeSecondsLeft', 0),
      disputeDecidedAt: readTime('disputeDecidedAt'),
      disputeAdminNote: readString('disputeAdminNote'),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'opportunityId': opportunityId,
      'seekerId': seekerId,
      'status': status,
      'appliedAt': Timestamp.fromDate(appliedAt),
      'serviceAgreementAccepted': serviceAgreementAccepted,
    };
  }

  bool get isAccepted => status == 'accepted';

  /// Delivered at least once (any version, or the old single delivery).
  bool get hasSubmittedWork =>
      version > 0 || submittedLinks.isNotEmpty || submittedImages.isNotEmpty;

  /// An application delivered before versions existed: its files are on
  /// the application itself, unlocked.
  bool get isLegacyDelivery =>
      submittedLinks.isNotEmpty || submittedImages.isNotEmpty;

  /// The deadline for the next delivery: [dueAt], or the opportunity's
  /// deadline for applications accepted before dueAt existed.
  DateTime? dueOr(DateTime? opportunityDeadline) => dueAt ?? opportunityDeadline;

  /// The stage right now, worked out from the dates (see WorkClock).
  /// Only meaningful on an accepted application.
  String stageAt({DateTime? opportunityDeadline, DateTime? now}) {
    if (!isAccepted) return '';
    return WorkClock.effectiveStage(
      storedStage: storedStage,
      dueAt: dueOr(opportunityDeadline),
      submittedAt: submittedAt,
      now: now,
      paused: isDisputeOpen,
    );
  }

  int get revisionsLeft =>
      (maxRevisions - revisionsUsed).clamp(0, WorkRules.maxRevisionsAllowed);

  /// A dispute is waiting for the Admin (the deadline is paused).
  bool get isDisputeOpen => disputeStatus == DisputeStatus.open;

  /// There is a dispute, decided or not.
  bool get hasDispute => disputeStatus.isNotEmpty;

  /// The current revision request was already disputed.
  bool get currentRevisionDisputed =>
      hasDispute && disputeRevision == revisionsUsed;

  /// The last moment the current revision request can be disputed.
  DateTime? get disputeAllowedUntil {
    final requestedAt = revisionRequestedAt;
    return requestedAt?.add(WorkRules.disputeWindow);
  }

  /// The Seeker can dispute the current revision request now: one was
  /// asked for, it was not disputed yet, and it is within
  /// [WorkRules.disputeWindow]. (The service checks the deadline too.)
  bool canDisputeAt(DateTime now) {
    final until = disputeAllowedUntil;
    return isAccepted &&
        storedStage == WorkStage.revision &&
        revisionsUsed > 0 &&
        !currentRevisionDisputed &&
        until != null &&
        now.isBefore(until);
  }

  /// The next delivery approves the work by itself (the last revision
  /// was used).
  bool get nextDeliveryIsFinal =>
      storedStage == WorkStage.revision && revisionsUsed >= maxRevisions;

  /// The revision being asked for now is the last one allowed.
  bool get nextRevisionIsLast => revisionsUsed + 1 >= maxRevisions;

  /// The failure counts against the Seeker (not forgiven by an Admin).
  bool countsAsFailure({DateTime? opportunityDeadline, DateTime? now}) =>
      !excused &&
      stageAt(opportunityDeadline: opportunityDeadline, now: now) ==
          WorkStage.failed;
}
