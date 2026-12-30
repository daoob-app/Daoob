import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/state_message_view.dart';
import '../../../core/widgets/status_badge.dart';
import 'seeker_opportunities_controller.dart';
import '../../auth/landing/honeycomb_background.dart';
import 'seeker_opportunity_details_view.dart';
import '../../../services/application_service.dart';
import '../models/seeker_application_model.dart';
import 'seeker_opportunity_filter.dart';
import 'seeker_opportunity_filter_sheet.dart';
import '../../ratings/reputation_badge.dart';


/// Seeker -- Opportunities tab: the published opportunities a Seeker can
/// browse. Opportunities matching the Seeker's skills come first and
/// carry a "يناسب مهاراتك" badge.
///
/// View only for now. Tapping a card is wired to [_openDetails], which
/// is intentionally empty: the details screen is built separately.
class SeekerOpportunitiesView extends StatefulWidget {
  const SeekerOpportunitiesView({super.key, this.onApplied});

  /// يُستدعى بعد نجاح التقديم (ينقل المستخدم لتبويب طلباتي).
  final VoidCallback? onApplied;
  @override
  State<SeekerOpportunitiesView> createState() =>
      _SeekerOpportunitiesViewState();
}

class _SeekerOpportunitiesViewState extends State<SeekerOpportunitiesView> {
  final SeekerOpportunitiesController _controller =
      SeekerOpportunitiesController();

  late Future<List<SeekerOpportunityItem>> _future;

  OpportunityFilter _filter = OpportunityFilter.none;
  Future<List<SeekerOpportunityItem>> _loadAvailableOpportunities() async {
    final results = await Future.wait([
      _controller.loadOpportunities(),
      ApplicationService().getSeekerApplications(),
    ]);

    final opportunities = results[0] as List<SeekerOpportunityItem>;
    final applications = results[1] as List<SeekerApplicationModel>;

    final appliedOpportunityIds = applications
        .map((application) => application.opportunityId)
        .toSet();

    return opportunities
        .where((item) => !appliedOpportunityIds.contains(item.opportunity.id))
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _future = _loadAvailableOpportunities();
  }

  Future<void> _refresh() async {
    final future = _loadAvailableOpportunities();
    setState(() => _future = future);

    try {
      await future;
    } catch (_) {
      // The error is shown by the FutureBuilder below.
    }
  }

  /// Hook for the opportunity details screen (next story). Receives the
  /// tapped opportunity; navigate to the details screen from here.

   Future<void> _openDetails(SeekerOpportunityItem item) async {
    final applied = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (context) => SeekerOpportunityDetailsView(
          opportunity: item.opportunity,
          providerName: item.providerName,
          providerRating: item.providerRating,
        ),
      ),
    );

    if (!mounted) return;

    if (applied == true) {
      widget.onApplied?.call();
    }

    await _refresh();
  }
  Future<void> _openFilter() async {
    final result = await showOpportunityFilterSheet(context, _filter);
    if (result == null || !mounted) return;
    setState(() => _filter = result);
  }
  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FF),

      // Root tab inside SeekerNavigationView: no back arrow.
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
                actions: [
          IconButton(
            tooltip: 'تصفية',
            onPressed: _openFilter,
            icon: Badge(
              isLabelVisible: _filter.isActive,
              backgroundColor: AppColors.peach,
              smallSize: 10,
              child: const Icon(
                Icons.tune_rounded,
                color: AppColors.white,
                size: 28,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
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

      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<SeekerOpportunityItem>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            // Full width: RefreshIndicator lets its child shrink to its
            // content, which would push the message to one side in RTL.
            if (snapshot.hasError) {
              return SizedBox(
                width: double.infinity,
                child: StateMessageView(
                  imageAsset: 'assets/images/character/bee_looking_right.png',
                  title: 'تعذر تحميل الفرص',
                  message: 'تحقق من اتصالك بالإنترنت ثم حاول مرة أخرى.',
                  onRetry: _refresh,
                ),
              );
            }

            final all = snapshot.data ?? [];
            final items = all.where(_filter.matches).toList();

            if (all.isEmpty) {
              return const SizedBox(
                width: double.infinity,
                child: StateMessageView(
                  imageAsset: 'assets/images/character/bee_looking_right.png',
                  title: 'لا توجد فرص حاليًا',
                  message: 'ستظهر هنا الفرص الجديدة فور نشرها. اسحب للتحديث.',
                ),
              );
            }
            if (items.isEmpty) {
              return SizedBox(
                width: double.infinity,
                child: StateMessageView(
                  imageAsset: 'assets/images/character/bee_looking_right.png',
                  title: 'لا توجد فرص مطابقة',
                  message: 'جرّب تغيير خيارات التصفية أو امسحها.',                  action: ElevatedButton(
                    onPressed: () =>
                        setState(() => _filter = OpportunityFilter.none),
                    child: const Text('مسح التصفية'),
                  ),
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
                return _OpportunityCard(
                  item: item,
                  formatDate: _formatDate,
                  onTap: () => _openDetails(item),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _OpportunityCard extends StatelessWidget {
  const _OpportunityCard({
    required this.item,
    required this.formatDate,
    required this.onTap,
  });

  final SeekerOpportunityItem item;
  final String Function(DateTime) formatDate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final opportunity = item.opportunity;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.07),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (item.matchesSkills) ...[
              const StatusBadge(
                label: 'يناسب مهاراتك',
                color: AppColors.success,
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: Text(
                    opportunity.title,
                    style: AppTextStyles.subheadingBold,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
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
            const SizedBox(height: 6),
            _ProviderLine(
              name: item.providerName,
              providerId: opportunity.providerId,
            ),
            const SizedBox(height: 12),
            _AmountAndDateBadges(
              amount: '${opportunity.paymentAmount.toStringAsFixed(0)} ريال',
              date: formatDate(opportunity.deadline),
            ),
          ],
        ),
      ),
    );
  }
}

/// اسم الشركة/الشخص + التقييم تحت العنوان
class _ProviderLine extends StatelessWidget {
  const _ProviderLine({required this.name, required this.providerId});

  final String? name;
  final String providerId;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(
          child: Text(
            name ?? 'مقدم الفرصة',
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.grey),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 10),
        ReputationBadge(
          userId: providerId,
          iconSize: 18,
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.textBrown,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

/// المبلغ والموعد النهائي — نفس بادجات بطاقة البروفايدر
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
        _badge(icon: Icons.payments_outlined, text: amount),
        _badge(icon: Icons.event_outlined, text: date),
      ],
    );
  }

  Widget _badge({required IconData icon, required String text}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.lightGrey.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: AppColors.primaryBlue),
          const SizedBox(width: 6),
          Text(text, style: AppTextStyles.bodySmall),
        ],
      ),
    );
  }
}
