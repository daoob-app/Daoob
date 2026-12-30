import 'package:flutter/material.dart';

import '../../../services/applicant_review_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/count_text.dart';
import '../../../core/widgets/honeycomb_app_bar.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/widgets/skill_chip.dart';
import '../../../core/widgets/state_message_view.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/tip_box.dart';
import '../../chat/widgets/chat_entry_button.dart';
import '../../payments/provider_payment_view.dart';
import '../../work/work_rules.dart';
import '../models/opportunity_applicant_model.dart';
import '../models/provider_opportunity_model.dart';
import 'applicant_decision_sheets.dart';
import 'applicant_labels.dart';
import 'applicant_match_ring.dart';
import 'applicant_work_timeline.dart';
import 'provider_applicant_profile_controller.dart';
import 'provider_submitted_work_view.dart';
import '../../ratings/reputation_badge.dart';
import '../../portfolio/public_portfolio_section.dart';

/// The soft shadow of the cards, the same as the opportunity cards.
const _cardShadow = [
  BoxShadow(color: Color(0x12000000), blurRadius: 10, offset: Offset(0, 2)),
];


/// Provider -- one applicant's profile: skills, availability,
/// portfolio and rating, with accept / reject at the bottom.
///
/// Pops `true` when a decision was taken, so the list behind it knows
/// to reload.
class ProviderApplicantProfileView extends StatefulWidget {
  const ProviderApplicantProfileView({
    super.key,
    required this.opportunity,
    required this.applicationId,
  });

  final ProviderOpportunityModel opportunity;
  final String applicationId;

  @override
  State<ProviderApplicantProfileView> createState() =>
      _ProviderApplicantProfileViewState();
}

class _ProviderApplicantProfileViewState
    extends State<ProviderApplicantProfileView> {
  late final ProviderApplicantProfileController _controller =
      ProviderApplicantProfileController(
        opportunity: widget.opportunity,
        applicationId: widget.applicationId,
      );

  bool _isLoading = true;
  String? _loadError;
  bool _decisionTaken = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final error = await _controller.load();
    if (!mounted) return;

    final hasData = _controller.applicant != null;

    setState(() {
      _isLoading = false;
      _loadError = hasData ? null : error;
    });

    if (error != null && hasData) {
      // The app's own message (no built-in SnackBar).
      AppMessageDialog.error(
        context,
        title: 'تعذر تحديث البيانات',
        message: error,
      );
    }
  }

  Future<void> _retry() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    await _load();
  }

  Future<void> _accept() async {
    final applicant = _controller.applicant;
    if (applicant == null) return;

    // 1. Confirm (nothing is charged yet).
    final confirmed = await AcceptApplicantSheet.show(
      context,
      applicantName: applicant.fullName,
      opportunity: widget.opportunity,
      confirmLabel: 'متابعة إلى الدفع',
      onConfirm: () async => null,
    );
    if (!confirmed || !mounted) return;

    // 2. Pay, then accept (the payment screen does both, in that order).
    final accepted = await ProviderPaymentView.open(
      context,
      opportunity: widget.opportunity,
      applicant: applicant,
    );
    if (!accepted || !mounted) {
      // The payment screen may have changed things (e.g. someone else
      // was accepted meanwhile): show the latest.
      if (mounted) await _load();
      return;
    }

    _decisionTaken = true;
    await AppMessageDialog.success(
      context,
      title: ApplicantMessages.applicantAccepted(applicant.fullName),
      message: ApplicantMessages.applicantAcceptedHint,
    );
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  Future<void> _reject() async {
    final applicant = _controller.applicant;
    if (applicant == null) return;

    final rejected = await RejectApplicantSheet.show(
      context,
      applicantName: applicant.fullName,
      onConfirm: ({required String reason, String note = ''}) =>
          _controller.reject(reason: reason, note: note),
    );

    if (!rejected || !mounted) return;

    _decisionTaken = true;
    await AppMessageDialog.success(
      context,
      title: ApplicantMessages.applicantRejected,
      message: ApplicantMessages.applicantRejectedHint,
    );
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  /// Approving and asking for revisions happen on the review screen,
  /// next to the delivered version.
  Future<void> _approveWork() async {
    final applicant = _controller.applicant;
    if (applicant == null) return;
    await _openSubmittedWork(applicant);
  }

  Future<void> _openSubmittedWork(OpportunityApplicantModel applicant) async {
    final approved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ProviderSubmittedWorkView(
          opportunity: widget.opportunity,
          applicant: applicant,
        ),
      ),
    );

    if (!mounted) return;
    if (approved == true) _decisionTaken = true;
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FF),
      appBar: HoneycombAppBar(
        title: 'ملف المتقدم',
        // Tells the list behind whether a decision was taken.
        onBack: () => Navigator.pop(context, _decisionTaken),
      ),
      body: _buildBody(),
      bottomNavigationBar: _buildActions(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_loadError != null) {
      return StateMessageView(
        imageAsset: 'assets/images/character/bee_hands_on_hips.png',
        title: ApplicantMessages.loadApplicantFailed,
        message: _loadError!,
        onRetry: _retry,
      );
    }

    final applicant = _controller.applicant;

    if (_controller.notFound || applicant == null) {
      return StateMessageView(
        imageAsset: 'assets/images/character/bee_back_view.png',
        title: ApplicantMessages.applicationNotFound,
        message: ApplicantMessages.applicationNotFoundHint,
        action: TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('العودة إلى القائمة'),
        ),
      );
    }

    final seeker = applicant.seeker;

    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(applicant),
            const SizedBox(height: 16),

            if (_controller.isFromCache) ...[
              TipBox(
                ApplicantMessages.staleDataBeforeDecision,
                icon: Icons.cloud_off_outlined,
              ),
              const SizedBox(height: 14),
            ],

            if (applicant.isAccepted) ...[
              // Chat with the accepted Seeker, only while the work is in
              // progress.
              if (!WorkStage.isFinal(
                applicant.stageAt(widget.opportunity.deadline),
              )) ...[
                ChatEntryButton(
                  opportunityId: applicant.opportunityId,
                  seekerId: applicant.seekerId,
                ),
                const SizedBox(height: 14),
              ],
              _buildWorkCard(applicant),
              const SizedBox(height: 14),
            ],

            // The reason comes first on a rejected application: it is what
            // the Provider opens this page to read.
            if (applicant.isRejected) ...[
              _sectionCard(
                title: applicant.isRejectedBecauseFilled
                    ? 'سبب الاعتذار'
                    : 'سبب الرفض',
                icon: applicant.isRejectedBecauseFilled
                    ? Icons.people_outline_rounded
                    : Icons.cancel_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ApplicantLabels.rejectionReason(applicant.rejectionReason),
                      style: AppTextStyles.labelBold,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      applicant.isRejectedBecauseFilled
                          ? ApplicantLabels.filledExplanation
                          : (applicant.rejectionNote.isEmpty
                              ? 'لم تُضف ملاحظة.'
                              : applicant.rejectionNote),
                      style: AppTextStyles.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            if (seeker == null)
              TipBox(
                ApplicantMessages.profileUnavailable,
                icon: Icons.warning_amber_rounded,
              )
            else ...[
              // Same chips as the Seeker's own profile (SkillChip), so a
              // skill looks the same on both screens.
              _sectionCard(
                title: 'المهارات',
                icon: Icons.workspace_premium_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (applicant.matchedSkills.isNotEmpty) ...[
                      Text(
                        'مطابقة لمتطلبات الفرصة',
                        style: _subLabelStyle,
                      ),
                      const SizedBox(height: 8),
                      _skillsWrap(
                        applicant.matchedSkills,
                        SkillChipTone.matched,
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (applicant.missingSkills.isNotEmpty) ...[
                      Text(
                        'متطلبات غير متوفرة لديه',
                        style: _subLabelStyle,
                      ),
                      const SizedBox(height: 8),
                      _skillsWrap(
                        applicant.missingSkills,
                        SkillChipTone.missing,
                      ),
                      const SizedBox(height: 14),
                    ],
                    Text('كل مهاراته', style: _subLabelStyle),
                    const SizedBox(height: 8),
                    if (applicant.skillNames.isEmpty)
                      Text('لم يضف مهارات بعد', style: AppTextStyles.bodySmall)
                    else
                      _skillsWrap(applicant.skillNames, SkillChipTone.normal),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Laid out exactly like the Seeker's own profile (حسابي):
              // the days as chips, then the period and the weekly hours.
              _sectionCard(
                title: 'التوفر',
                icon: Icons.calendar_month_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('الأيام', style: _subLabelStyle),
                    const SizedBox(height: 8),
                    seeker.availableDays.isEmpty
                        ? Text(
                            'لم يتم تحديد الأيام',
                            style: AppTextStyles.bodySmall,
                          )
                        : Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: seeker.availableDays
                                .map((day) => SkillChip(day))
                                .toList(),
                          ),
                    const Divider(height: 24),
                    _availabilityRow(
                      label: 'الفترة',
                      value: seeker.timePeriod.isEmpty
                          ? 'لم يتم تحديد الفترة'
                          : seeker.timePeriod,
                    ),
                    const Divider(height: 24),
                    _availabilityRow(
                      label: 'الساعات الأسبوعية',
                      value: '${seeker.weeklyHours} ساعة',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              _sectionCard(
                title: 'معرض الأعمال',
                icon: Icons.image_outlined,
                child: PublicPortfolioSection(seekerId: applicant.seekerId),
              ),
            ],


          ],
        ),
      ),
    );
  }


  /// On an accepted application: where the work is, and the way into
  /// the delivered versions («عرض العمل»).
  Widget _buildWorkCard(OpportunityApplicantModel applicant) {
    final application = applicant.application;
    final stage = applicant.stageAt(widget.opportunity.deadline);
    final submitted = applicant.hasSubmittedWork;
    final due = application?.dueOr(widget.opportunity.deadline);

    final String headline;
    switch (stage) {
      case WorkStage.submitted:
        headline =
            'وصلت ${WorkLabels.version(application?.version ?? 1)} وهي بانتظار مراجعتك';
      case WorkStage.revision when application?.isDisputeOpen == true:
        headline =
            '${WorkLabels.disputed}: اعترض الباحث على طلب التعديل والإدارة تراجعه';
      case WorkStage.revision:
        headline =
            'الباحث يعمل على ${WorkLabels.revisionOf(application?.revisionsUsed ?? 0, application?.maxRevisions ?? 0)}';
      case WorkStage.approved:
        headline = ApplicantMessages.workApproved;
      case WorkStage.failed:
        headline = 'انتهى الموعد دون تسليم';
      default:
        headline = ApplicantMessages.workNotSubmittedYet;
    }

    return _sectionCard(
      title: 'مسار العمل',
      icon: Icons.timeline_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ApplicantWorkTimeline(
            submitted: submitted,
            approved: stage == WorkStage.approved,
            stage: stage,
            revisionsUsed: application?.revisionsUsed ?? 0,
            maxRevisions: application?.maxRevisions ?? 0,
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: AppColors.lightGrey),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(
                stage == WorkStage.failed
                    ? Icons.cancel_outlined
                    : (submitted
                          ? Icons.check_circle_outline_rounded
                          : Icons.hourglass_empty_rounded),
                size: 20,
                color: WorkLabels.color(stage),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(headline, style: AppTextStyles.labelBold)),
            ],
          ),
          if (applicant.submittedAt != null) ...[
            const SizedBox(height: 6),
            Text(
              'آخر تسليم: ${_formatDate(applicant.submittedAt!)}',
              style: AppTextStyles.caption,
            ),
          ],
          if (WorkStage.canSubmit(stage) && due != null) ...[
            const SizedBox(height: 6),
            Text(
              application?.isDisputeOpen == true
                  ? 'موعد التسليم متوقف حتى قرار الإدارة'
                  : 'موعد التسليم: ${_formatDate(due)} · ${WorkClock.remaining(due.difference(DateTime.now()))}',
              style: AppTextStyles.caption,
            ),
          ],
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () => _openSubmittedWork(applicant),
            child: Text(
              stage == WorkStage.submitted ? 'مراجعة التسليم' : 'عرض العمل',
            ),
          ),
          if (stage == WorkStage.approved) ...[
            const SizedBox(height: 12),
            _approvedNote(applicant),
          ],
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${CountText.digits(date.day)}/'
        '${CountText.digits(date.month)}/'
        '${CountText.digits(date.year)}';
  }

  /// A white card like the other cards on this page: the match ring, the
  /// name, the rating and the date, the status, the match bar, and the
  /// opportunity this application is for.
  Widget _buildHeader(OpportunityApplicantModel applicant) {
    final applied =
        '${CountText.digits(applicant.appliedAt.day)}/'
        '${CountText.digits(applicant.appliedAt.month)}';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ApplicantMatchRing(
                score: applicant.matchScore,
                initial: applicant.initial,
                avatarAsset: applicant.avatarAsset,
                size: 76,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      applicant.fullName,
                      style: AppTextStyles.headingSmall.copyWith(
                        color: AppColors.textBrown,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        ReputationBadge(
                          userId: applicant.seekerId,
                          iconSize: 18,
                          style: AppTextStyles.captionBold,
                          showCount: true,
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'قُدّم $applied',
                            style: AppTextStyles.caption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    StatusPill.application(
                      status: applicant.status,
                      label: ApplicantLabels.status(applicant.status),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 28, color: AppColors.lightGrey),
          ApplicantMatchBar(score: applicant.matchScore),
          const Divider(height: 28, color: AppColors.lightGrey),
          Row(
            children: [
              const Icon(
                Icons.work_outline_rounded,
                size: 18,
                color: AppColors.primaryBlue,
              ),
              const SizedBox(width: 8),
              Text('قدّم على:', style: AppTextStyles.caption),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  widget.opportunity.title,
                  style: AppTextStyles.labelBold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget? _buildActions() {
    if (_isLoading || _loadError != null) return null;

    final applicant = _controller.applicant;
    if (applicant == null) return null;

    // Accepted + work delivered: the last step is the Provider's.
    if (_controller.canApproveWork) {
      return _bottomBar(
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _approveWork,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.success,
            ),
            child: const Text('مراجعة التسليم واعتماده'),
          ),
        ),
      );
    }

    if (!_controller.canDecide) {
      // A pending applicant on a filled opportunity still needs one line
      // explaining why there are no buttons. Every other read-only case
      // (accepted, rejected) already shows its status in the header, so
      // no footer is shown.
      if (!applicant.isPending) return null;

      return _bottomBar(
        child: Row(
          children: [
            const Icon(Icons.info_outline, size: 18, color: AppColors.grey),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                ApplicantMessages.opportunityAlreadyFilled,
                style: AppTextStyles.caption,
              ),
            ),
          ],
        ),
      );
    }

    return _bottomBar(
      // RTL: the first child sits on the right, where the user starts
      // reading -- so the main action (accept) comes first.
      child: Row(
        children: [
          Expanded(
            child: ElevatedButton(
              onPressed: _accept,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
                textStyle: AppTextStyles.labelBold,
              ),
              child: const Text('قبول المتقدم'),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 116,
            // Filled like accept, in the app's destructive red with
            // white text (same as «حذف الحساب» / «إلغاء التقديم»).
            child: ElevatedButton(
              onPressed: _reject,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: AppColors.white,
                textStyle: AppTextStyles.labelBold,
              ),
              child: const Text('رفض'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar({required Widget child}) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: child,
    );
  }

  Widget _approvedNote(OpportunityApplicantModel applicant) {
    final date = applicant.approvedAt;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.successLight,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.verified_rounded,
            size: 18,
            color: AppColors.successDark,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              [
                ApplicantMessages.workApproved,
                if (date != null) _formatDate(date),
              ].join(' '),
              style: AppTextStyles.captionBold.copyWith(
                color: AppColors.successDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _skillsWrap(List<String> skills, SkillChipTone tone) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: skills.map((skill) => SkillChip(skill, tone: tone)).toList(),
    );
  }

  /// Fixed labels (الأيام، الفترة، كل مهاراته، ...) are grey and what the
  /// Seeker entered is brown -- same as «تفاصيل الطلب» on the Seeker side.
  /// Same two styles as the Provider's «حسابي» (المجال / نبذة عن الشركة
  /// in grey, the bio itself in brown).
  static final TextStyle _subLabelStyle = AppTextStyles.caption.copyWith(
    fontWeight: FontWeight.w600,
  );
  static final TextStyle _valueStyle = AppTextStyles.body;

  /// Same row as the Seeker's own profile: the label on the right and
  /// the value on the left, plain text.
  Widget _availabilityRow({required String label, required String value}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: _subLabelStyle),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: _valueStyle,
          ),
        ),
      ],
    );
  }

  /// White section card, the same one the Seeker's own profile uses
  /// (honey bar + blue icon + title), so both screens look alike.
  Widget _sectionCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    // Plain white, like the opportunity cards on «الفرص» (a Material
    // Card would tint it slightly).
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: _cardShadow,
      ),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 6,
                  height: 20,
                  decoration: BoxDecoration(
                    color: AppColors.honey,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(icon, color: AppColors.primaryBlue, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: AppTextStyles.subheading.copyWith(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
    );
  }
}