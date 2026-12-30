import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/status_badge.dart';
import 'payment_helpers.dart';
import 'payment_model.dart';
import '../../services/payment_service.dart';

/// Arabic names, icons, colours and formats for a payment, shared by the
/// payment history and details screens (Provider and Seeker).
class PaymentLabels {
  PaymentLabels._();

  static String status(String status) {
    switch (status) {
      case PaymentStatus.initiated:
        return 'قيد المعالجة';
      case PaymentStatus.paid:
        return 'محجوز';
      case PaymentStatus.released:
        return 'تم التحويل';
      case PaymentStatus.failed:
        return 'فشل الدفع';
      case PaymentStatus.refunded:
        return 'تم الاسترداد';
      default:
        return status;
    }
  }

  /// Text / icon colour of a status.
  static Color statusColor(String status) {
    switch (status) {
      case PaymentStatus.released:
        return AppColors.successDark;
      case PaymentStatus.failed:
        return AppColors.error;
      case PaymentStatus.paid:
        return AppColors.honeyDark;
      case PaymentStatus.refunded:
        return AppColors.grey;
      default:
        return AppColors.primaryBlue;
    }
  }

  /// Soft background that goes with [statusColor].
  static Color statusBackground(String status) {
    switch (status) {
      case PaymentStatus.released:
        return AppColors.successLight;
      case PaymentStatus.failed:
        return AppColors.error.withValues(alpha: 0.12);
      case PaymentStatus.paid:
        return AppColors.honey.withValues(alpha: 0.35);
      case PaymentStatus.refunded:
        return AppColors.lightGrey;
      default:
        return AppColors.backgroundBlue;
    }
  }

  static IconData statusIcon(String status) {
    switch (status) {
      case PaymentStatus.released:
        return Icons.check_circle_outline_rounded;
      case PaymentStatus.failed:
        return Icons.cancel_outlined;
      case PaymentStatus.paid:
        return Icons.hourglass_top_rounded;
      case PaymentStatus.refunded:
        return Icons.undo_rounded;
      default:
        return Icons.schedule_rounded;
    }
  }

  /// The status as a badge: text only, on a soft background.
  static Widget badge(String status) {
    return StatusBadge(
      label: PaymentLabels.status(status),
      color: statusColor(status),
      backgroundColor: statusBackground(status),
    );
  }

  /// Why a held payment went back to the Provider.
  static String refundReason(String reason) {
    switch (reason) {
      case PaymentService.refundReasonMissedDeadline:
        return 'لم يُسلَّم العمل قبل الموعد النهائي';
      case PaymentService.refundReasonNotAccepted:
        return 'لم يتم قبول أي متقدم';
      default:
        return reason;
    }
  }

  /// 15000 halalas -> "150 ريال", 1999 -> "19.99 ريال".
  static String amount(PaymentModel payment) {
    return '${PaymentHelpers.formatSar(payment.amount)} ريال';
  }

  /// d/m/yyyy, same as the rest of the app.
  static String date(DateTime? date) {
    if (date == null) return '-';
    return '${date.day}/${date.month}/${date.year}';
  }

  /// d/m/yyyy  HH:mm
  static String dateTime(DateTime? date) {
    if (date == null) return '-';
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '${date.day}/${date.month}/${date.year}  $hour:$minute';
  }
}
