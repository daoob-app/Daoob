import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/bar_section_card.dart';
import '../../../core/widgets/honeycomb_page_scaffold.dart';
import '../../../core/widgets/image_viewer_page.dart';
import '../../../core/widgets/link_tile.dart';
import '../../../services/application_service.dart';
import '../../../services/file_service.dart';
import '../../../services/opportunity_service.dart';
import '../../../services/work_service.dart';
import '../../chat/widgets/chat_entry_button.dart';
import '../../work/dispute_request_sheet.dart';
import '../../work/work_rules.dart';
import '../../work/work_submission_model.dart';
import '../../work/work_widgets.dart';
import '../../../core/widgets/app_confirm_dialog.dart';
import 'seeker_application_item.dart';
import 'seeker_submit_work_view.dart';
import '../../provider/applicants/applicant_labels.dart';
import '../../provider/applicants/applicant_work_timeline.dart';
import '../opportunities/seeker_opportunity_details_view.dart';
import '../../ratings/rating_card_bits.dart';

/// Seeker -- تفاصيل الطلب: الحالة + مسار العمل + الفرصة + العمل المسلّم.
///
/// نفس شكل ملف المتقدم عند مقدم الفرصة (بطاقات بيضاء ونفس شريط
/// مسار العمل)، عشان الطرفين يشوفون نفس المرحلة بنفس الشكل.
class SeekerApplicationDetailsView extends StatefulWidget {
  const SeekerApplicationDetailsView({super.key, required this.item});

  final SeekerApplicationItem item;

  @override
  State<SeekerApplicationDetailsView> createState() =>
      _SeekerApplicationDetailsViewState();
}

class _SeekerApplicationDetailsViewState
    extends State<SeekerApplicationDetailsView> {
  final ApplicationService _applicationService = ApplicationService();
  bool _isCancelling = false;

  /// اسم مقدم الفرصة وتقييمه من provider_public_profiles (نفس مصدر
  /// شاشة تفاصيل الفرصة).
  String? _providerName;
  String? _providerIdentityType;
  String? _providerCompanyName;
  bool _isLoadingProvider = true;

  /// الصور المسلّمة، تُفك مرة وحدة بدل كل build.
  late final List<Uint8List> _images = widget.item.application.submittedImages
      .map(FileService.base64ToBytes)
      .whereType<List<int>>()
      .map(Uint8List.fromList)
      .toList();

  /// The versions this Seeker delivered, newest first, and the files of
  /// the latest one (always open to their owner).
  List<WorkSubmission> _submissions = const [];
  WorkOriginals? _latestOriginals;

  @override
  void initState() {
    super.initState();
    _loadProvider();
    if (widget.item.application.isAccepted) _loadWork();
  }

  Future<void> _loadWork() async {
    final work = WorkService();
    try {
      final submissions = await work.getSubmissions(widget.item.application.id);
      WorkOriginals? originals;
      if (submissions.isNotEmpty) {
        originals = await work.getOriginals(
          applicationId: widget.item.application.id,
          version: submissions.first.version,
          imageCount: submissions.first.imageCount,
        );
      }
      if (!mounted) return;
      setState(() {
        _submissions = submissions;
        _latestOriginals = originals;
      });
    } catch (_) {
      // The section shows what it has; pulling the list again retries.
    }
  }

  Future<void> _loadProvider() async {
    final opportunity = widget.item.opportunity;
    if (opportunity == null || opportunity.providerId.isEmpty) {
      // Called from initState: no setState needed before the first build.
      _isLoadingProvider = false;
      return;
    }
    try {
      final profile = await OpportunityService().getProviderPublicProfile(
        opportunity.providerId,
      );
      if (!mounted) return;
      setState(() {
        _providerName = profile?['name'] as String?;
        _providerIdentityType = profile?['identityType'] as String?;
        _providerCompanyName = profile?['companyName'] as String?; 
        _isLoadingProvider = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingProvider = false);
    }
  }

  /// يمنع الضغط مرتين على «تسليم العمل» من فتح شاشتين.
  bool _isOpeningSubmit = false;

  /// يمنع فتح نافذة الاعتراض مرتين.
  bool _isOpeningDispute = false;

  /// «الاعتراض على طلب التعديل»: بعد الإرسال نرجع للقائمة وهي تحدّث
  /// نفسها وتظهر الطلب «معلّق».
  Future<void> _openDispute() async {
    if (_isOpeningDispute) return;
    _isOpeningDispute = true;
    final sent = await DisputeRequestSheet.show(
      context,
      application: widget.item.application,
    );
    _isOpeningDispute = false;
    if (!sent || !mounted) return;

    // Returns at once and stays on screen after the page closes.
    AppMessageDialog.success(
      context,
      title: 'أُرسل الاعتراض',
      message:
          'ستراجع الإدارة وصف الفرصة وطلب التعديل وتقرر. موعد التسليم متوقف '
          'حتى القرار.',
    );
    Navigator.pop(context, false);
  }

  /// The dispute part of «مسار العمل»: the request, the dispute's state,
  /// and the button. The button stays visible while there is a revision
  /// request; when it can't be used it is greyed out, with the reason
  /// under it.
  List<Widget> _disputeSection() {
    final application = widget.item.application;
    final stage = widget.item.stage;
    final showRequest =
        stage == WorkStage.revision && application.revisionNote.isNotEmpty;
    // Only the Admin's decision (with their note) is shown here. While
    // the dispute is open, «حالة الطلب» above already says so once.
    final showDispute =
        !application.isDisputeOpen &&
        (application.disputeStatus == DisputeStatus.upheld ||
            application.currentRevisionDisputed);
    final showButton = application.isAccepted &&
        stage == WorkStage.revision &&
        application.revisionsUsed > 0;
    final unavailable = WorkService.disputeUnavailableReason(application);

    return [
      if (showRequest && !application.isDisputeOpen) ...[
        const SizedBox(height: 14),
        RevisionRequestBox(
          note: application.revisionNote,
          revisionsUsed: application.revisionsUsed,
          maxRevisions: application.maxRevisions,
        ),
      ],
      if (showDispute) ...[
        const SizedBox(height: 14),
        DisputeStatusBox(
          status: application.disputeStatus,
          reason: application.disputeReason,
          adminNote: application.disputeAdminNote,
          openedAt: application.disputeOpenedAt,
          decidedAt: application.disputeDecidedAt,
          forSeeker: true,
        ),
      ],
      if (showButton) ...[
        const SizedBox(height: 12),
        OutlinedButton.icon(
          // null = greyed out by the theme, like the other disabled buttons.
          onPressed: unavailable == null ? _openDispute : null,
          icon: const Icon(Icons.gavel_rounded),
          label: const Text('الاعتراض على طلب التعديل'),
        ),
        // Open or decided dispute: «حالة الطلب» / the decision box
        // already explain the grey button.
        if (unavailable != null &&
            !application.isDisputeOpen &&
            !application.currentRevisionDisputed) ...[
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline, size: 16, color: AppColors.grey),
              const SizedBox(width: 6),
              Expanded(
                child: Text(unavailable, style: AppTextStyles.caption),
              ),
            ],
          ),
        ],
      ],
    ];
  }

  Future<void> _cancel() async {
        final confirmed = await AppConfirmDialog.show(
      context,
      title: 'إلغاء التقديم',
      message: 'هل تريد إلغاء تقديمك على هذه الفرصة؟',
      confirmLabel: 'إلغاء التقديم',
      isDanger: true,
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isCancelling = true);

    try {
      await _applicationService.cancelApplication(widget.item.application.id);

      if (!mounted) return;

            AppMessageDialog.success(
        context,
        title: 'تم إلغاء التقديم',
        message: 'تم إلغاء تقديمك على هذه الفرصة بنجاح.',
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      setState(() => _isCancelling = false);

            AppMessageDialog.error(
        context,
        title: 'تعذر إلغاء التقديم',
        message: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<void> _openSubmitWork() async {
    if (_isOpeningSubmit) return;
    _isOpeningSubmit = true;

    final submitted = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => SeekerSubmitWorkView(
          applicationId: widget.item.application.id,
          opportunity: widget.item.opportunity,
        ),
      ),
    );

    _isOpeningSubmit = false;
    if (!mounted) return;

    // نرجع لقائمة «طلباتي»، وهي تحدّث نفسها وتظهر الطلب «بانتظار الاعتماد».
    if (submitted == true) Navigator.pop(context, false);
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  /// One row of «مسار العمل»: a light-blue icon tile, the grey label
  /// and the value in bold brown.
  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.grey,
                fontSize: 15,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTextStyles.labelBold.copyWith(fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }

  /// Rows separated by thin lines.
  Widget _rows(List<Widget> rows) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const Divider(height: 1, color: AppColors.lightGrey),
          rows[i],
        ],
      ],
    );
  }

  /// The provider's shown name: the company for a company, else the
  /// person's name.
  String? get _providerDisplayName {
    final name = _providerIdentityType == 'company'
        ? _providerCompanyName
        : _providerName;
    return name?.trim().isNotEmpty == true ? name!.trim() : null;
  }

  /// Gradient for the status card: two shades of the status colour, like
  /// the payment card. «قيد المراجعة» is honey, too light for white text,
  /// so it uses the blue.
  LinearGradient _statusGradient(String status) {
    final base = status == 'pending' || status == 'accepted'
        ? AppColors.primaryBlue
        : SeekerApplicationLabels.statusColor(status);
    return LinearGradient(
      colors: [base, Color.lerp(base, AppColors.white, 0.35)!],
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
    );
  }

  /// «حالة الطلب»: a coloured card. A completed one shows the amount
  /// added to the wallet; otherwise the status in big letters.
  Widget _statusCard(String status) {
    final application = widget.item.application;
    final opportunity = widget.item.opportunity;
    final completed = status == WorkStage.approved || status == 'completed';
    final gradient = _statusGradient(status);
    final white = AppColors.white;
    final soft = AppColors.white.withValues(alpha: 0.88);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'حالة الطلب',
                        style: AppTextStyles.labelBold.copyWith(color: soft),
                      ),
                    ),
                    if (completed)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.white.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          SeekerApplicationLabels.statusLabel(status),
                          style: AppTextStyles.captionBold.copyWith(
                            color: white,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  completed && opportunity != null
                      ? '+ ${opportunity.paymentAmount.toStringAsFixed(0)} ريال'
                      : SeekerApplicationLabels.statusLabel(status),
                  style: AppTextStyles.heading.copyWith(
                    color: white,
                    fontSize: completed ? 30 : 26,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  SeekerApplicationLabels.statusHint(status),
                  style: AppTextStyles.body.copyWith(color: soft, height: 1.6),
                ),
                // A kind message replaces the reason when another
                // applicant was chosen (statusKey 'filled').
                if (status == 'rejected' &&
                    application.rejectionReason.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'سبب الرفض',
                          style: AppTextStyles.labelBold.copyWith(color: white),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          application.rejectionNote.isNotEmpty
                              ? '${ApplicantLabels.rejectionReason(application.rejectionReason)}: ${application.rejectionNote}'
                              : ApplicantLabels.rejectionReason(
                                  application.rejectionReason,
                                ),
                          style: AppTextStyles.bodySmall.copyWith(color: soft),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  'تاريخ التقديم ${_formatDate(application.appliedAt)}',
                  style: AppTextStyles.bodySmall.copyWith(color: soft),
                ),
              ],
            ),

    );
  }

  /// الصور المسلّمة كمصغّرات؛ الضغط يفتحها بالشاشة الكاملة (تكبير،
  /// تصغير، حفظ) — نفس العارض اللي عند مقدم الفرصة.
  Widget _imagesGrid() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.zoom_in_rounded, size: 16, color: AppColors.grey),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'اضغط على الصورة لتكبيرها أو حفظها',
                style: AppTextStyles.caption,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _images.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
          ),
          itemBuilder: (context, index) {
            return GestureDetector(
              onTap: () => ImageViewerPage.open(
                context,
                images: _images,
                initialIndex: index,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.memory(
                  _images[index],
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    color: AppColors.lightGrey,
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.broken_image_outlined,
                      color: AppColors.grey,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final application = widget.item.application;
    final opportunity = widget.item.opportunity;
    final status = widget.item.statusKey;

    return HoneycombPageScaffold(
      title: 'تفاصيل الطلب',
      headerHeight: 170,
      sheetTopGap: 44,
      titleSize: 24,
      sheetPadding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _statusCard(status),

            // مسار العمل: نفس الشريط اللي عند مقدم الفرصة.
            if (application.status == 'accepted') ...[
              const SizedBox(height: 14),
              _WhiteSectionCard(
                title: 'مسار العمل',
                icon: Icons.trending_up_rounded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ApplicantWorkTimeline(
                      submitted: application.hasSubmittedWork,
                      approved: widget.item.stage == WorkStage.approved,
                      stage: widget.item.stage,
                      revisionsUsed: application.revisionsUsed,
                      maxRevisions: application.maxRevisions,
                    ),
                    const SizedBox(height: 14),
                    const Divider(height: 1, color: AppColors.lightGrey),
                    _rows([
                      if (widget.item.dueAt != null &&
                          WorkStage.canSubmit(widget.item.stage))
                        _infoRow(
                          Icons.timer_outlined,
                          'موعد التسليم',
                          application.isDisputeOpen
                              ? 'متوقف حتى قرار الإدارة'
                              : '${_formatDate(widget.item.dueAt!)} · ${WorkClock.remaining(widget.item.dueAt!.difference(DateTime.now()))}',
                        ),
                      _infoRow(
                        Icons.edit_outlined,
                        'التعديلات',
                        '${application.revisionsUsed} من ${application.maxRevisions}',
                      ),
                      if (application.submittedAt != null)
                        _infoRow(
                          Icons.upload_rounded,
                          'تاريخ التسليم',
                          _formatDate(application.submittedAt!),
                        ),
                      if (application.approvedAt != null)
                        _infoRow(
                          Icons.check_rounded,
                          'تاريخ الاعتماد',
                          _formatDate(application.approvedAt!),
                        ),
                    ]),
                    if (widget.item.stage == WorkStage.approved &&
                        application.approvalReason.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        WorkLabels.approvalReason(application.approvalReason),
                        style: AppTextStyles.caption,
                      ),
                    ],
                    ..._disputeSection(),
                    // The chat only while the work is in progress.
                    if (!WorkStage.isFinal(widget.item.stage)) ...[
                      const SizedBox(height: 14),
                      ChatEntryButton(
                        opportunityId: application.opportunityId,
                      ),
                    ],
                  ],
                ),
              ),
              if (widget.item.stage == WorkStage.approved)
                MyRatingCard(
                  opportunityId: application.opportunityId,
                  toSeeker: false,
                  padding: const EdgeInsets.only(top: 14),
                ),
            ],

            const SizedBox(height: 14),

            // الفرصة
            _WhiteSectionCard(
              title: 'الفرصة',
              icon: Icons.work_outline_rounded,
              child: opportunity == null
                  ? Text('تعذر عرض تفاصيل الفرصة.', style: AppTextStyles.body)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          opportunity.title,
                          style: AppTextStyles.titleBold.copyWith(
                            fontSize: 17,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (_isLoadingProvider)
                          Text(
                            'جارٍ تحميل مقدم الفرصة…',
                            style: AppTextStyles.caption,
                          )
                        else
                          Text(
                            _providerDisplayName ?? 'مقدم فرصة',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.grey,
                            ),
                          ),
                        const SizedBox(height: 12),
                        InkWell(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => SeekerOpportunityDetailsView(
                                opportunity: opportunity,
                                providerName: _providerDisplayName,
                              ),
                            ),
                          ),
                          child: Text(
                            'عرض تفاصيل الفرصة',
                            style: AppTextStyles.link.copyWith(
                              fontSize: 15,
                              decoration: TextDecoration.underline,
                              decorationColor: AppColors.primaryBlue,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),

            // العمل المسلّم: يظهر فقط للطلب المقبول.
            if (application.status == 'accepted') ...[
              const SizedBox(height: 14),
              _WhiteSectionCard(
                title: 'العمل المسلّم',
                icon: Icons.inventory_2_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!application.hasSubmittedWork)
                      Text(
                        'لم يتم تسليم عمل بعد.',
                        style: AppTextStyles.bodySmall,
                      ),
                    // Delivered before versions existed.
                    for (final link in application.submittedLinks)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: LinkTile(link),
                      ),
                    if (_images.isNotEmpty) ...[
                      if (application.submittedLinks.isNotEmpty)
                        const SizedBox(height: 6),
                      _imagesGrid(),
                    ],
                    if (_submissions.isNotEmpty) ...[
                      SubmissionSummary(
                        submission: _submissions.first,
                        showPreviews: false,
                      ),
                      const SizedBox(height: 12),
                      if (_latestOriginals != null)
                        OriginalFilesView(originals: _latestOriginals!),
                      if (_submissions.length > 1) ...[
                        const SizedBox(height: 12),
                        Text(
                          'النسخ السابقة: ${_submissions.skip(1).map((s) => WorkLabels.version(s.version)).join('، ')}',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],

            // يظهر عند القبول وبعد كل طلب تعديل، ويختفي بعد التسليم
            // حتى يقرر مقدم الفرصة (منع التسليم المكرر).
            if (application.isAccepted &&
                WorkStage.canSubmit(widget.item.stage) &&
                !application.isDisputeOpen) ...[
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _openSubmitWork,
                  child: Text(
                    application.version == 0
                        ? 'تسليم العمل'
                        : 'رفع ${WorkLabels.version(application.version + 1)}',
                  ),
                ),
              ),
            ],
            if (status == 'pending') ...[
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                // Solid red with white text, like the «حذف الحساب» button.
                // The text style is left to the theme (AppTextStyles.button,
                // 16 pt) so the button keeps its original font size and height.
                child: ElevatedButton(
                  onPressed: _isCancelling ? null : _cancel,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: AppColors.white,
                  ),
                  child: _isCancelling
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.white,
                          ),
                        )
                      : const Text('إلغاء التقديم'),
                ),
              ),
            ],
          ],
        ),
    );
  }
}

/// White card with the honey bar, an icon and a title.
class _WhiteSectionCard extends StatelessWidget {
  const _WhiteSectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BarSectionCard(title: title, icon: icon, child: child);
  }
}

