import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/widgets/honeycomb_app_bar.dart';
import '../../../core/widgets/state_message_view.dart';
import '../../../core/widgets/tip_box.dart';
import '../../ratings/rate_person_sheet.dart';
import '../../ratings/rating_prompt.dart';
import '../../../services/applicant_review_service.dart';
import '../../../services/file_service.dart';
import '../../../services/work_service.dart';
import '../../seeker/models/seeker_application_model.dart';
import '../../work/revision_request_sheet.dart';
import '../../work/work_rules.dart';
import '../../work/work_submission_model.dart';
import '../../work/work_widgets.dart';
import '../models/opportunity_applicant_model.dart';
import '../models/provider_opportunity_model.dart';
import 'applicant_assets.dart';
import 'applicant_decision_sheets.dart';
import 'applicant_match_ring.dart';
import 'applicant_work_timeline.dart';

/// Provider -- «عرض العمل»: the delivered versions of the accepted
/// Seeker, and the decision on the latest one.
///
/// Before approval the Provider sees watermarked, low-quality previews
/// and how many links / original images were delivered -- enough to
/// judge, not enough to use (the Seeker delivered before being paid).
/// Approving opens the originals and moves the money to the Seeker's
/// wallet. A revision opens the chat again for it.
///
/// Pops `true` when something changed (approved / revision asked).
class ProviderSubmittedWorkView extends StatefulWidget {
  const ProviderSubmittedWorkView({
    super.key,
    required this.opportunity,
    required this.applicant,
    this.onApprove,
  });

  final ProviderOpportunityModel opportunity;
  final OpportunityApplicantModel applicant;

  /// Kept for older callers; approval goes through WorkService.
  final Future<String?> Function()? onApprove;

  @override
  State<ProviderSubmittedWorkView> createState() =>
      _ProviderSubmittedWorkViewState();
}

class _ProviderSubmittedWorkViewState extends State<ProviderSubmittedWorkView> {
  final WorkService _work = WorkService();
  final ApplicantReviewService _review = ApplicantReviewService();

  /// Changes after a rating is sent, so the rating card reloads.
  int _ratingVersion = 0;

  SeekerApplicationModel? _application;
  List<WorkSubmission> _submissions = const [];
  WorkOriginals? _originals;
  String? _originalsError;

  bool _isLoading = true;
  String? _loadError;
  bool _changed = false;

  Timer? _ticker;

  String get _applicationId => widget.applicant.applicationId;

  @override
  void initState() {
    super.initState();
    _load();
    // The countdowns («يُعتمد تلقائيًا بعد…») stay right while open.
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = _application == null;
      _loadError = null;
    });
    try {
      // Time-based changes first (approval after the review window,
      // a missed deadline), so the screen never offers a stale decision.
      final settled = await _work.settle(_applicationId);
      final application = settled ?? await _work.getApplication(_applicationId);
      final submissions = await _work.getSubmissions(_applicationId);

      WorkOriginals? originals;
      String? originalsError;
      if (application != null &&
          application.workApproved &&
          submissions.isNotEmpty) {
        try {
          originals = await _work.getOriginals(
            applicationId: _applicationId,
            version: submissions.first.version,
            imageCount: submissions.first.imageCount,
          );
        } on WorkException catch (e) {
          originalsError = e.message;
        }
      }

      if (!mounted) return;
      if (settled != null && settled.storedStage != _application?.storedStage) {
        _changed = _application != null;
      }
      setState(() {
        _application = application;
        _submissions = submissions;
        _originals = originals;
        _originalsError = originalsError;
        _isLoading = false;
      });
    } on WorkException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = e.message;
      });
    }
  }

  String get _stage =>
      _application?.stageAt(opportunityDeadline: widget.opportunity.deadline) ??
      '';

  bool get _canDecide =>
      _application != null &&
      _application!.storedStage == WorkStage.submitted &&
      _stage == WorkStage.submitted;

  Future<void> _approve() async {
    final approved = await ApproveWorkSheet.show(
      context,
      applicantName: widget.applicant.fullName,
      onConfirm: () async {
        try {
          await _review.approveWork(
            applicationId: _applicationId,
            opportunityId: widget.opportunity.id,
          );
          return null;
        } on ApplicantReviewException catch (e) {
          return e.message;
        }
      },
    );
    if (!approved || !mounted) return;
    _changed = true;
    await AppMessageDialog.success(
      context,
      title: ApplicantMessages.workApproved,
      message: ApplicantMessages.workApprovedHint,
      autoClose: const Duration(seconds: 3),
    );
    await _load();
    if (!mounted) return;

    // Right after approval: offer the rating. «لاحقًا» just closes it,
    // and a failure here never affects the approval or the payment.
    final rated = await RatingFlow.show(
      context,
      applicationId: _applicationId,
      opportunityId: widget.opportunity.id,
      ratedId: widget.applicant.seekerId,
      toSeeker: true,
      personLabel: 'الباحث',
      personName: widget.applicant.fullName,
      approvedAt: DateTime.now(),
    );
    if (rated && mounted) setState(() => _ratingVersion++);
  }

  Future<void> _askRevision() async {
    final application = _application;
    if (application == null) return;
    final result = await RevisionRequestSheet.show(
      context,
      application: application,
      dueAt: application.dueOr(widget.opportunity.deadline),
    );
    if (result == null || !mounted) return;
    _changed = true;
    final extended = result.extendedTo;
    await AppMessageDialog.success(
      context,
      title: 'تم إرسال طلب التعديل',
      message: extended == null
          ? 'وصل الطلب إلى الباحث في المحادثة، وفُتحت المحادثة لمناقشته.'
          : 'وصل الطلب إلى الباحث، ومُدّد موعد التسليم حتى '
                '${formatWorkDateTime(extended)}.',
      autoClose: const Duration(seconds: 3),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F9FF),
        appBar: HoneycombAppBar(
          title: 'مراجعة التسليم',
          onBack: () => Navigator.pop(context, _changed),
        ),
        bottomNavigationBar: _canDecide ? _decisionBar() : null,
        body: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_loadError != null) {
      return StateMessageView(
        imageAsset: 'assets/images/character/bee_hands_on_hips.png',
        title: ApplicantMessages.loadWorkFailed,
        message: _loadError!,
        onRetry: _load,
      );
    }
    final application = _application;
    if (application == null) {
      return const StateMessageView(
        imageAsset: ApplicantAssets.waiting,
        title: ApplicantMessages.applicationNotFound,
        message: ApplicantMessages.applicationNotFoundHint,
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          _header(),
          const SizedBox(height: 14),
          _timelineCard(application),
          const SizedBox(height: 14),
          ..._content(application),
        ],
      ),
    );
  }

  Widget _header() {
    final applicant = widget.applicant;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          ApplicantMatchRing(
            score: applicant.matchScore,
            initial: applicant.initial,
            avatarAsset: applicant.avatarAsset,
            size: 58,
          ),
          const SizedBox(width: 12),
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
                const SizedBox(height: 4),
                Text(
                  widget.opportunity.title,
                  style: AppTextStyles.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _timelineCard(SeekerApplicationModel application) {
    final stage = _stage;
    final due = application.dueOr(widget.opportunity.deadline);
    return WorkSectionCard(
      title: 'مسار العمل',
      icon: Icons.timeline_rounded,
      trailing: _stageChip(stage, disputed: application.isDisputeOpen),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ApplicantWorkTimeline(
            submitted: application.hasSubmittedWork,
            approved: stage == WorkStage.approved,
            stage: stage,
            revisionsUsed: application.revisionsUsed,
            maxRevisions: application.maxRevisions,
          ),
          const SizedBox(height: 14),
          Text(
            application.revisionsUsed == 0
                ? 'لم يُستخدم أي تعديل · متاح ${application.maxRevisions}'
                : 'التعديلات المستخدمة: ${application.revisionsUsed} من ${application.maxRevisions}',
            style: AppTextStyles.caption,
          ),
          if (WorkStage.canSubmit(stage) && due != null) ...[
            const SizedBox(height: 6),
            Text(
              application.isDisputeOpen
                  ? 'موعد التسليم متوقف حتى قرار الإدارة في الاعتراض.'
                  : 'موعد التسليم: ${formatWorkDateTime(due)} '
                        '(${WorkClock.remaining(due.difference(DateTime.now()))})',
              style: AppTextStyles.caption,
            ),
          ],
          if (application.extendedAt != null && WorkStage.canSubmit(stage)) ...[
            const SizedBox(height: 6),
            Text(
              'مُدّد الموعد ${WorkRules.extensionLength.inHours} ساعة لأن التعديل طُلب قرب الموعد.',
              style: AppTextStyles.caption.copyWith(color: AppColors.peach),
            ),
          ],
          if (application.isDisputeOpen ||
              application.disputeStatus == DisputeStatus.upheld ||
              application.currentRevisionDisputed) ...[
            const SizedBox(height: 12),
            DisputeStatusBox(
              status: application.disputeStatus,
              reason: application.disputeReason,
              adminNote: application.disputeAdminNote,
              openedAt: application.disputeOpenedAt,
              decidedAt: application.disputeDecidedAt,
              forSeeker: false,
            ),
          ],
        ],
      ),
    );
  }

  Widget _stageChip(String stage, {bool disputed = false}) {
    final color = disputed ? WorkLabels.disputedColor : WorkLabels.color(stage);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        disputed ? WorkLabels.disputed : WorkLabels.providerStage(stage),
        style: AppTextStyles.captionBold.copyWith(color: color),
      ),
    );
  }

  List<Widget> _content(SeekerApplicationModel application) {
    final stage = _stage;

    // Delivered before versions existed: the files are on the
    // application, as before (nothing to lock).
    if (_submissions.isEmpty && application.isLegacyDelivery) {
      return [_legacyDelivery(application)];
    }

    if (_submissions.isEmpty) {
      return [
        WorkSectionCard(
          title: 'التسليم',
          icon: Icons.inventory_2_outlined,
          child: Column(
            children: [
              Image.asset(
                ApplicantAssets.waiting,
                height: 110,
                errorBuilder: (context, error, stackTrace) => const Icon(
                  Icons.hourglass_empty_rounded,
                  size: 48,
                  color: AppColors.grey,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                stage == WorkStage.failed
                    ? 'انتهى الموعد دون تسليم'
                    : ApplicantMessages.workNotSubmittedYet,
                style: AppTextStyles.labelBold,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                stage == WorkStage.failed
                    ? 'يُعاد المبلغ كاملًا إلى وسيلة الدفع، ويمكنك إعادة نشر الفرصة من قائمة الفرص.'
                    : 'سيظهر العمل هنا فور رفعه. لا يحتاج الباحث إذنك للتسليم.',
                style: AppTextStyles.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ];
    }

    final latest = _submissions.first;
    final approved = stage == WorkStage.approved;
    final widgets = <Widget>[
      WorkSectionCard(
        title: approved ? 'العمل المعتمد' : 'معاينة العمل',
        icon: approved ? Icons.verified_outlined : Icons.visibility_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Once approved the watermarked preview is gone: the
            // original files take its place in the same card.
            SubmissionSummary(submission: latest, showPreviews: !approved),
            if (approved) ...[
              const SizedBox(height: 12),
              if (_originals != null)
                OriginalFilesView(originals: _originals!)
              else
                Text(
                  _originalsError ?? 'تعذر تحميل الملفات، اسحب للتحديث.',
                  style: AppTextStyles.bodySmall,
                ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 14),
    ];

    if (approved) {
      widgets.addAll([

        if (application.approvalReason.isNotEmpty)
          TipBox(
            WorkLabels.approvalReason(application.approvalReason),
            icon: Icons.verified_rounded,
          ),
        if (_originals != null && _originals!.links.isNotEmpty) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _shareByEmail(_originals!),
            icon: const Icon(Icons.mail_outline_rounded),
            label: const Text('مشاركة الروابط عبر البريد'),
          ),
        ],
      ]);
    } else {
      widgets.add(
        LockedOriginalsNote(
          linkCount: latest.linkCount,
          imageCount: latest.imageCount,
        ),
      );
    }

    // No chat button here: «طلب تعديل» sends its text to the chat.

    if (_submissions.length > 1) {
      widgets.addAll([
        const SizedBox(height: 14),
        WorkSectionCard(
          title: 'النسخ السابقة',
          icon: Icons.history_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final submission in _submissions.skip(1))
                Theme(
                  data: Theme.of(
                    context,
                  ).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: const EdgeInsets.only(bottom: 10),
                    title: Text(
                      WorkLabels.version(submission.version),
                      style: AppTextStyles.labelBold,
                    ),
                    subtitle: submission.submittedAt == null
                        ? null
                        : Text(
                            formatWorkDate(submission.submittedAt!),
                            style: AppTextStyles.caption,
                          ),
                    // After approval no watermarked preview is shown.
                    children: [
                      SubmissionSummary(
                        submission: submission,
                        showPreviews: !approved,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ]);
    }
    return widgets;
  }

  Widget _decisionBar() {
    final application = _application!;
    final left = application.revisionsLeft;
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElevatedButton(
            onPressed: _approve,
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.success),
            child: const Text('اعتماد العمل وفتح الملفات'),
          ),
          const SizedBox(height: 10),
          if (left > 0)
            OutlinedButton(
              onPressed: _askRevision,
              style: OutlinedButton.styleFrom(
                // Blue: a revision keeps the work going, it is not a
                // rejection (peach read like «delete»).
                foregroundColor: AppColors.primaryBlue,
                side: const BorderSide(color: AppColors.primaryBlue, width: 1.5),
              ),
              child: Text(
                application.nextRevisionIsLast
                    ? 'طلب التعديل الأخير'
                    : 'طلب تعديل (${WorkLabels.revisionsLeft(left)})',
              ),
            )
          else
            Text(
              'استُخدمت كل التعديلات المتفق عليها.',
              style: AppTextStyles.caption,
              textAlign: TextAlign.center,
            ),
        ],
      ),
    );
  }

  /// Applications delivered before versions existed.
  Widget _legacyDelivery(SeekerApplicationModel application) {
    final originals = WorkOriginals(
      version: 1,
      links: application.submittedLinks,
      images: [
        for (final image in application.submittedImages)
          if (FileService.base64ToBytes(image) case final bytes?)
            bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
      ],
    );
    return WorkSectionCard(
      title: 'العمل المُسلّم',
      icon: Icons.inventory_2_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OriginalFilesView(originals: originals),
          const SizedBox(height: 10),
          const TipBox(
            ApplicantMessages.workKeptForBoth,
            icon: Icons.lock_outline_rounded,
          ),
        ],
      ),
    );
  }

  Future<void> _shareByEmail(WorkOriginals originals) async {
    final body = StringBuffer()
      ..writeln('العمل المعتمد من ${widget.applicant.fullName}')
      ..writeln('الفرصة: ${widget.opportunity.title}')
      ..writeln()
      ..writeln('الروابط:');
    for (final link in originals.links) {
      body.writeln(link.trim());
    }
    final uri = Uri(
      scheme: 'mailto',
      query:
          'subject=${Uri.encodeComponent('عمل معتمد: ${widget.opportunity.title}')}'
          '&body=${Uri.encodeComponent(body.toString())}',
    );
    var opened = false;
    try {
      opened = await launchUrl(uri);
    } catch (_) {}
    if (!opened && mounted) {
      await AppMessageDialog.error(
        context,
        title: 'تعذر فتح البريد',
        message: 'ما وجدنا تطبيق بريد على الجهاز.',
      );
    }
  }
}
