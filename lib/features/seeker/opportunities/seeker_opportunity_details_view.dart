import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/widgets/bar_section_card.dart';
import '../../../core/widgets/honeycomb_page_scaffold.dart';
import '../../../core/widgets/service_agreement_view.dart';
import '../../../services/application_service.dart';
import '../../../services/opportunity_service.dart';
import '../../../services/seeker_service.dart';
import '../../../services/skill_service.dart';
import '../../provider/models/provider_opportunity_model.dart';
import '../../ratings/reputation_badge.dart';

class SeekerOpportunityDetailsView extends StatefulWidget {
  const SeekerOpportunityDetailsView({
    super.key,
    required this.opportunity,
    this.providerName,
    this.providerRating,
  });

  final ProviderOpportunityModel opportunity;
  final String? providerName;
  final double? providerRating;

  @override
  State<SeekerOpportunityDetailsView> createState() =>
      _SeekerOpportunityDetailsViewState();
}

class _SeekerOpportunityDetailsViewState
    extends State<SeekerOpportunityDetailsView> {
  final ApplicationService _applicationService = ApplicationService();
  final OpportunityService _opportunityService = OpportunityService();

   String? _providerName;
   bool _isLoadingProvider = true;
   String? _providerIdentityType;
   String? _providerCompanyName;

  /// The skills catalog (id → Arabic name) and the Seeker's own skill
  /// ids, to mark the required skills they already have in green.
  SkillCatalog? _catalog = SkillService.cachedCatalog;
  Set<String> _mySkillIds = const {};

  bool _agreementOpened = false;
  bool _agreedToServiceAgreement = false;
  bool _isApplying = false;
  bool _applicationSubmitted = false;
  bool _isCheckingApplication = true;
  String? _errorMessage;

@override
void initState() {
  super.initState();
  _loadProviderProfile();
  _checkExistingApplication();
    _loadSkills();
}

Future<void> _loadSkills() async {
  try {
    final catalog = await SkillService().getCatalog();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final seeker = uid == null ? null : await SeekerService().getSeeker(uid);
    if (!mounted) return;
    setState(() {
      _catalog = catalog;
      _mySkillIds = catalog.idsFor(seeker?.skills ?? const []).toSet();
    });
  } catch (e) {
    // The skills still show (without the green marks) once the catalog
    // is there; nothing else depends on this.
    debugPrint('Error loading skills: $e');
  }
}

Future<void> _loadProviderProfile() async {
  try {
    final profile = await _opportunityService.getProviderPublicProfile(
      widget.opportunity.providerId,
    );

    if (!mounted) return;

    setState(() {
      _providerName = profile?['name'] as String?;
      _providerIdentityType = profile?['identityType'] as String?;
      _providerCompanyName = profile?['companyName'] as String?;
      _isLoadingProvider = false;
    });
  } catch (e) {
    if (!mounted) return;

    setState(() {
      _isLoadingProvider = false;
    });

    debugPrint('Error loading Provider profile: $e');
  }
}


Future<void> _checkExistingApplication() async {
  try {
    final hasApplied =
        await _applicationService.hasAppliedToOpportunity(
      widget.opportunity.id,
    );

    if (!mounted) return;

    setState(() {
      _applicationSubmitted = hasApplied;
      _isCheckingApplication = false;
    });
  } catch (e) {
    if (!mounted) return;

    setState(() {
      _isCheckingApplication = false;
    });

    debugPrint('Error checking application: $e');
  }
}



  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  Future<void> _openAgreement() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const ServiceAgreementView(),
      ),
    );

    if (!mounted) return;

    setState(() {
      _agreementOpened = true;
      _errorMessage = null;
    });
  }

  Future<void> _apply() async {
    if (_isApplying || _applicationSubmitted) return;

    if (!_agreementOpened || !_agreedToServiceAgreement) {
      setState(() {
        _errorMessage =
            'يرجى قراءة اتفاقية الخدمة والموافقة عليها قبل التقديم.';
      });
      return;
    }

    setState(() {
      _isApplying = true;
      _errorMessage = null;
    });

    try {
      await _applicationService.applyForOpportunity(
        opportunityId: widget.opportunity.id,
        serviceAgreementAccepted: _agreedToServiceAgreement,
      );

      if (!mounted) return;

      setState(() {
        _isApplying = false;
        _applicationSubmitted = true;
      });

            AppMessageDialog.success(
        context,
        title: 'تم التقديم بنجاح',
        message: 'تم إرسال طلبك على الفرصة بنجاح.',
      );

      Navigator.pop(context, true);
        } catch (e) {
      if (!mounted) return;
      setState(() => _isApplying = false);
      AppMessageDialog.error(
        context,
        title: 'تعذر التقديم',
        message: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  /// The provider's shown name: the company for a company, else the
  /// person's name.
  String get _providerDisplayName {
    final name = (_providerIdentityType == 'company'
            ? _providerCompanyName
            : _providerName) ??
        widget.providerName;
    return name?.trim().isNotEmpty == true ? name!.trim() : 'غير متوفر';
  }

  /// Translucent white box on the blue hero (المبلغ / الموعد النهائي).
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

  Widget _hero(ProviderOpportunityModel opportunity, bool matchesMe) {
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
          if (matchesMe) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.white.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'يناسب مهاراتك',
                style: AppTextStyles.captionBold.copyWith(
                  color: AppColors.white,
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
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
                  '${opportunity.paymentAmount.toStringAsFixed(0)} ريال',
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
        ],
      ),
    );
  }

  Widget _skillChip(String name, {required bool mine}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: mine
            ? AppColors.successLight
            : AppColors.honey.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mine) ...[
            const Icon(
              Icons.check_rounded,
              size: 15,
              color: AppColors.successDark,
            ),
            const SizedBox(width: 4),
          ],
          Text(
            name,
            style: AppTextStyles.captionBold.copyWith(
              color: mine ? AppColors.successDark : AppColors.textBrown,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _skills(ProviderOpportunityModel opportunity) {
    if (opportunity.requiredSkills.isEmpty) {
      return Text('لم يتم تحديد مهارات', style: AppTextStyles.bodySmall);
    }
    final catalog = _catalog;
    if (catalog == null) {
      return const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    final ids = catalog.idsFor(opportunity.requiredSkills);
    final missing = ids.where((id) => !_mySkillIds.contains(id)).toList();
    final mine = ids.where(_mySkillIds.contains).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final id in missing)
              _skillChip(catalog.nameOf(id), mine: false),
            for (final id in mine) _skillChip(catalog.nameOf(id), mine: true),
          ],
        ),
        if (mine.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'المهارات المعلّمة بالأخضر موجودة في حسابك.',
            style: AppTextStyles.caption,
          ),
        ],
      ],
    );
  }

  Widget _provider() {
    if (_isLoadingProvider) {
      return const Center(child: CircularProgressIndicator());
    }
    final name = _providerDisplayName;
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: const BoxDecoration(
            color: AppColors.honey,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            name.characters.first,
            style: AppTextStyles.titleBold.copyWith(fontSize: 18),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: AppTextStyles.titleBold.copyWith(fontSize: 16),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              ReputationBadge(
                userId: widget.opportunity.providerId,
                iconSize: 18,
                style: AppTextStyles.labelBold,
                showCount: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Agreement: the checkbox stays locked until the agreement was opened.
  Widget _agreement() {
    final canTick = _agreementOpened && !_isApplying;
    return BarSectionCard(
      title: 'اتفاقية الخدمة',
      icon: Icons.verified_user_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: HoneycombPageScaffold.sheetColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Checkbox(
                  value: _agreedToServiceAgreement,
                  activeColor: AppColors.primaryBlue,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                  onChanged: canTick
                      ? (value) => setState(() {
                          _agreedToServiceAgreement = value ?? false;
                          _errorMessage = null;
                        })
                      : null,
                ),
                Text('أوافق على ', style: AppTextStyles.labelBold),
                GestureDetector(
                  onTap: _isApplying ? null : _openAgreement,
                  child: Text(
                    'اتفاقية الخدمة',
                    style: AppTextStyles.link.copyWith(
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.primaryBlue,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!_agreementOpened) ...[
            const SizedBox(height: 8),
            Text(
              'الرجاء فتح الاتفاقية أولًا لتتمكن من الموافقة.',
              style: AppTextStyles.caption.copyWith(color: AppColors.grey),
            ),
          ],
          if (_errorMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              _errorMessage!,
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
            ),
          ],
        ],
      ),
    );
  }

  Widget _applyBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed:
                _isApplying || _applicationSubmitted || _isCheckingApplication
                ? null
                : _apply,
            style: ElevatedButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: _isApplying
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      color: AppColors.white,
                      strokeWidth: 2,
                    ),
                  )
                : Text(
                    _applicationSubmitted ? 'تم التقديم' : 'التقديم على الفرصة',
                  ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final opportunity = widget.opportunity;
    final catalog = _catalog;
    final matchesMe = catalog != null &&
        catalog
            .idsFor(opportunity.requiredSkills)
            .any(_mySkillIds.contains);

    return HoneycombPageScaffold(
      title: 'تفاصيل الفرصة',
      headerHeight: 170,
      sheetTopGap: 44,
      titleSize: 24,
      sheetPadding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      bottomBar: _applyBar(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 24),
          _hero(opportunity, matchesMe),
          const SizedBox(height: 14),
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
            child: _skills(opportunity),
          ),
          const SizedBox(height: 14),
          BarSectionCard(
            title: 'مقدم الفرصة',
            icon: Icons.person_outline_rounded,
            child: _provider(),
          ),
          const SizedBox(height: 14),
          _agreement(),
        ],
      ),
    );
  }
}
