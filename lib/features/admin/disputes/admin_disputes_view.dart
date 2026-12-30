import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/widgets/segmented_tabs.dart';
import '../../../core/widgets/state_message_view.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/tip_box.dart';
import '../../auth/landing/honeycomb_background.dart';
import '../../work/work_rules.dart';
import '../../work/work_widgets.dart';
import '../models/admin_dispute_model.dart';
import '../widgets/admin_empty_state.dart';
import 'admin_dispute_review_view.dart';
import 'admin_disputes_controller.dart';

/// Admin -- «الاعتراضات»: Seekers' disputes of revision requests, with
/// a status filter الكل | قيد المراجعة | مقبول | مرفوض. Tapping one
/// opens its review screen, where the Admin compares the opportunity
/// with the request and decides.
///
/// Same layout as the verification requests tab (honeycomb header,
/// segmented tabs, «عدد النتائج», white cards).
class AdminDisputesView extends StatefulWidget {
  const AdminDisputesView({super.key});

  @override
  State<AdminDisputesView> createState() => _AdminDisputesViewState();
}

class _AdminDisputesViewState extends State<AdminDisputesView> {
  final AdminDisputesController _controller = AdminDisputesController();

  bool _isLoading = true;

  /// Only set when there is no list to show at all (first load failed).
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadDisputes();
  }

  Future<void> _loadDisputes() async {
    final error = await _controller.loadDisputes();
    if (!mounted) return;

    setState(() {
      _isLoading = false;
      _loadError = _controller.hasLoaded ? null : error;
    });

    if (error != null && _controller.hasLoaded) {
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
    await _loadDisputes();
  }

  Future<void> _openReview(AdminDisputeModel dispute) async {
    // Guards against a double tap pushing the same screen twice.
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            AdminDisputeReviewView(applicationId: dispute.applicationId),
      ),
    );
    // A decision was made (or the dispute changed): reload so it moves
    // to its new status tab.
    if (changed == true && mounted) await _loadDisputes();
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;

    // Drawn here instead of the shared page scaffold, for the same
    // reason as the verifications tab: it lives inside a tab.
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _sheetColor,
        body: Column(
          children: [
            SizedBox(
              height: topPadding + 92,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const DecoratedBox(
                    decoration: BoxDecoration(gradient: _headerGradient),
                  ),
                  const HoneycombBackground(enterDelay: Duration.zero),
                  Padding(
                    padding: EdgeInsets.only(top: topPadding),
                    child: Center(
                      child: Text(
                        'الاعتراضات',
                        style: AppTextStyles.heading.copyWith(
                          color: AppColors.white,
                          fontSize: 24,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(36),
                ),
                child: Container(
                  width: double.infinity,
                  color: _sheetColor,
                  child: _buildBody(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Same cream-blue as the shared scaffold's sheet.
  static const Color _sheetColor = Color(0xFFF5F9FF);

  static const LinearGradient _headerGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.primaryBlue, Color(0xFF8CCBFF), Color(0xFFC9E4FF)],
    stops: [0.0, 0.65, 1.0],
  );

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_loadError != null) {
      return StateMessageView(
        imageAsset: 'assets/images/character/bee_hands_on_hips.png',
        title: 'تعذر تحميل الاعتراضات',
        message: _loadError!,
        onRetry: _retry,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_controller.isFromCache)
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: TipBox(
              'هذه البيانات من النسخة المحفوظة على الجهاز وقد لا تكون محدثة. '
              'يرجى التحقق من الاتصال ثم السحب للأسفل للتحديث.',
              icon: Icons.cloud_off_outlined,
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: SegmentedTabs<AdminDisputeFilter>(
            tabs: [
              for (final filter in AdminDisputeFilter.values)
                SegmentedTab(value: filter, label: _filterLabel(filter)),
            ],
            selected: _controller.statusFilter,
            onChanged: (filter) =>
                setState(() => _controller.statusFilter = filter),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(
            'عدد النتائج: ${_controller.visibleDisputes.length}',
            style: AppTextStyles.captionSemiBold,
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadDisputes,
            child: _buildList(_controller.visibleDisputes),
          ),
        ),
      ],
    );
  }

  static String _filterLabel(AdminDisputeFilter filter) {
    final status = AdminDisputesController.statusValue(filter);
    return status == null ? 'الكل' : WorkLabels.disputeStatus(status);
  }

  Widget _buildList(List<AdminDisputeModel> disputes) {
    if (disputes.isEmpty) {
      return SizedBox(
        width: double.infinity,
        child: AdminEmptyState(
          title: _emptyTitle(),
          message: _emptyMessage(),
        ),
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      itemCount: disputes.length,
      separatorBuilder: (_, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) => _disputeCard(disputes[index]),
    );
  }

  String _emptyTitle() {
    switch (_controller.statusFilter) {
      case AdminDisputeFilter.all:
        return 'لا توجد اعتراضات';
      case AdminDisputeFilter.open:
        return 'لا توجد اعتراضات قيد المراجعة';
      case AdminDisputeFilter.upheld:
        return 'لا توجد اعتراضات مقبولة';
      case AdminDisputeFilter.rejected:
        return 'لا توجد اعتراضات مرفوضة';
    }
  }

  String _emptyMessage() {
    switch (_controller.statusFilter) {
      case AdminDisputeFilter.all:
        return 'ستظهر هنا اعتراضات الباحثين على طلبات التعديل.';
      case AdminDisputeFilter.open:
        return 'ستظهر هنا الاعتراضات الجديدة لتراجعها.';
      case AdminDisputeFilter.upheld:
        return 'ستظهر هنا الاعتراضات التي قبلتها الإدارة.';
      case AdminDisputeFilter.rejected:
        return 'ستظهر هنا الاعتراضات التي رفضتها الإدارة.';
    }
  }

  Widget _disputeCard(AdminDisputeModel dispute) {
    final application = dispute.application;
    final openedAt = application.disputeOpenedAt;
    final seeker = dispute.seekerName.isNotEmpty
        ? dispute.seekerName
        : 'باحث بدون اسم';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openReview(dispute),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: AppColors.honey,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.gavel_rounded,
                  color: AppColors.textBrown,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dispute.title,
                      style: AppTextStyles.labelBold,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      openedAt == null
                          ? seeker
                          : '$seeker · ${formatWorkDate(openedAt)}',
                      style: AppTextStyles.caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    // The status only; the reason is in the details.
                    // Same pill colours as the verification statuses.
                    StatusPill.verification(
                      status: WorkLabels.disputePillStatus(dispute.status),
                      label: WorkLabels.disputeStatus(dispute.status),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded, color: AppColors.grey),
            ],
          ),
        ),
      ),
    );
  }
}
