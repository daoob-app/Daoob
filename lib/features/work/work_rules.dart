import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// The stages an ACCEPTED application goes through. Stored in
/// `applications/{id}.workStage`. The application's `status` stays
/// 'accepted' the whole time (the chat, the payment and older screens
/// all key off it); the stage says where the work is.
///
///   working   -> accepted, nothing delivered yet
///   submitted -> a version was delivered, waiting for the Provider
///   revision  -> the Provider asked for changes, the Seeker is working
///   approved  -> approved (by the Provider, or automatically)
///   failed    -> the deadline passed with nothing delivered
class WorkStage {
  WorkStage._();

  static const String working = 'working';
  static const String submitted = 'submitted';
  static const String revision = 'revision';
  static const String approved = 'approved';
  static const String failed = 'failed';

  /// The Seeker can upload a (new) version.
  static bool canSubmit(String stage) => stage == working || stage == revision;

  /// Nothing more can happen on this application.
  static bool isFinal(String stage) => stage == approved || stage == failed;
}

/// Why the work was approved (`applications/{id}.approvalReason`).
class ApprovalReason {
  ApprovalReason._();

  /// The Provider pressed «اعتماد العمل».
  static const String provider = 'provider';

  /// The Provider did not review a delivery within [WorkRules.reviewWindow].
  static const String noReview = 'noReview';

  /// The version delivered after the last allowed revision.
  static const String revisionsExhausted = 'revisionsExhausted';

  /// An Admin accepted the Seeker's dispute: the revision asked for was
  /// outside the opportunity, so the delivered version is approved.
  static const String disputeUpheld = 'disputeUpheld';
}

/// A Seeker's dispute of a revision request
/// (`applications/{id}.disputeStatus`). Empty when there is none.
///
/// While it is [open] the application stays in [WorkStage.revision],
/// but the deadline is paused (see [WorkClock.effectiveStage]) and
/// nothing can be uploaded until an Admin decides.
class DisputeStatus {
  DisputeStatus._();

  /// Waiting for the Admin: shown as «معلّق» on both sides.
  static const String open = 'open';

  /// The Admin agreed with the Seeker.
  static const String upheld = 'upheld';

  /// The Admin agreed with the Provider: the work goes on.
  static const String rejected = 'rejected';
}

/// Why the Seeker disputes the request (`disputeReason`).
class DisputeReason {
  DisputeReason._();

  static const String outsideBrief = 'outsideBrief';
  static const String differentWork = 'differentWork';
  static const String contradictsEarlier = 'contradictsEarlier';
  static const String other = 'other';

  /// In the order the sheet lists them.
  static const List<String> values = [
    outsideBrief,
    differentWork,
    contradictsEarlier,
    other,
  ];
}

/// Every number the work flow depends on, in one place, so the screens,
/// the services and the Firestore rules (which repeat them) agree.
class WorkRules {
  WorkRules._();

  /// A delivery the Provider does not review in this time is approved
  /// automatically. Counted from the delivery, not from opening the
  /// screen, and restarted by every new version.
  static const Duration reviewWindow = Duration(days: 3);

  /// A revision asked for when less than this is left before the
  /// deadline (or after it) extends the deadline...
  static const Duration extensionThreshold = Duration(hours: 4);

  /// ...to this long from the moment of the request.
  static const Duration extensionLength = Duration(hours: 48);

  static const int minRevisions = 1;
  static const int maxRevisionsAllowed = 2;
  static const int defaultMaxRevisions = 2;

  /// Delivery limits (also enforced by the rules).
  static const int maxImages = 6;
  static const int maxLinks = 5;
  static const int maxImageBytes = 700 * 1024;
  static const int maxNoteLength = 500;

  /// Revision request limits.
  static const int minRevisionNoteLength = 10;
  static const int maxRevisionNoteLength = 1000;
  static const int maxRevisionPoints = 10;
  static const int minRevisionPointLength = 3;
  static const int maxRevisionPointLength = 200;

  /// Missed deadlines that suspend a Seeker.
  static const int failuresToSuspend = 3;

  /// The Seeker can dispute a revision request this long after it was
  /// asked for (and only once per request).
  /// In hours too, for the const messages that show it.
  static const int disputeWindowHours = 24;
  static const Duration disputeWindow = Duration(hours: disputeWindowHours);

  /// When the Admin rejects a dispute, the Seeker gets back the time
  /// that was left when they disputed, plus this.
  static const Duration disputeExtraTime = Duration(hours: 48);

  /// Dispute note (the Seeker) and decision note (the Admin) limits.
  static const int minDisputeNoteLength = 10;
  static const int maxDisputeNoteLength = 500;

  /// The deadline after a rejected dispute: the time that was left when
  /// it was opened (never negative) plus [disputeExtraTime], from [now].
  static DateTime dueAfterRejectedDispute({
    required Duration leftWhenOpened,
    required DateTime now,
  }) {
    final left = leftWhenOpened.isNegative ? Duration.zero : leftWhenOpened;
    return now.add(left).add(disputeExtraTime);
  }

  /// A payment charged but never turned into an acceptance is refunded
  /// after this long (the acceptance can be resumed until then).
  static const Duration orphanPaymentGrace = Duration(hours: 1);

  /// The deadline after a revision asked for at [now].
  static DateTime dueAfterRevision({
    required DateTime currentDue,
    required DateTime now,
  }) {
    final left = currentDue.difference(now);
    if (left < extensionThreshold) return now.add(extensionLength);
    return currentDue;
  }

  /// When a delivery made at [submittedAt] is approved by itself.
  static DateTime autoApprovalAt(DateTime submittedAt) =>
      submittedAt.add(reviewWindow);
}

/// The stage as it really is NOW. The stored stage only changes when
/// someone opens the app (there is no server job), so every screen shows
/// the stage worked out from the dates, and the stored one catches up on
/// the next read (WorkService.settle).
class WorkClock {
  WorkClock._();

  /// [paused] is true while a dispute is open: the deadline does not
  /// run, so the work can't fail while the Admin decides.
  static String effectiveStage({
    required String storedStage,
    required DateTime? dueAt,
    required DateTime? submittedAt,
    DateTime? now,
    bool paused = false,
  }) {
    final time = now ?? DateTime.now();

    if (paused) return storedStage;

    if (WorkStage.canSubmit(storedStage) &&
        dueAt != null &&
        time.isAfter(dueAt)) {
      return WorkStage.failed;
    }

    if (storedStage == WorkStage.submitted &&
        submittedAt != null &&
        time.isAfter(WorkRules.autoApprovalAt(submittedAt))) {
      return WorkStage.approved;
    }

    return storedStage;
  }

  /// "يومان و٣ ساعات" / "٥ ساعات" / "أقل من ساعة".
  static String remaining(Duration left) {
    if (left.isNegative || left == Duration.zero) return 'انتهى الوقت';
    final days = left.inDays;
    final hours = left.inHours % 24;
    if (days == 0 && left.inHours == 0) return 'أقل من ساعة';
    if (days == 0) return _hours(left.inHours);
    if (hours == 0) return _days(days);
    return '${_days(days)} و${_hours(hours)}';
  }

  static String _days(int n) {
    if (n == 1) return 'يوم';
    if (n == 2) return 'يومان';
    if (n <= 10) return '$n أيام';
    return '$n يومًا';
  }

  static String _hours(int n) {
    if (n == 1) return 'ساعة';
    if (n == 2) return 'ساعتان';
    if (n <= 10) return '$n ساعات';
    return '$n ساعة';
  }
}

/// Arabic wording for the stages, shared by both sides.
class WorkLabels {
  WorkLabels._();

  /// «النسخة الأولى» ... for version 1, 2, 3, 4.
  static String version(int n) {
    const names = ['الأولى', 'الثانية', 'الثالثة', 'الرابعة', 'الخامسة'];
    if (n >= 1 && n <= names.length) return 'النسخة ${names[n - 1]}';
    return 'النسخة $n';
  }

  /// «التعديل ١ من ٢».
  static String revisionOf(int used, int max) => 'التعديل $used من $max';

  /// The status of a «طلب» whose dispute is open (the Seeker's
  /// applications, the work chips and the Admin).
  static const String disputed = 'معلّق';

  /// The same, for an opportunity card («الفرصة»), next to «مكتملة».
  static const String disputedOpportunity = 'معلّقة';

  static const Color disputedColor = AppColors.honeyDark;

  static String disputeReason(String reason) {
    switch (reason) {
      case DisputeReason.outsideBrief:
        return 'الطلب خارج نطاق الفرصة المتفق عليها';
      case DisputeReason.differentWork:
        return 'الطلب عمل مختلف عن المتفق عليه';
      case DisputeReason.contradictsEarlier:
        return 'الطلب يناقض طلب تعديل سابق';
      default:
        return 'سبب آخر';
    }
  }

  /// The dispute's status for the Admin's list and pills.
  static String disputeStatus(String status) {
    switch (status) {
      case DisputeStatus.open:
        return 'قيد المراجعة';
      case DisputeStatus.upheld:
        return 'مقبول';
      case DisputeStatus.rejected:
        return 'مرفوض';
      default:
        return 'غير معروف';
    }
  }

  /// Same pill colours as the verification statuses.
  static String disputePillStatus(String status) {
    switch (status) {
      case DisputeStatus.open:
        return 'pending';
      case DisputeStatus.upheld:
        return 'approved';
      case DisputeStatus.rejected:
        return 'rejected';
      default:
        return '';
    }
  }

  static String revisionsLeft(int left) {
    if (left <= 0) return 'لا تعديلات متبقية';
    if (left == 1) return 'يتبقّى تعديل واحد';
    if (left == 2) return 'يتبقّى تعديلان';
    return 'يتبقّى $left تعديلات';
  }

  /// The Seeker's view of their own stage.
  static String seekerStage(String stage) {
    switch (stage) {
      case WorkStage.working:
        return 'مقبول';
      case WorkStage.submitted:
        return 'بانتظار المراجعة';
      case WorkStage.revision:
        return 'مطلوب تعديل';
      case WorkStage.approved:
        return 'مكتمل';
      case WorkStage.failed:
        return 'إخفاق';
      default:
        return 'مقبول';
    }
  }

  /// The Provider's view of the same stage.
  static String providerStage(String stage) {
    switch (stage) {
      case WorkStage.working:
        return 'قيد التنفيذ';
      case WorkStage.submitted:
        return 'بانتظار مراجعتك';
      case WorkStage.revision:
        // A revision is the work going on again: «قيد التنفيذ», with
        // «التعديل ١ من ٢» shown next to it.
        return 'قيد التنفيذ';
      case WorkStage.approved:
        return 'مكتملة';
      case WorkStage.failed:
        return 'غير مكتملة';
      default:
        return 'قيد التنفيذ';
    }
  }

  static Color color(String stage) {
    switch (stage) {
      case WorkStage.submitted:
        return AppColors.primaryBlue;
      case WorkStage.revision:
        return AppColors.primaryBlue;
      case WorkStage.approved:
        return AppColors.successDark;
      case WorkStage.failed:
        return AppColors.grey;
      default:
        return AppColors.success;
    }
  }

  static String approvalReason(String reason) {
    switch (reason) {
      case ApprovalReason.noReview:
        return 'اعتُمد تلقائيًا لعدم المراجعة خلال ${WorkRules.reviewWindow.inDays} أيام';
      case ApprovalReason.revisionsExhausted:
        return 'اعتُمد تلقائيًا بعد استنفاد التعديلات المتفق عليها';
      case ApprovalReason.disputeUpheld:
        return 'اعتُمد بقرار الإدارة بعد قبول الاعتراض على طلب التعديل';
      default:
        return 'اعتمده مقدم الفرصة';
    }
  }
}
