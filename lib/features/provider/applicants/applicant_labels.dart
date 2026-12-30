import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../models/opportunity_applicant_model.dart';

/// Arabic labels and colours for an application's status and rejection
/// reason. Shared by the applicants list and the applicant profile, so
/// both always show the same wording.
///
/// The status pill itself lives in StatusPill.application, so the
/// colours stay with the rest of the app's pills; this class only
/// supplies the Arabic text for it.
class ApplicantLabels {
  ApplicantLabels._();

  /// Reasons the Provider can pick when rejecting. 'filled' is NOT
  /// here on purpose: it is written by the system when someone else is
  /// accepted, and must never be selectable.
  static const Map<String, String> rejectionReasons = {
    'skills': 'المهارات لا تطابق متطلبات الفرصة',
    'availability': 'التوفر لا يناسب موعد التسليم',
    'portfolio': 'معرض الأعمال غير كافٍ',
    'other': 'سبب آخر',
  };

  static String status(String value) {
    switch (value) {
      case OpportunityApplicantModel.statusPending:
        return 'قيد المراجعة';
      case OpportunityApplicantModel.statusAccepted:
        return 'مقبول';
      case OpportunityApplicantModel.statusRejected:
        return 'مرفوض';
      default:
        return 'غير معروف';
    }
  }

  static String rejectionReason(String reason) {
    if (reason == OpportunityApplicantModel.reasonFilled) {
      return 'اكتُفي بمتقدم آخر';
    }
    return rejectionReasons[reason] ?? 'غير محدد';
  }

  /// What the Provider reads on a request that was rejected
  /// automatically. Worded so it carries no judgement on the applicant:
  /// the opportunity was filled, their request was not found lacking.
static const String filledExplanation =
    'شكرًا لاهتمامك وتواصلك معنا. تم إغلاق التقديم على هذه الفرصة لاختيار '
    'متقدم آخر، مع خالص تقديرنا لخبراتك ومهاراتك. نتطلع لمشاركتك في الفرص القادمة.';

  /// Colour of the match ring and bar, taken from the app's own palette
  /// so the circles sit with the rest of the UI: green for a strong
  /// match, honey for a partial one, peach for a weak one. Grey is
  /// avoided on purpose -- it reads as "disabled", not as "low".
  static Color matchColor(int score) {
    if (score >= 80) return AppColors.successDark;
    if (score >= 60) return AppColors.honey;
    return AppColors.peach;
  }
}