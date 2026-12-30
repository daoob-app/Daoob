import 'package:flutter/material.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/agreement_card.dart';
import '../../../core/widgets/service_agreement_view.dart';
import '../../../core/widgets/skill_names_builder.dart';
import '../models/provider_opportunity_model.dart';
import 'provider_publish_opportunity_controller.dart';

/// Provider -- Publish Opportunity screen.
/// Shows a summary of the opportunity details, requires reviewing and
/// agreeing to the Service Agreement (opened as its own page), then
/// publishes the opportunity to Firestore.
class ProviderPublishOpportunityView extends StatefulWidget {
  const ProviderPublishOpportunityView({super.key, required this.opportunity});

  final ProviderOpportunityModel opportunity;

  @override
  State<ProviderPublishOpportunityView> createState() =>
      _ProviderPublishOpportunityViewState();
}

class _ProviderPublishOpportunityViewState
    extends State<ProviderPublishOpportunityView> {
  final _controller = ProviderPublishOpportunityController();

  bool _isPublishing = false;
    bool _agreementOpened = false;
  String? _errorMessage;

  Future<void> _onPublish() async {
    if (!_controller.agreedToServiceAgreement) {
      setState(() {
        _errorMessage = 'يجب الموافقة على اتفاقية الخدمة قبل النشر';
      });
      return;
    }

    setState(() {
      _isPublishing = true;
      _errorMessage = null;
    });

    try {
      await _controller.publish(widget.opportunity);

      if (!mounted) return;
      setState(() => _isPublishing = false);

            AppMessageDialog.success(
        context,
        title: 'تم نشر الفرصة بنجاح',
        message: 'أصبحت فرصتك متاحة الآن للباحثين عن فرص.',
      );

      Navigator.of(context).pop(true); // يقفل صفحة النشر
        } catch (e) {
      if (!mounted) return;
      setState(() => _isPublishing = false);
      AppMessageDialog.error(
        context,
        title: 'تعذر نشر الفرصة',
        message: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

    // Same look as the "المعلومات الشخصية" card in Settings: grey label on
  // one side, the value on the other, and a thin line between rows.
  Widget _detailRow(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.lightGrey)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) =>
      '${date.day}/${date.month}/${date.year}';
  Future<void> _openAgreement() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ServiceAgreementView()),
    );
    if (!mounted) return;
    setState(() => _agreementOpened = true);
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundBlue,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),

              Align(
                alignment: Alignment.centerRight,
                child: Container(
                  decoration: const BoxDecoration(
                    color: AppColors.white,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: const Icon(
                      Icons.arrow_back_ios,
                      color: AppColors.textBrown,
                      size: 18,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              Text('مراجعة الفرصة', style: AppTextStyles.heading),
              const SizedBox(height: 8),
              Text(
                'يرجى مراجعة التفاصيل قبل النشر النهائي.',
                style: AppTextStyles.body,
              ),

              const SizedBox(height: 24),

                            // ---- Opportunity summary card ----
              // Same look as the "المعلومات الشخصية" card in Settings.
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 20,
                            margin: const EdgeInsetsDirectional.only(end: 8),
                            decoration: BoxDecoration(
                              color: AppColors.honey,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              'تفاصيل الفرصة',
                              style: AppTextStyles.subheading.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _detailRow('العنوان', widget.opportunity.title),
                      _detailRow('الوصف', widget.opportunity.description),
                      SkillNamesBuilder(
                        skills: widget.opportunity.requiredSkills,
                        builder: (context, skillNames) =>
                            _detailRow('المهارات', skillNames.join('، ')),
                      ),
                      _detailRow(
                        'المبلغ',
                        '${widget.opportunity.paymentAmount.toStringAsFixed(0)} ريال',
                      ),
                      _detailRow(
                        'الموعد النهائي',
                        _formatDate(widget.opportunity.deadline),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

                AgreementCard(
                title: 'اتفاقية الخدمة',
                linkText: 'اتفاقية الخدمة',
                agreed: _controller.agreedToServiceAgreement,
                opened: _agreementOpened,
                enabled: !_isPublishing,
                onOpen: _openAgreement,
                onChanged: (value) => setState(
                  () => _controller.agreedToServiceAgreement = value,
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.error,
                  ),
                ),
              ],

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isPublishing ? null : _onPublish,
                  child: _isPublishing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: AppColors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text('نشر الفرصة'),
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
