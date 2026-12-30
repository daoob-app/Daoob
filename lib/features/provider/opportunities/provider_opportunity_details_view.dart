import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/bar_section_card.dart';
import '../../../core/widgets/honeycomb_page_scaffold.dart';
import '../../../core/widgets/count_text.dart';
import '../../../core/widgets/skill_chip.dart';
import '../../../core/widgets/skill_names_builder.dart';
import '../models/provider_opportunity_model.dart';
import '../../../core/widgets/app_confirm_dialog.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../services/opportunity_service.dart';
import '../../ratings/rating_card_bits.dart';
/// Provider -- the full opportunity (description, skills, amount, dates).
/// Read-only for now; the edit and delete actions will go in the header.
class ProviderOpportunityDetailsView extends StatelessWidget {
  const ProviderOpportunityDetailsView({super.key, required this.opportunity});

  final ProviderOpportunityModel opportunity;

  // Same labels and colours as the card on the opportunities list.
  String get _statusLabel {
    switch (opportunity.status) {
      case 'completed':
        return 'مكتملة';
      case 'inProgress':
        return 'قيد التنفيذ';
      case 'published':
        return 'منشورة';
      default:
        return 'مسودة';
    }
  }

  String _formatDate(DateTime date) {
    return '${CountText.digits(date.day)}/'
        '${CountText.digits(date.month)}/'
        '${CountText.digits(date.year)}';
  }

  /// Translucent white box on the blue card (المبلغ / الموعد النهائي).
  Widget _heroStat(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.white.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTextStyles.labelBold.copyWith(
              color: AppColors.white,
              fontSize: 17,
            ),
          ),
        ],
      ),
    );
  }

  /// Plain blue card (like the payment card): status, title, amount,
  /// deadline and posting date. Same as the Seeker's opportunity page.
  Widget _hero() {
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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.white.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              _statusLabel,
              style: AppTextStyles.captionBold.copyWith(color: AppColors.white),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            opportunity.title,
            style: AppTextStyles.titleBold.copyWith(
              color: AppColors.white,
              fontSize: 22,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _heroStat(
                  'المبلغ',
                  '${CountText.digits(opportunity.paymentAmount.round())} ريال',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _heroStat(
                  'الموعد النهائي',
                  _formatDate(opportunity.deadline),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'تاريخ النشر ${_formatDate(opportunity.postingDate)}',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.white.withValues(alpha: 0.88),
            ),
          ),
        ],
      ),
    );
  }
  /// Only an opportunity nobody was accepted on can be deleted.
  bool get _canDelete =>
      opportunity.status == 'published' && opportunity.acceptedSeekerId == null;

  /// فيه متقدم مقبول على الفرصة: الحذف مقفول.
  bool get _hasAccepted => opportunity.acceptedSeekerId != null;

  Widget _deleteButton(BuildContext context) {
    final button = SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        // null = الزر معطّل (رمادي وما يضغط).
        onPressed: _canDelete ? () => _delete(context) : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.error,
          foregroundColor: AppColors.white,
          disabledBackgroundColor: AppColors.lightGrey,
          disabledForegroundColor: AppColors.grey,
        ),
        child: const Text('حذف الفرصة'),
      ),
    );

    if (!_hasAccepted) return button;

    return Tooltip(
      message: 'لا يمكن حذف الفرصة بعد قبول المتقدم',
      triggerMode: TooltipTriggerMode.tap,
      showDuration: const Duration(seconds: 2),
      child: button,
    );
  }
  Future<void> _delete(BuildContext context) async {
    final confirmed = await AppConfirmDialog.show(
      context,
      title: 'حذف الفرصة',
      message:
          'سيتم حذف الفرصة نهائيًا وإغلاق الطلبات المعلقة عليها. هل تريد المتابعة؟',
      confirmLabel: 'حذف',
      isDanger: true,
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await OpportunityService().deleteOpportunity(opportunity.id);

      if (!context.mounted) return;

      AppMessageDialog.success(context, title: 'تم حذف الفرصة');

      // true: the list behind refreshes itself.
      Navigator.pop(context, true);
    } catch (e) {
      if (!context.mounted) return;

      AppMessageDialog.error(
        context,
        title: 'تعذر حذف الفرصة',
        message: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }
  @override
  Widget build(BuildContext context) {
    return HoneycombPageScaffold(
      title: 'تفاصيل الفرصة',
      headerHeight: 170,
      sheetTopGap: 44,
      titleSize: 24,
      sheetPadding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _hero(),
          const SizedBox(height: 14),
          MyRatingCard(opportunityId: opportunity.id),
          BarSectionCard(
            title: 'وصف الفرصة',
            icon: Icons.description_outlined,
            child: Text(
              opportunity.description,
              style: AppTextStyles.bodySmall.copyWith(
                fontSize: 15,
                height: 1.7,
                color: AppColors.textBrown.withValues(alpha: 0.8),
              ),
            ),
          ),
          const SizedBox(height: 14),
          BarSectionCard(
            title: 'المهارات المطلوبة',
            icon: Icons.star_border_rounded,
            child: opportunity.requiredSkills.isEmpty
                ? Text('لم يتم تحديد مهارات', style: AppTextStyles.bodySmall)
                : SkillNamesBuilder(
                    skills: opportunity.requiredSkills,
                    builder: (context, skillNames) => Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: skillNames
                          .map((skill) => SkillChip(skill))
                          .toList(),
                    ),
                  ),
          ),
          if (_canDelete || _hasAccepted) ...[
            const SizedBox(height: 20),
            _deleteButton(context),
          ],
        ],
      ),
    );
  }
}