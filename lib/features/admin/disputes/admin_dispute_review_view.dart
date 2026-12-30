import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/widgets/honeycomb_page_scaffold.dart';
import '../../../core/widgets/state_message_view.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/tip_box.dart';
import '../../work/work_rules.dart';
import '../../work/work_widgets.dart';
import '../models/admin_dispute_model.dart';
import '../widgets/admin_profile_header_card.dart';
import 'admin_dispute_decision_sheet.dart';
import 'admin_dispute_review_controller.dart';

/// Admin -- review one dispute of a revision request:
///   - the opportunity as it was published (what was agreed);
///   - the revision request the Seeker disputes;
///   - the Seeker's reason and explanation;
///   - the delivered version (watermarked preview);
///   - accept («قبول الاعتراض») or reject («رفض الاعتراض»), with a
///     reason both sides receive.
///
/// Same layout as the verification review screen. Always re-reads the
/// dispute; pops with `true` when a decision was saved, so the list
/// reloads.
class AdminDisputeReviewView extends StatefulWidget {
  const AdminDisputeReviewView({super.key, required this.applicationId});

  final String applicationId;

  @override
  State<AdminDisputeReviewView> createState() => _AdminDisputeReviewViewState();
}

class _AdminDisputeReviewViewState extends State<AdminDisputeReviewView> {
  late final AdminDisputeReviewController _controller =
      AdminDisputeReviewController(applicationId: widget.applicationId);

  bool _isLoading = true;
  String? _loadError;

  /// Which button is busy while a decision is being saved.
  bool? _decidingUphold;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final error = await _controller.load();
    if (!mounted) return;

    final hasData = _controller.dispute != null;
    setState(() {
      _isLoading = false;
      _loadError = hasData ? null : error;
    });

    if (error != null && hasData) {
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

  void _close() => Navigator.pop(context, _controller.hasChanges);

  // ---------------------------------------------------------------
  // Decision
  // ---------------------------------------------------------------

  Future<void> _confirmAndDecide({required bool uphold}) async {
    final dispute = _controller.dispute;
    if (dispute == null || _controller.isDeciding) return;

    final seeker = dispute.seekerName.isNotEmpty ? dispute.seekerName : 'الباحث';
    final left = WorkClock.remaining(dispute.timeLeftWhenOpened);

    final note = await AdminDisputeDecisionSheet.show(
      context,
      title: uphold ? 'قبول الاعتراض؟' : 'رفض الاعتراض؟',
      message: uphold
          ? 'طلب التعديل خارج نطاق الفرصة: يُعتمد العمل المسلَّم لـ «$seeker» '
                'ويُضاف المبلغ إلى محفظته، ولا يُحتسب طلب التعديل. لا يمكن '
                'تغيير القرار بعد حفظه.'
          : 'طلب التعديل ضمن نطاق الفرصة: يكمل «$seeker» التعديل بالوقت الذي '
                'كان متبقيًا ($left) مع ${WorkRules.disputeExtraTime.inHours} '
                'ساعة إضافية، وإن لم يسلّم يُسجَّل إخفاق. لا يمكن تغيير القرار '
                'بعد حفظه.',
      confirmLabel: uphold ? 'قبول الاعتراض' : 'رفض الاعتراض',
      confirmColor: uphold ? AppColors.success : AppColors.error,
    );
    if (note == null || !mounted) return;

    setState(() => _decidingUphold = uphold);
    final error = await _controller.decide(uphold: uphold, note: note);
    if (!mounted) return;
    setState(() => _decidingUphold = null);

    if (error != null) {
      AppMessageDialog.error(context, title: 'تعذر حفظ القرار', message: error);
    } else {
      AppMessageDialog.success(
        context,
        title: uphold ? 'تم قبول الاعتراض واعتماد العمل' : 'تم رفض الاعتراض',
      );
    }
  }

  // ---------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _close();
      },
      child: HoneycombPageScaffold(
        title: 'مراجعة الاعتراض',
        onBack: _close,
        headerHeight: 170,
        sheetTopGap: 44,
        titleSize: 24,
        scrollable: true,
        onRefresh: _load,
        sheetPadding: EdgeInsets.zero,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_loadError != null) {
      return StateMessageView(
        imageAsset: 'assets/images/character/bee_hands_on_hips.png',
        title: 'تعذر تحميل الاعتراض',
        message: _loadError!,
        onRetry: _retry,
      );
    }

    final dispute = _controller.dispute;
    if (_controller.notFound || dispute == null) {
      return StateMessageView(
        imageAsset: 'assets/images/character/bee_back_view.png',
        title: 'الاعتراض غير موجود',
        message: 'ربما حُذف الطلب بعد تحميل القائمة.',
        action: TextButton(
          onPressed: _close,
          child: const Text('العودة إلى القائمة'),
        ),
      );
    }

    // No scroll view here: the scaffold already provides one.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(dispute),
          const SizedBox(height: 16),
          if (_controller.isFromCache) ...[
            const TipBox(
              'هذه البيانات من النسخة المحفوظة على الجهاز وقد لا تكون محدثة. '
              'يرجى التحقق من الاتصال ثم السحب للأسفل للتحديث.',
              icon: Icons.cloud_off_outlined,
            ),
            const SizedBox(height: 16),
          ],
          _partiesCard(dispute),
          const SizedBox(height: 16),
          _opportunityCard(dispute),
          const SizedBox(height: 16),
          _requestCard(dispute),
          const SizedBox(height: 16),
          _seekerCard(dispute),
          const SizedBox(height: 16),
          _deliveryCard(dispute),
          const SizedBox(height: 24),
          _decisionSection(dispute),
        ],
      ),
    );
  }

  /// The blue header: the opportunity's title and the dispute's status.
  Widget _buildHeader(AdminDisputeModel dispute) {
    return AdminProfileHeaderCard(
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: AppColors.honey,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.gavel_rounded,
              size: 32,
              color: AppColors.textBrown,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dispute.title,
                  style: AppTextStyles.headingSmall.copyWith(
                    fontSize: 21,
                    height: 1.25,
                    color: AppColors.white,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StatusPill.verification(
                      status: WorkLabels.disputePillStatus(dispute.status),
                      label: WorkLabels.disputeStatus(dispute.status),
                    ),
                    if (dispute.isOpen)
                      const StatusPill(
                        label: WorkLabels.disputed,
                        icon: Icons.pause_circle_outline_rounded,
                        background: AppColors.honey,
                        foreground: AppColors.textBrown,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _partiesCard(AdminDisputeModel dispute) {
    final opportunity = dispute.opportunity;
    return _ReviewSectionCard(
      title: 'الأطراف',
      icon: Icons.people_outline_rounded,
      child: _ReviewDetailRows([
        _ReviewDetailRow(
          icon: Icons.person_outline_rounded,
          label: 'الباحث عن عمل',
          value: _ReviewDetailValueText(dispute.seekerName),
        ),
        _ReviewDetailRow(
          icon: Icons.business_center_outlined,
          label: 'مقدم الفرصة',
          value: _ReviewDetailValueText(dispute.providerName),
        ),
        if (opportunity != null)
          _ReviewDetailRow(
            icon: Icons.payments_outlined,
            label: 'قيمة الفرصة',
            value: _ReviewDetailValueText(
              '${opportunity.paymentAmount.toStringAsFixed(0)} ريال',
            ),
          ),
      ]),
    );
  }

  /// What was agreed: the opportunity exactly as it was published.
  Widget _opportunityCard(AdminDisputeModel dispute) {
    final opportunity = dispute.opportunity;
    return _ReviewSectionCard(
      title: 'وصف الفرصة المتفق عليه',
      icon: Icons.description_outlined,
      child: opportunity == null
          ? Text('حُذفت الفرصة ولا يمكن عرض وصفها.', style: AppTextStyles.body)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(opportunity.title, style: AppTextStyles.subheadingBold),
                const SizedBox(height: 8),
                Text(
                  opportunity.description.isEmpty
                      ? 'لا يوجد وصف.'
                      : opportunity.description,
                  style: AppTextStyles.body,
                ),
                const SizedBox(height: 10),
                Text(
                  'الموعد النهائي المنشور: ${formatWorkDate(opportunity.deadline)}',
                  style: AppTextStyles.caption,
                ),
              ],
            ),
    );
  }

  /// The revision request being disputed, as it was sent.
  Widget _requestCard(AdminDisputeModel dispute) {
    final application = dispute.application;
    final requestedAt = application.revisionRequestedAt;
    return _ReviewSectionCard(
      title: 'طلب التعديل المعترض عليه',
      icon: Icons.edit_note_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.peach.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.peach.withValues(alpha: 0.6)),
            ),
            child: Text(
              dispute.disputedRequest.isEmpty
                  ? 'لا يوجد نص لطلب التعديل.'
                  : dispute.disputedRequest,
              style: AppTextStyles.bodySmall,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            [
              WorkLabels.revisionOf(
                application.disputeRevision,
                application.maxRevisions,
              ),
              if (requestedAt != null && dispute.isOpen)
                'طُلب في ${formatWorkDateTime(requestedAt)}',
            ].join(' · '),
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }

  Widget _seekerCard(AdminDisputeModel dispute) {
    final application = dispute.application;
    final openedAt = application.disputeOpenedAt;
    return _ReviewSectionCard(
      title: 'اعتراض الباحث',
      icon: Icons.report_gmailerrorred_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ReviewDetailRows([
            _ReviewDetailRow(
              icon: Icons.help_outline_rounded,
              label: 'السبب',
              value: _ReviewDetailValueText(
                WorkLabels.disputeReason(application.disputeReason),
              ),
            ),
            if (openedAt != null)
              _ReviewDetailRow(
                icon: Icons.event_outlined,
                label: 'تاريخ الاعتراض',
                value: _ReviewDetailValueText(formatWorkDateTime(openedAt)),
              ),
          ]),
          const SizedBox(height: 14),
          Text('شرح الباحث', style: AppTextStyles.labelBold),
          const SizedBox(height: 6),
          Text(
            application.disputeNote.isEmpty
                ? 'لم يكتب الباحث شرحًا.'
                : application.disputeNote,
            style: AppTextStyles.body,
          ),
        ],
      ),
    );
  }

  /// The version the request was about.
  Widget _deliveryCard(AdminDisputeModel dispute) {
    final submission = dispute.latestSubmission;
    return _ReviewSectionCard(
      title: 'العمل المسلَّم',
      icon: Icons.inventory_2_outlined,
      child: submission == null
          ? Text('تعذر عرض النسخة المسلَّمة.', style: AppTextStyles.bodySmall)
          : SubmissionSummary(submission: submission),
    );
  }

  /// Accept / reject while the dispute is open; the decision afterwards.
  Widget _decisionSection(AdminDisputeModel dispute) {
    final application = dispute.application;
    if (!dispute.isOpen) {
      return DisputeStatusBox(
        status: application.disputeStatus,
        reason: '',
        adminNote: application.disputeAdminNote,
        decidedAt: application.disputeDecidedAt,
        forSeeker: false,
      );
    }

    final isBusy = _decidingUphold != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TipBox(
          'قارن وصف الفرصة بطلب التعديل: إن كان المطلوب عملًا مختلفًا عن '
          'المتفق عليه فاقبل الاعتراض، وإن كان تعديلًا على العمل نفسه فارفضه.',
          icon: Icons.balance_rounded,
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.success,
            foregroundColor: AppColors.white,
          ),
          onPressed: isBusy ? null : () => _confirmAndDecide(uphold: true),
          icon: _decidingUphold == true
              ? _buttonSpinner()
              : const Icon(Icons.check_circle_outline_rounded),
          label: const Text('قبول الاعتراض'),
        ),
        const SizedBox(height: 10),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.error,
            foregroundColor: AppColors.white,
          ),
          onPressed: isBusy ? null : () => _confirmAndDecide(uphold: false),
          icon: _decidingUphold == false
              ? _buttonSpinner()
              : const Icon(Icons.cancel_outlined),
          label: const Text('رفض الاعتراض'),
        ),
      ],
    );
  }

  Widget _buttonSpinner() {
    return const SizedBox(
      width: 20,
      height: 20,
      child: CircularProgressIndicator(color: AppColors.white, strokeWidth: 2),
    );
  }
}

// The section card is the verification review screen's own look (kept
// private there); the detail rows follow the app's usual info rows.

class _ReviewSectionCard extends StatelessWidget {
  const _ReviewSectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x100E3859),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 5,
                height: 25,
                decoration: BoxDecoration(
                  color: AppColors.honey,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(width: 9),
              Icon(icon, size: 20, color: AppColors.primaryBlue),
              const SizedBox(width: 6),
              Expanded(child: Text(title, style: AppTextStyles.titleBold)),
            ],
          ),
          const SizedBox(height: 17),
          child,
        ],
      ),
    );
  }
}

class _ReviewDetailRows extends StatelessWidget {
  const _ReviewDetailRows(this.rows);

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (int i = 0; i < rows.length; i++) ...[
        if (i != 0)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, thickness: 1, color: Color(0xFFEBEEF2)),
          ),
        rows[i],
      ],
    ],
  );
}

class _ReviewDetailRow extends StatelessWidget {
  const _ReviewDetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final Widget value;

  // Same as the info rows elsewhere in the app (e.g. «تفاصيل الطلب»):
  // a plain primary-blue icon, grey label, brown value.
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: AppColors.primaryBlue, size: 21),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          label,
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.grey),
        ),
      ),
      const SizedBox(width: 8),
      Flexible(
        flex: 2,
        child: Align(alignment: Alignment.centerLeft, child: value),
      ),
    ],
  );
}

class _ReviewDetailValueText extends StatelessWidget {
  const _ReviewDetailValueText(this.value);

  final String value;

  @override
  Widget build(BuildContext context) => Text(
    value.isEmpty ? 'غير متوفر' : value,
    textAlign: TextAlign.start,
    softWrap: true,
    style: AppTextStyles.labelBold.copyWith(color: AppColors.textBrown),
  );
}
