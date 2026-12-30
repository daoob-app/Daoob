import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../provider/applicants/applicant_labels.dart';
import '../../provider/models/opportunity_applicant_model.dart';
import '../../provider/models/provider_opportunity_model.dart';
import '../../work/work_rules.dart';
import '../models/seeker_application_model.dart';

enum SeekerApplicationFilter { underReview, current, previous }

/// [SeekerApplicationItem.statusKey] while a dispute is open.
const String disputedKey = 'disputed';

class SeekerApplicationItem {
  const SeekerApplicationItem({
    required this.application,
    required this.opportunity,
  });

  final SeekerApplicationModel application;
  final ProviderOpportunityModel? opportunity;

  /// The work stage right now ('' before acceptance).
  String get stage =>
      application.stageAt(opportunityDeadline: opportunity?.deadline);

  bool get isCompleted => stage == WorkStage.approved;

  bool get isAwaitingApproval => stage == WorkStage.submitted;

  bool get isFailed => stage == WorkStage.failed;

  /// Still marked «pending», but another Seeker was accepted (the
  /// others are normally rejected on acceptance; this covers the case
  /// where that step did not go through).
  bool get otherAccepted {
    if (application.status != 'pending') return false;
    final accepted = opportunity?.acceptedSeekerId;
    return accepted != null && accepted != application.seekerId;
  }

  /// Still under review, but the opportunity's deadline passed with
  /// nobody accepted: the Provider can only republish it (as a new
  /// opportunity), so this application is over.
  bool get noneAcceptedEnded {
    if (application.status != 'pending') return false;
    final opportunity = this.opportunity;
    if (opportunity == null || opportunity.acceptedSeekerId != null) {
      return false;
    }
    return DateTime.now().isAfter(opportunity.deadline);
  }

  /// This application can't go anywhere any more.
  bool get opportunityEnded => otherAccepted || noneAcceptedEnded;

  /// The deadline of the next delivery.
  DateTime? get dueAt => application.dueOr(opportunity?.deadline);

  /// One key for the label and colour: the work stage once accepted
  /// ('working' shows as «مقبول»), the application status before.
  String get statusKey {
    if (application.isAccepted) {
      // A dispute waiting for the Admin: «معلّق».
      if (application.isDisputeOpen) return disputedKey;
      final value = stage;
      return value == WorkStage.working ? 'accepted' : value;
    }
        // Closed and the opportunity is gone: the Provider deleted it.
    if (application.status == 'closed' && opportunity == null) {
      return 'deleted';
    }
    // Another Seeker was chosen (rejected automatically, closed, or still
    // pending while someone else is already accepted): one kind message.
    if (otherAccepted ||
        application.status == 'closed' ||
        (application.status == 'rejected' &&
            application.rejectionReason ==
                OpportunityApplicantModel.rejectionFilled)) {
      return 'filled';
    }
    if (noneAcceptedEnded) return 'ended';
    return application.status;
  }

  SeekerApplicationFilter get category {
    switch (application.status) {
      case 'pending':
        return opportunityEnded
            ? SeekerApplicationFilter.previous
            : SeekerApplicationFilter.underReview;
      case 'accepted':
        return WorkStage.isFinal(stage)
            ? SeekerApplicationFilter.previous
            : SeekerApplicationFilter.current;
      default:
        return SeekerApplicationFilter.previous; // rejected / closed
    }
  }
}

class SeekerApplicationLabels {
  static String statusLabel(String status) {
    switch (status) {
      case 'accepted':
        return 'مقبول';
      case 'rejected':
      case 'closed':
        return 'مرفوض';
      case WorkStage.approved:
      case 'completed':
        return 'مكتمل';
      case WorkStage.submitted:
      case 'awaitingApproval':
        return 'بانتظار المراجعة';
      case WorkStage.revision:
        return 'مطلوب تعديل';
      case disputedKey:
        return WorkLabels.disputed;
      case WorkStage.failed:
        return 'إخفاق';
      case 'ended':
      case 'filled':
        return 'منتهية';
              case 'deleted':
        return 'محذوفة';
      default:
        return 'قيد المراجعة';
    }
  }

  /// Status color (the line on the side of the card).
  static Color statusColor(String status) {
    switch (status) {
      case 'accepted':
        return AppColors.success;
      case 'rejected':
      case 'closed':
        return AppColors.error;
      case WorkStage.approved:
      case 'completed':
        return AppColors.successDark;
      case WorkStage.submitted:
      case 'awaitingApproval':
        return AppColors.primaryBlue;
      case WorkStage.revision:
        return AppColors.peach;
      case disputedKey:
        return WorkLabels.disputedColor;
      case WorkStage.failed:
      case 'ended':
      case 'filled':
      case 'deleted':
        return AppColors.grey;
      default: // pending
        return AppColors.honey;
    }
  }

  /// The badge text color. The honey-colored one is too light to read as text, the one under review has brown text.
  static Color statusTextColor(String status) =>
      status == 'pending' ? AppColors.textBrown : statusColor(status);

  /// Badge background.
  static Color statusBackground(String status) => status == 'pending'
      ? AppColors.honey.withValues(alpha: 0.45)
      : statusColor(status).withValues(alpha: 0.15);

  static String statusHint(String status) {
    switch (status) {
      case 'accepted':
        return 'تم قبول طلبك. سلّم العمل في أي وقت قبل الموعد، ولا تحتاج إذنًا من مقدم الفرصة.';
      case 'rejected':
        return 'تم رفض طلبك من مقدم الفرصة.';
      case 'closed':
        return 'تم الاكتفاء بمتقدم آخر لهذه الفرصة.';
              case 'deleted':
        return 'حذف مقدم الفرصة هذه الفرصة قبل قبول أي متقدم.';
      case WorkStage.approved:
      case 'completed':
        return 'اعتُمد العمل واكتمل الطلب، وأُضيف المبلغ إلى محفظتك.';
      case WorkStage.submitted:
      case 'awaitingApproval':
        return 'تم تسليم العمل وهو بانتظار مراجعة مقدم الفرصة. إن لم يراجعه خلال '
            '${WorkRules.reviewWindow.inDays} أيام يُعتمد تلقائيًا.';
      case WorkStage.revision:
        return 'طلب مقدم الفرصة تعديلًا. ناقشه في المحادثة، ثم ارفع النسخة الجديدة قبل الموعد.';
      case disputedKey:
        return 'اعترضت على طلب التعديل، والإدارة تراجع الاعتراض. موعد التسليم متوقف حتى القرار.';
      case WorkStage.failed:
        return 'انتهى موعد التسليم دون تسليم، وسُجّل إخفاق على حسابك.';
      case 'ended':
        return 'انتهى موعد الفرصة ولم يُقبل طلبك.';
      case 'filled':
        return ApplicantLabels.filledExplanation;
      default:
        return 'طلبك قيد المراجعة من مقدم الفرصة.';
    }
  }

  static String filterLabel(SeekerApplicationFilter filter) {
    switch (filter) {
      case SeekerApplicationFilter.underReview:
        return 'قيد المراجعة';
      case SeekerApplicationFilter.current:
        return 'الحالية';
      case SeekerApplicationFilter.previous:
        return 'السابقة';
    }
  }
}
