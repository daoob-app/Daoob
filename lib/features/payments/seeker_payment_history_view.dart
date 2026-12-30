import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/honeycomb_page_scaffold.dart';
import '../../core/widgets/state_message_view.dart';
import '../../services/opportunity_service.dart';
import '../../services/payment_service.dart';
import 'payment_details_view.dart';
import 'payment_labels.dart';
import 'payment_model.dart';

/// Seeker -- payment history: the payments made to him, newest first.
/// Live: the list updates by itself when a payment changes.
///
/// A payment that was only started or whose card failed is the
/// Provider's own business, so only held, released and refunded
/// payments show here.
class SeekerPaymentHistoryView extends StatelessWidget {
  const SeekerPaymentHistoryView({super.key});

  

  @override
  Widget build(BuildContext context) {
    return HoneycombPageScaffold(
      title: 'سجل المدفوعات',
      headerHeight: 170,
      sheetTopGap: 44,
      titleSize: 24,
      scrollable: false,
      sheetPadding: EdgeInsets.zero,
      child: StreamBuilder<List<PaymentModel>>(
        stream: PaymentService().watchPaymentsAsPayer(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const StateMessageView(
              imageAsset: 'assets/images/character/bee_hands_on_hips.png',
              title: 'تعذر تحميل المدفوعات',
              message: 'تحقق من اتصالك بالإنترنت ثم حاول مرة أخرى.',
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

                  final payments = snapshot.data!;
          if (payments.isEmpty) {
            return const StateMessageView(
              imageAsset: 'assets/images/character/bee_back_view.png',
              title: 'لا توجد مدفوعات بعد',
              message: 'ستظهر هنا الدفعات بعد قبول طلبك.',            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            itemCount: payments.length + 1,
            separatorBuilder: (_, index) =>
                SizedBox(height: index == 0 ? 8 : 12),
            itemBuilder: (_, index) {
              if (index == 0) {
                return Text(
                  'عدد العمليات: ${payments.length}',
                  style: AppTextStyles.captionSemiBold,
                );
              }
              return _PaymentCard(payment: payments[index - 1]);
            },
          );
        },
      ),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({required this.payment});

  final PaymentModel payment;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
PaymentDetailsView(payment: payment, viewerIsPayer: true),          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: PaymentLabels.statusBackground(payment.status),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  PaymentLabels.statusIcon(payment.status),
                  color: PaymentLabels.statusColor(payment.status),
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FutureBuilder(
                  future: OpportunityService().getOpportunityById(
                    payment.opportunityId,
                  ),
                  builder: (_, snapshot) => Text(
                    snapshot.data?.title ?? 'فرصة',
                    style: AppTextStyles.labelBold,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              PaymentLabels.badge(payment.status),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, color: AppColors.grey),
            ],
          ),
        ),
      ),
    );
  }
}
