import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/count_text.dart';
import '../../../core/widgets/segmented_tabs.dart';
import '../../../core/widgets/state_message_view.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../services/application_service.dart';
import '../../../services/opportunity_service.dart';
import '../../../services/work_service.dart';
import '../../chat/widgets/chat_entry_button.dart';
import '../../work/work_rules.dart';
import '../../work/work_widgets.dart';
import 'seeker_submit_work_view.dart';
import 'seeker_application_item.dart';
import 'seeker_application_details_view.dart';
import '../../auth/landing/honeycomb_background.dart';
import '../../ratings/rating_card_bits.dart';

class SeekerApplicationsView extends StatefulWidget {
  const SeekerApplicationsView({super.key, this.initialFilter});

  /// The tab that opens the page. null = «الكل».
  final SeekerApplicationFilter? initialFilter;
  @override
  State<SeekerApplicationsView> createState() => _SeekerApplicationsViewState();
}

class _SeekerApplicationsViewState extends State<SeekerApplicationsView> {
  final ApplicationService _applicationService = ApplicationService();
  final OpportunityService _opportunityService = OpportunityService();

  late Future<List<SeekerApplicationItem>> _future;
  final Set<String> _cancelledIds = {};
  SeekerApplicationFilter? _filter; // null = عرض الكل
  List<SeekerApplicationItem> _items = [];

  List<SeekerApplicationItem> get _activeItems =>
      _items.where((i) => !_cancelledIds.contains(i.application.id)).toList();
  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
    _future = _load();
  }

  Future<List<SeekerApplicationItem>> _load() async {
    var applications = await _applicationService.getSeekerApplications();

    // Time-based changes (auto-approval after the review window, a
    // missed deadline) are written here if nobody did yet, so the cards
    // and the wallet agree. Best effort.
    final work = WorkService();
    applications = await Future.wait(
      applications.map((application) async {
        if (!application.isAccepted ||
            WorkStage.isFinal(application.storedStage)) {
          return application;
        }
        return await work.settle(application.id) ?? application;
      }),
    );

    final items = await Future.wait(
      applications.map((application) async {
        final opportunity = await _opportunityService.getOpportunityById(
          application.opportunityId,
        );

        return SeekerApplicationItem(
          application: application,
          opportunity: opportunity,
        );
      }),
    );

    if (mounted) setState(() => _items = items);

    return items;
  }

  Future<void> _refresh() async {
    final future = _load();
    setState(() => _future = future);

    try {
      await future;
    } catch (_) {
      // The error is shown by the FutureBuilder below.
    }
  }

  bool _isOpeningSubmit = false;

  /// «تسليم العمل» / «رفع النسخة الثانية» straight from the card.
  Future<void> _openSubmit(SeekerApplicationItem item) async {
    if (_isOpeningSubmit) return;
    _isOpeningSubmit = true;
    final submitted = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => SeekerSubmitWorkView(
          applicationId: item.application.id,
          opportunity: item.opportunity,
        ),
      ),
    );
    _isOpeningSubmit = false;
    if (!mounted) return;
    if (submitted == true) await _refresh();
  }

  Future<void> _openDetails(SeekerApplicationItem item) async {
    final cancelled = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => SeekerApplicationDetailsView(item: item),
      ),
    );

    if (!mounted) return;

    if (cancelled == true) {
      setState(() => _cancelledIds.add(item.application.id));
    }

    await _refresh();
  }

  /// الكل | قيد المراجعة | الحالية | السابقة, in the app's segmented
  /// tab bar (same look as the Admin's users tabs). "الكل" is the null
  /// filter, so every application shows. The number of results in the
  /// selected tab is shown under the bar as "عدد النتائج", like the
  /// Admin screens.
  Widget _buildFilters() {
    int countOf(SeekerApplicationFilter value) =>
        _activeItems.where((i) => i.category == value).length;

    final resultCount = _filter == null
        ? _activeItems.length
        : countOf(_filter!);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedTabs<SeekerApplicationFilter?>(
            tabs: [
              const SegmentedTab(value: null, label: 'الكل'),
              for (final value in SeekerApplicationFilter.values)
                SegmentedTab(
                  value: value,
                  label: SeekerApplicationLabels.filterLabel(value),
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

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FF),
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
          'طلباتي',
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
        children: [
          if (_activeItems.isNotEmpty) _buildFilters(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: FutureBuilder<List<SeekerApplicationItem>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return SizedBox(
                      width: double.infinity,
                      child: StateMessageView(
                        imageAsset:
                            'assets/images/character/bee_looking_right.png',
                        title: 'تعذر تحميل طلباتك',
                        message: 'تحقق من اتصالك بالإنترنت ثم حاول مرة أخرى.',
                        onRetry: _refresh,
                      ),
                    );
                  }

                  final allItems =
                      (snapshot.data ?? [])
                          .where(
                            (i) => !_cancelledIds.contains(i.application.id),
                          )
                          .toList()
                        ..sort(
                          (a, b) => b.application.appliedAt.compareTo(
                            a.application.appliedAt,
                          ),
                        );

                  final items = _filter == null
                      ? allItems
                      : allItems.where((i) => i.category == _filter).toList();

                  if (items.isEmpty) {
                    final emptyBecauseOfFilter = allItems.isNotEmpty;

                    return SizedBox(
                      width: double.infinity,
                      child: StateMessageView(
                        imageAsset:
                            'assets/images/character/bee_looking_right.png',
                        title: emptyBecauseOfFilter
                            ? 'لا توجد طلبات في هذه الفئة'
                            : 'لا توجد طلبات بعد',
                        message: emptyBecauseOfFilter
                            ? 'جرّب فئة أخرى، أو اضغطي على الفلتر المختار لإلغائه.'
                            : 'ستظهر هنا الفرص اللي تقدمت عليها. اسحب للتحديث.',
                      ),
                    );
                  }

                  return ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return _ApplicationCard(
                        item: item,
                        formatDate: _formatDate,
                        onTap: () => _openDetails(item),
                        onSubmit: () => _openSubmit(item),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ApplicationCard extends StatelessWidget {
  const _ApplicationCard({
    required this.item,
    required this.formatDate,
    required this.onSubmit,
    this.onTap,
  });

  final SeekerApplicationItem item;
  final String Function(DateTime) formatDate;
  final VoidCallback? onTap;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final opportunity = item.opportunity;
    final status = item.statusKey;

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(
                color: SeekerApplicationLabels.statusColor(status),
                width: 5,
              ),
            ),
          ),
          padding: const EdgeInsets.all(17),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        StatusBadge(
                          label: SeekerApplicationLabels.statusLabel(status),
                          color: SeekerApplicationLabels.statusColor(status),
                        ),
                        if (item.isCompleted)
                          RatedBadge(
                            applicationId: item.application.id,
                            toSeeker: false,
                            padding: const EdgeInsetsDirectional.only(
                              start: 8,
                            ),
                          ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    Text(
                      opportunity?.title ?? 'فرصة محذوفة',
                      style: AppTextStyles.subheadingBold,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),

                    const SizedBox(height: 12),

                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (opportunity != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlue.withValues(
                                alpha: 0.15,
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.payments_outlined,
                                  size: 18,
                                  color: AppColors.primaryBlue,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${opportunity.paymentAmount.toStringAsFixed(0)} ريال',
                                  style: AppTextStyles.bodySmall.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.lightGrey.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.event_outlined,
                                size: 18,
                                color: AppColors.primaryBlue,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'قدّمت في ${formatDate(item.application.appliedAt)}',
                                style: AppTextStyles.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    // The work, once accepted: where it is, and the
                    // action of that stage next to the chat.
                    if (item.application.isAccepted && opportunity != null)
                      ..._workSection(context),
                  ],
                ),
              ),

              if (onTap != null) ...[
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right_rounded, color: AppColors.grey),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _workSection(BuildContext context) {
    final application = item.application;
    final stage = item.stage;
    final due = item.dueAt;
    // Hidden by itself while the chat is closed.
    final chat = ChatEntryButton(opportunityId: application.opportunityId);

    Widget line(String text, {Color? color}) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(text, style: AppTextStyles.caption.copyWith(color: color)),
    );

    Widget submitButton(String label) => SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onSubmit,
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Text(label),
      ),
    );

    switch (stage) {
      case WorkStage.working:
        return [
          if (due != null)
            line(
              'التسليم قبل ${formatWorkDateTime(due)} · يتبقّى '
              '${WorkClock.remaining(due.difference(DateTime.now()))}',
            ),
          const SizedBox(height: 12),
          submitButton('تسليم العمل'),
          const SizedBox(height: 10),
          chat,
        ];
      // «معلّق» on the status pill says it all, like the other statuses,
      // and the chat is closed while the Admin reviews.
      case WorkStage.revision when application.isDisputeOpen:
        return const [];
      // «معلّق» on the status pill says it all, like the other statuses,
      // and the chat is closed while the Admin reviews.
      case WorkStage.revision when application.isDisputeOpen:
        return const [];
      case WorkStage.revision:
        return [
          if (due != null)
            line(
              'رفع النسخة قبل ${formatWorkDateTime(due)} · يتبقّى '
              '${WorkClock.remaining(due.difference(DateTime.now()))}',
              color: application.extendedAt != null ? AppColors.peach : null,
            ),
          const SizedBox(height: 12),
          submitButton('رفع ${WorkLabels.version(application.version + 1)}'),
          const SizedBox(height: 10),
          chat,
        ];
      case WorkStage.submitted:
        final at = application.submittedAt;
        return [
          line(
            at == null
                ? 'لا يوجد إجراء الآن، بانتظار قرار مقدم الفرصة.'
                : 'سُلّمت ${WorkLabels.version(application.version)} · يُعتمد '
                      'تلقائيًا بعد ${WorkClock.remaining(WorkRules.autoApprovalAt(at).difference(DateTime.now()))} '
                      'إن لم يراجعها.',
          ),
          // The chat is closed while the version waits for review.
        ];
      case WorkStage.approved:
        return [
          RateWideButton(
            applicationId: application.id,
            opportunityId: application.opportunityId,
            ratedId: item.opportunity?.providerId ?? '',
            approvedAt: application.approvedAt,
          ),
        ];
      // «مكتمل» on the status pill is enough; the amount is in the
      // wallet's history.
      case WorkStage.failed:
        return [
          line(
            'انتهى الموعد دون تسليم، وسُجّل إخفاق على حسابك.',
            color: AppColors.error,
          ),
        ];
      default:
        return const [];
    }
  }
}
