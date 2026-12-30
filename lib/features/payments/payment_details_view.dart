import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/detail_rows.dart';
import '../../core/widgets/honey_section_card.dart';
import '../../core/widgets/honeycomb_app_bar.dart';
import '../../services/opportunity_service.dart';
import '../../services/seeker_service.dart';
import 'payment_helpers.dart';
import 'payment_labels.dart';
import 'payment_model.dart';

/// Details of one payment, for both sides: the Provider who paid
/// ([viewerIsPayer] true) and the Seeker who received it.
///
/// The list only shows the opportunity and the status. This page adds what
/// the list does not: the amount, the other party, the date, the reason of a
/// failure or a refund, and the payment's steps with their dates and times.
class PaymentDetailsView extends StatelessWidget {
  const PaymentDetailsView({
    super.key,
    required this.payment,
    required this.viewerIsPayer,
  });

  final PaymentModel payment;
  final bool viewerIsPayer;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Same as the rounded edge of the app bar (no white band), like the
      // wallet and the other detail screens.
      backgroundColor: const Color(0xFFF5F9FF),
      appBar: const HoneycombAppBar(title: 'تفاصيل الدفعة'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          _summaryCard(),
          const SizedBox(height: 16),
          HoneySectionCard(
            title: 'تفاصيل العملية',
            icon: Icons.receipt_long_outlined,
            child: DetailRows(_infoRows()),
          ),
          const SizedBox(height: 14),
          HoneySectionCard(
            title: 'مسار الدفعة',
            icon: Icons.timeline_rounded,
            child: _timeline(),
          ),
        ],
      ),
    );
  }

  /// Blue card on top, like the wallet's balance card: what the payment is,
  /// the amount, the status and the date.
  Widget _summaryCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryBlue, Color(0xFF8CCBFF)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  PaymentLabels.statusIcon(payment.status),
                  color: PaymentLabels.statusColor(payment.status),
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  viewerIsPayer ? 'مبلغ دفعته' : 'مبلغ لك',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.white,
                  ),
                ),
              ),
              PaymentLabels.badge(payment.status),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            PaymentLabels.amount(payment),
            style: AppTextStyles.heading.copyWith(
              color: AppColors.white,
              fontSize: 34,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.event_outlined,
                size: 16,
                color: AppColors.white,
              ),
              const SizedBox(width: 6),
              Text(
                PaymentLabels.date(payment.createdAt),
                style: AppTextStyles.caption.copyWith(color: AppColors.white),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The other side of the payment: the Seeker for the Provider who paid,
  /// the Provider for the Seeker who received it. Null if it can't be read.
  Future<String?> _otherPartyName() async {
    try {
      if (viewerIsPayer) {
        final seeker = await SeekerService().getSeeker(payment.payeeId);
        final name = seeker == null
            ? ''
            : '${seeker.firstName} ${seeker.lastName}'.trim();
        return name.isEmpty ? null : name;
      }
      final profile = await OpportunityService().getProviderPublicProfile(
        payment.payerId,
      );
      final name = (profile?['name'] as String?)?.trim() ?? '';
      return name.isEmpty ? null : name;
    } catch (_) {
      return null;
    }
  }

  List<Widget> _infoRows() {
    return [
      DetailRow(
        icon: Icons.work_outline_rounded,
        label: 'الفرصة',
        value: FutureBuilder(
          future: OpportunityService().getOpportunityById(
            payment.opportunityId,
          ),
          builder: (_, snapshot) =>
              DetailValueText(snapshot.data?.title ?? '-'),
        ),
      ),
      DetailRow(
        icon: Icons.person_outline_rounded,
        label: viewerIsPayer ? 'المتقدم' : 'مقدم الفرصة',
        value: FutureBuilder<String?>(
          future: _otherPartyName(),
          builder: (_, snapshot) => DetailValueText(snapshot.data ?? '-'),
        ),
      ),
      DetailRow(
        icon: Icons.event_outlined,
        label: 'التاريخ',
        value: DetailValueText(PaymentLabels.date(payment.createdAt)),
      ),
      if (payment.status == PaymentStatus.failed)
        DetailRow(
          icon: Icons.report_outlined,
          label: 'سبب الفشل',
          value: DetailValueText(
            PaymentHelpers.messageForFailure(payment.failureReason),
          ),
        ),
      if (payment.status == PaymentStatus.refunded &&
          payment.refundReason.isNotEmpty)
        DetailRow(
          icon: Icons.undo_rounded,
          label: 'سبب الاسترداد',
          value: DetailValueText(
            PaymentLabels.refundReason(payment.refundReason),
          ),
        ),
    ];
  }

  /// The payment's steps, oldest first, each with its date and time.
  Widget _timeline() {
    final steps = <_Step>[
      _Step(
        title: 'بدء عملية الدفع',
        time: payment.createdAt,
        icon: Icons.play_circle_outline_rounded,
        color: AppColors.primaryBlue,
      ),
      if (payment.paidAt != null)
        _Step(
          title: 'تم الدفع والمبلغ محجوز لدى دؤوب',
          time: payment.paidAt,
          icon: Icons.hourglass_top_rounded,
          color: AppColors.honeyDark,
        ),
      if (payment.releasedAt != null)
        _Step(
          title: viewerIsPayer
              ? 'تم تحويل المبلغ للباحث'
              : 'تم تحويل المبلغ إلى محفظتك',
          time: payment.releasedAt,
          icon: Icons.check_circle_outline_rounded,
          color: AppColors.successDark,
        ),
      if (payment.refundedAt != null)
        _Step(
          title: 'تم استرداد المبلغ',
          time: payment.refundedAt,
          icon: Icons.undo_rounded,
          color: AppColors.grey,
        ),
      if (payment.status == PaymentStatus.failed)
        const _Step(
          title: 'فشلت عملية الدفع',
          time: null,
          icon: Icons.cancel_outlined,
          color: AppColors.error,
        ),
    ];

    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          _TimelineRow(step: steps[i], isLast: i == steps.length - 1),
      ],
    );
  }
}

class _Step {
  const _Step({
    required this.title,
    required this.time,
    required this.icon,
    required this.color,
  });

  final String title;
  final DateTime? time;
  final IconData icon;
  final Color color;
}

/// One step: a coloured dot with an icon, a line down to the next step,
/// the title and the date.
class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.step, required this.isLast});

  final _Step step;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 34,
            child: Column(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: step.color.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(step.icon, size: 19, color: step.color),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(width: 2, color: AppColors.lightGrey),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 18, top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(step.title, style: AppTextStyles.labelBold),
                  if (step.time != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      PaymentLabels.dateTime(step.time),
                      style: AppTextStyles.caption,
                      textDirection: TextDirection.ltr,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
