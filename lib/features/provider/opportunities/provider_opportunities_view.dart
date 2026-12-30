import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/count_text.dart';
import '../../../core/widgets/segmented_tabs.dart';
import '../../../core/widgets/state_message_view.dart';
import '../applicants/applicant_assets.dart';
import '../../../core/widgets/tip_box.dart';
import '../models/provider_opportunity_model.dart';
import 'provider_opportunities_controller.dart';
import '../../../services/applicant_review_service.dart';
import '../applicants/provider_applicant_profile_view.dart';
import '../applicants/provider_applicants_view.dart';
import 'provider_opportunity_details_view.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../auth/landing/honeycomb_background.dart';
import '../../chat/widgets/chat_entry_button.dart';
import '../../seeker/models/seeker_application_model.dart';
import '../../work/work_rules.dart';
import '../applicants/provider_submitted_work_view.dart';
import 'provider_create_opportunity_view.dart';
import '../../ratings/rating_card_bits.dart';

class ProviderOpportunitiesView extends StatefulWidget {
  const ProviderOpportunitiesView({
    super.key,
    this.verificationStatus = 'approved',
  });

  /// The Provider's verificationStatus. Anything but 'approved' is the
  /// soft lock: the list still shows, but no new opportunity can be
  /// created until an Admin verifies the account.
  final String verificationStatus;

  @override
  State<ProviderOpportunitiesView> createState() =>
      _ProviderOpportunitiesViewState();
}

class _ProviderOpportunitiesViewState extends State<ProviderOpportunitiesView> {
  final ProviderOpportunitiesController _controller =
      ProviderOpportunitiesController();

  late Future<List<ProviderOpportunityModel>> _opportunitiesFuture;

  bool get _canCreate => widget.verificationStatus == 'approved';

  final TextEditingController _searchController = TextEditingController();

  /// The selected tab (null = «الكل») and the search text.
  OpportunityFilter? _filter;
  String _query = '';

  /// The last list that was loaded, to see what changed on a reload.
  List<ProviderOpportunityModel> _latest = const [];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Tapping the grey "إنشاء فرصة" button while locked.
  void _explainLock() {
    final rejected = widget.verificationStatus == 'rejected';
    AppMessageDialog.error(
      context,
      title: 'لا يمكن إنشاء فرصة حاليًا',
      message: rejected
          ? 'لم يتم توثيق حسابك من قبل المشرف.'
          : 'حسابك قيد المراجعة من قبل المشرف، ويمكنك إنشاء الفرص بعد توثيقه.',
    );
  }

  /// Why "إنشاء فرصة" is grey, shown above the list.
  Widget _lockBanner() {
    final rejected = widget.verificationStatus == 'rejected';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: TipBox(
        rejected
            ? 'لم يتم توثيق حسابك من قبل المشرف، لذلك لا يمكن إنشاء فرص حاليًا.'
            : 'حسابك قيد المراجعة من قبل المشرف. يمكنك إنشاء الفرص بعد توثيق الحساب.',
        icon: rejected ? Icons.cancel_outlined : Icons.schedule_rounded,
      ),
    );
  }

  @override
  void initState() {
    super.initState();

    // Keep the loaded list too, so _refreshAndJump can tell what changed.
    _opportunitiesFuture = _controller.loadOpportunities().then((list) {
      _latest = list;
      return list;
    });
  }

  Future<void> _refresh() async {
    setState(() {
      _opportunitiesFuture = _controller.loadOpportunities();
    });

    try {
      _latest = await _opportunitiesFuture;
    } catch (_) {
      // The list shows its own error message.
    }
  }

  /// Reloads after returning from a screen that can change an
  /// opportunity (create, accept, approve). If one is new or its status
  /// changed, jumps to the tab of its new status and clears the search.
  Future<void> _refreshAndJump() async {
    final before = {for (final o in _latest) o.id: o.status};

    try {
      await _refresh();
    } catch (_) {
      return; // the list shows its own error message
    }
    if (!mounted) return;

    OpportunityFilter? target;
    for (final opportunity in _latest) {
      if (before[opportunity.id] == opportunity.status) continue;
      target = _controller.filterFor(opportunity) ?? target;
    }

    if (target != null) {
      _searchController.clear();
      setState(() {
        _filter = target;
        _query = '';
      });
    }
  }

  Future<void> _openCreate() async {
    await Navigator.pushNamed(context, '/provider-create-opportunity');

    if (mounted) {
      _refreshAndJump();
    }
  }

  Future<void> _openDetails(ProviderOpportunityModel opportunity) async {
    final deleted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ProviderOpportunityDetailsView(opportunity: opportunity),
      ),
    );

    // true: the opportunity was deleted from the details page.
    if (deleted == true && mounted) {
      _refresh();
    }
  }

  /// The rejected applicants of an opportunity, with the reason shown on
  /// each card. Nothing changes there, so the list is not refreshed.
  void _openRejected(ProviderOpportunityModel opportunity) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProviderApplicantsView(
          opportunity: opportunity,
          rejectedOnly: true,
        ),
      ),
    );
  }

  bool _openingAccepted = false;

  /// Opens the profile of the accepted Seeker (work, approval) straight
  /// from the card.
  Future<void> _openAccepted(ProviderOpportunityModel opportunity) async {
    // Guards against a double tap while the applicants are loading.
    if (_openingAccepted) return;
    _openingAccepted = true;

    try {
      final accepted = await _controller.loadAcceptedApplicant(opportunity);
      if (!mounted) return;

      if (accepted == null) {
        AppMessageDialog.error(
          context,
          title: ApplicantMessages.applicationNotFound,
          message: ApplicantMessages.applicationNotFoundHint,
        );
        return;
      }

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ProviderApplicantProfileView(
            opportunity: opportunity,
            applicationId: accepted.applicationId,
          ),
        ),
      );
    } on ApplicantReviewException catch (e) {
      if (!mounted) return;
      AppMessageDialog.error(
        context,
        title: ApplicantMessages.loadApplicantsFailed,
        message: e.message,
      );
      return;
    } finally {
      _openingAccepted = false;
    }

    // The provider may have approved the work (the status changes).
    if (mounted) {
      _refreshAndJump();
    }
  }

  bool _openingWork = false;

  /// «عرض العمل» / «مراجعة التسليم» straight from the card.
  Future<void> _openWork(ProviderOpportunityModel opportunity) async {
    if (_openingWork) return;
    _openingWork = true;
    try {
      final accepted = await _controller.loadAcceptedApplicant(opportunity);
      if (!mounted) return;
      if (accepted == null) {
        AppMessageDialog.error(
          context,
          title: ApplicantMessages.applicationNotFound,
          message: ApplicantMessages.applicationNotFoundHint,
        );
        return;
      }
      await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => ProviderSubmittedWorkView(
            opportunity: opportunity,
            applicant: accepted,
          ),
        ),
      );
    } on ApplicantReviewException catch (e) {
      if (!mounted) return;
      AppMessageDialog.error(
        context,
        title: ApplicantMessages.loadWorkFailed,
        message: e.message,
      );
      return;
    } finally {
      _openingWork = false;
    }
    if (mounted) _refreshAndJump();
  }

  /// «إعادة نشر الفرصة»: the creation form with everything filled in
  /// again; only a new deadline and the agreement are needed.
  Future<void> _republish(ProviderOpportunityModel opportunity) async {
    if (!_canCreate) {
      _explainLock();
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProviderCreateOpportunityView(initial: opportunity),
      ),
    );
    if (mounted) _refreshAndJump();
  }

  Future<void> _openApplicants(ProviderOpportunityModel opportunity) async {
    // A draft has no applicants yet: publishing is what opens it for
    // applications, so there is nothing to review before that.
    if (opportunity.status != 'published' &&
        opportunity.status != 'inProgress' &&
        opportunity.status != 'completed' &&
        opportunity.status != 'expired') {
      AppMessageDialog.error(
        context,
        title: 'الفرصة غير منشورة',
        message: 'يرجى نشر الفرصة أولًا لاستقبال الطلبات.',
      );
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProviderApplicantsView(opportunity: opportunity),
      ),
    );

    // Accepting an applicant changes the opportunity's status and its
    // acceptedSeekerId, so the list is refreshed on return.
    if (mounted) {
      _refreshAndJump();
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  /// The hint says which tab the search is looking in.
  String _searchHint() {
    switch (_filter) {
      case null:
        return 'ابحث بعنوان الفرصة';
      case OpportunityFilter.published:
        return 'ابحث بعنوان الفرصة المنشورة';
      case OpportunityFilter.inProgress:
        return 'ابحث بعنوان الفرصة بحالة قيد التنفيذ';
      case OpportunityFilter.completed:
        return 'ابحث بعنوان الفرصة المكتملة';
      case OpportunityFilter.ended:
        return 'ابحث بعنوان الفرصة المنتهية';
    }
  }

  /// Search first, then the status tabs, like the Admin users list.
  Widget _buildSearchAndTabs(int resultCount) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: _searchHint(),
              prefixIcon: const Icon(Icons.search, color: AppColors.grey),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close, color: AppColors.grey),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    ),
            ),
          ),
          const SizedBox(height: 12),
          SegmentedTabs<OpportunityFilter?>(
            tabs: [
              const SegmentedTab(value: null, label: 'الكل'),
              for (final value in OpportunityFilter.values)
                SegmentedTab(
                  value: value,
                  label: ProviderOpportunitiesController.filterLabel(value),
                ),
            ],
            selected: _filter,
            onChanged: (value) => setState(() => _filter = value),
          ),
          const SizedBox(height: 8),
          Text(
            'عدد النتائج: ${CountText.digits(resultCount)}',
            style: AppTextStyles.captionSemiBold,
          ),
        ],
      ),
    );
  }

  /// Nothing matches the selected tab or the search.
  Widget _noResults() {
    final tab = _filter == null
        ? ''
        : ProviderOpportunitiesController.filterLabel(_filter!);
    final searching = _query.trim().isNotEmpty;

    // The same waiting bee as the applicants list. StateMessageView
    // scrolls, so pull-to-refresh still works on it.
    return StateMessageView(
      imageAsset: ApplicantAssets.waiting,
      title: searching ? 'لا توجد فرص مطابقة للبحث' : 'لا توجد فرص $tab',
      message: searching
          ? 'جرّب كلمة أخرى للبحث.'
          : 'ستظهر الفرص هنا عندما تصل إلى هذه الحالة.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FF),

      // Root tab inside ProviderNavigationView: never show the implicit
      // back arrow (it would pop the whole Provider home off the stack).
      appBar: AppBar(
        automaticallyImplyLeading: false,
        centerTitle: false,
        toolbarHeight: 76,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primaryBlue,
        flexibleSpace: const Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.primaryBlue,
                    Color(0xFF8CCBFF),
                    Color(0xFFC9E4FF),
                  ],
                  stops: [0.0, 0.65, 1.0],
                ),
              ),
            ),
            HoneycombBackground(enterDelay: Duration.zero),
          ],
        ),
        title: Text(
          'الفرص',
          style: AppTextStyles.heading.copyWith(
            color: AppColors.white,
            fontSize: 28,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(24),
          child: Container(
            height: 24,
            decoration: const BoxDecoration(
              color: Color(0xFFF5F9FF),
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
          ),
        ),
      ),

      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_canCreate) _lockBanner(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refresh,

              child: FutureBuilder<List<ProviderOpportunityModel>>(
                future: _opportunitiesFuture,

                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return const Center(child: Text('تعذر تحميل الفرص'));
                  }

                  final opportunities = snapshot.data ?? [];

                  if (opportunities.isEmpty) {
                    return ListView(
                      padding: const EdgeInsets.all(40),

                      children: [
                        const Icon(
                          Icons.work_outline,
                          size: 64,
                          color: AppColors.honey,
                        ),

                        const SizedBox(height: 15),

                        Center(
                          child: Text(
                            'لم تنشئ أي فرص بعد',
                            style: AppTextStyles.subheading,
                          ),
                        ),
                      ],
                    );
                  }

                  final visible = _controller.applyFilter(
                    opportunities,
                    filter: _filter,
                    query: _query,
                  );

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildSearchAndTabs(visible.length),
                      Expanded(
                        child: visible.isEmpty
                            ? _noResults()
                            : ListView.separated(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  8,
                                  20,
                                  120,
                                ),
                                itemCount: visible.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (context, index) {
                                  final opportunity = visible[index];

                                  return _OpportunityCard(
                                    opportunity: opportunity,
                                    application: _controller
                                        .applications[opportunity.id],
                                    formatDate: _formatDate,
                                    onOpenWork: () => _openWork(opportunity),
                                    onRepublish: () => _republish(opportunity),
                                    onViewApplicants: () =>
                                        _openApplicants(opportunity),
                                    onViewAccepted: () =>
                                        _openAccepted(opportunity),
                                    onViewRejected: () =>
                                        _openRejected(opportunity),
                                    onOpenDetails: () =>
                                        _openDetails(opportunity),
                                  );
                                },
                              ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),

      // Always shown. While the account is not verified (soft lock) it is
      // grey, and tapping it explains why instead of opening the form.
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _canCreate ? _openCreate : _explainLock,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: _canCreate
            ? AppColors.primaryBlue
            : AppColors.lightGrey,
        elevation: _canCreate ? null : 0,
        icon: Icon(
          Icons.add,
          color: _canCreate ? AppColors.white : AppColors.grey,
        ),

        label: Text(
          'إنشاء فرصة',
          style: _canCreate
              ? AppTextStyles.button
              : AppTextStyles.button.copyWith(color: AppColors.grey),
        ),
      ),
    );
  }
}

class _OpportunityCard extends StatelessWidget {
  const _OpportunityCard({
    required this.opportunity,
    required this.application,
    required this.formatDate,
    required this.onViewApplicants,
    required this.onViewAccepted,
    required this.onViewRejected,
    required this.onOpenDetails,
    required this.onOpenWork,
    required this.onRepublish,
  });

  final ProviderOpportunityModel opportunity;

  /// The accepted Seeker's application, when there is one.
  final SeekerApplicationModel? application;

  final String Function(DateTime) formatDate;

  final VoidCallback onViewApplicants;
  final VoidCallback onViewAccepted;
  final VoidCallback onViewRejected;
  final VoidCallback onOpenDetails;
  final VoidCallback onOpenWork;
  final VoidCallback onRepublish;

  /// The work stage right now ('' before anyone is accepted).
  String get _stage =>
      application?.stageAt(opportunityDeadline: opportunity.deadline) ?? '';

  @override
  Widget build(BuildContext context) {
    final stage = _stage;
    final unfilled = opportunity.expiredUnfilled;
    final ended =
        unfilled || opportunity.isExpired || stage == WorkStage.failed;
    final completed =
        !ended &&
        (opportunity.status == 'completed' || stage == WorkStage.approved);
    final inProgress =
        !ended && !completed && opportunity.status == 'inProgress';
    final isPublished = !ended && opportunity.status == 'published';

    final String statusLabel;
    final Color statusColor;
    // «منشورة» is a honey badge with dark honey text; the others are
    // their colour on a light tint of it.
    Color? badgeBackground;
    if (unfilled) {
      statusLabel = 'انتهت دون قبول';
      statusColor = AppColors.grey;
    } else if (ended) {
      statusLabel = 'غير مكتملة';
      statusColor = AppColors.grey;
    } else if (completed) {
      statusLabel = 'مكتملة';
      statusColor = AppColors.successDark;
    } else if (inProgress && application?.isDisputeOpen == true) {
      statusLabel = WorkLabels.disputedOpportunity;
      statusColor = WorkLabels.disputedColor;
    } else if (inProgress) {
      statusLabel = WorkLabels.providerStage(
        stage.isEmpty ? WorkStage.working : stage,
      );
      statusColor = AppColors.primaryBlue;
    } else if (isPublished) {
      statusLabel = 'منشورة';
      statusColor = AppColors.honeyDark;
      badgeBackground = AppColors.honey.withValues(alpha: 0.4);
    } else {
      statusLabel = 'مسودة';
      statusColor = AppColors.peach;
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onOpenDetails,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: ended ? const Color(0xFFF7F7F8) : AppColors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.07),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
          borderRadius: BorderRadius.circular(20),
        ),
        child: Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(
                color: isPublished ? AppColors.honey : statusColor,
                width: 5,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      opportunity.title,
                      style: AppTextStyles.subheadingBold,
                    ),
                  ),
                    if (completed && application != null)
                    RatedBadge(applicationId: application!.id),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color:
                          badgeBackground ??
                          statusColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      statusLabel,
                      style: AppTextStyles.captionBold.copyWith(
                        color: statusColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 16,
                    color: AppColors.grey,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _AmountAndDateBadges(
                amount: '${opportunity.paymentAmount.toStringAsFixed(0)} ريال',
                date: formatDate(
                  application?.dueOr(opportunity.deadline) ??
                      opportunity.deadline,
                ),
              ),
              if (_line(stage, unfilled: unfilled, ended: ended)
                  case final line?)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(line, style: AppTextStyles.caption),
                ),
              const SizedBox(height: 12),
              ..._actions(
                context,
                stage: stage,
                unfilled: unfilled,
                ended: ended,
                completed: completed,
                inProgress: inProgress,
                statusColor: statusColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// One short line under the badges saying what is happening.
  String? _line(String stage, {required bool unfilled, required bool ended}) {
    if (unfilled) {
      return 'انتهى الموعد ولم يُقبل أحد، ولم يُخصم أي مبلغ.';
    }
    if (ended) {
      return 'لم يُسلَّم العمل في الموعد، ويُعاد المبلغ كاملًا إلى وسيلة الدفع.';
    }
    final app = application;
    if (app == null) return null;
    switch (stage) {
      case WorkStage.submitted:
        final at = app.submittedAt;
        return at == null
            ? 'وصل التسليم، والمحادثة مغلقة حتى قرارك.'
            : 'وصل التسليم، والمحادثة مغلقة حتى قرارك. يُعتمد تلقائيًا بعد '
                  '${WorkClock.remaining(WorkRules.autoApprovalAt(at).difference(DateTime.now()))}.';
      case WorkStage.revision when app.isDisputeOpen:
        return 'اعترض الباحث على طلب التعديل · الموعد متوقف حتى قرار الإدارة';
      case WorkStage.revision:
        return '${WorkLabels.revisionOf(app.revisionsUsed, app.maxRevisions)} · '
            '${WorkLabels.revisionsLeft(app.revisionsLeft)}';
      case WorkStage.working:
        final due = app.dueOr(opportunity.deadline);
        return due == null
            ? null
            : 'الباحث يعمل الآن · يتبقّى ${WorkClock.remaining(due.difference(DateTime.now()))}';
      case WorkStage.approved:
        return WorkLabels.approvalReason(app.approvalReason);
      default:
        return null;
    }
  }

  List<Widget> _actions(
    BuildContext context, {
    required String stage,
    required bool unfilled,
    required bool ended,
    required bool completed,
    required bool inProgress,
    required Color statusColor,
  }) {
    if (unfilled || ended) {
      return [
        SizedBox(
          width: double.infinity,
          child: FilledButton.tonalIcon(
            onPressed: onRepublish,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.15),
              foregroundColor: AppColors.primaryBlue,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: const Icon(Icons.replay_rounded, size: 20),
            label: const Text('إعادة نشر الفرصة'),
          ),
        ),
        if (ended && !unfilled) ...[
          const SizedBox(height: 6),
          _smallLinks(context),
        ],
      ];
    }

    if (inProgress || completed) {
      return [
        // Full width, like «طلبات المتقدمين». The chat button sits
        // under it and hides itself while the chat is closed, so the
        // work button never shrinks to half.
        Row(
          children: [
            Expanded(
              flex: 3,
              child: SizedBox(
          width: double.infinity,
          child: FilledButton.tonalIcon(
            onPressed: onOpenWork,
            style: FilledButton.styleFrom(
              backgroundColor: statusColor.withValues(alpha: 0.15),
              foregroundColor: statusColor,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: Icon(
              stage == WorkStage.submitted
                  ? Icons.rate_review_outlined
                  : Icons.inventory_2_outlined,
              size: 20,
            ),
            label: Text(
              stage == WorkStage.submitted ? 'مراجعة التسليم' : 'عرض العمل',
            ),
          ),
        ),
            ),
            if (completed && application != null)
              RateSmallButton(
                applicationId: application!.id,
                opportunityId: opportunity.id,
                ratedId: application!.seekerId,
                approvedAt: application!.approvedAt,
              ),
          ],
        ),
        // The chat only while the work is in progress (and open).
        if (inProgress &&
            stage != WorkStage.submitted &&
            opportunity.acceptedSeekerId != null) ...[
          const SizedBox(height: 10),
          ChatEntryButton(
            opportunityId: opportunity.id,
            seekerId: opportunity.acceptedSeekerId,
          ),
        ],
        const SizedBox(height: 6),
        _smallLinks(context),
      ];
    }

    return [
      SizedBox(
        width: double.infinity,
        child: FilledButton.tonalIcon(
          onPressed: onViewApplicants,
          style: FilledButton.styleFrom(
            backgroundColor: statusColor.withValues(alpha: 0.15),
            foregroundColor: statusColor,
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          icon: const Icon(Icons.group_outlined, size: 20),
          label: const Text('طلبات المتقدمين'),
        ),
      ),
    ];
  }

  /// «ملف المقبول · المرفوضون» as two small links.
  Widget _smallLinks(BuildContext context) {
    return Row(
      children: [
        TextButton.icon(
          onPressed: onViewAccepted,
          icon: const Icon(Icons.person_outline, size: 18),
          label: const Text('ملف المقبول'),
        ),
        TextButton.icon(
          onPressed: onViewRejected,
          icon: const Icon(Icons.person_off_outlined, size: 18),
          label: const Text('المرفوضون'),
        ),
      ],
    );
  }
}

/// The amount and the deadline as small badges -- the same two badges
/// as the cards on «طلباتي» (blue tint for the amount, grey for the date).
class _AmountAndDateBadges extends StatelessWidget {
  const _AmountAndDateBadges({required this.amount, required this.date});

  final String amount;
  final String date;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _badge(
          icon: Icons.payments_outlined,
          text: amount,
          background: AppColors.lightGrey.withValues(alpha: 0.5),
        ),
        _badge(
          icon: Icons.event_outlined,
          text: date,
          background: AppColors.lightGrey.withValues(alpha: 0.5),
        ),
      ],
    );
  }

  Widget _badge({
    required IconData icon,
    required String text,
    required Color background,
    bool bold = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: AppColors.primaryBlue),
          const SizedBox(width: 6),
          Text(
            text,
            style: bold
                ? AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w700)
                : AppTextStyles.bodySmall,
          ),
        ],
      ),
    );
  }
}
