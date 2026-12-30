import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../auth/landing/honeycomb_background.dart';
import '../../../core/widgets/state_message_view.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/tip_box.dart';
import '../models/admin_provider_verification_model.dart';
import '../users/admin_user_labels.dart';
import 'admin_verification_review_view.dart';
import 'admin_verifications_controller.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../widgets/admin_empty_state.dart';

/// Admin -- Provider verification requests (R87) with a status filter
/// قيد المراجعة | موثّق | مرفوض (R95). Shows Company and Expert
/// Providers only (the types that submit a verification document).
/// Tapping a request opens its review screen.
class AdminVerificationsView extends StatefulWidget {
  const AdminVerificationsView({super.key});

  @override
  State<AdminVerificationsView> createState() => _AdminVerificationsViewState();
}

class _AdminVerificationsViewState extends State<AdminVerificationsView> {
  final AdminVerificationsController _controller =
      AdminVerificationsController();

  bool _isLoading = true;

  /// Only set when there is no list to show at all (first load failed).
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  Future<void> _loadRequests() async {
    final error = await _controller.loadRequests();
    if (!mounted) return;

    setState(() {
      _isLoading = false;
      _loadError = _controller.hasLoaded ? null : error;
    });

    if (error != null && _controller.hasLoaded) {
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
    await _loadRequests();
  }

  Future<void> _openReview(AdminProviderVerificationModel request) async {
    // Guards against a double tap pushing the same screen twice.
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdminVerificationReviewView(uid: request.uid),
      ),
    );
    // A decision was made (or the request changed): reload so it moves
    // to its new status tab.
    if (changed == true && mounted) await _loadRequests();
  }


  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;

    // The honeycomb header is drawn here instead of using the shared
    // page scaffold: this screen lives inside a tab, so its body is
    // shorter than the screen. A plain Column + Expanded divides that
    // height exactly, so the content can never overflow.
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
                        'طلبات التحقق',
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

            // The sheet takes whatever is left of the body.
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
        title: 'تعذر تحميل طلبات التحقق',
        message: _loadError!,
        onRetry: _retry,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_controller.isFromCache) _offlineBanner(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: _statusTabs(),
        ),
        // Number of requests in the selected tab (updates with the tab,
        // shows 0 when it is empty). Start-aligned = right in RTL.
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(
            'عدد النتائج: ${_controller.visibleRequests.length}',
            style: AppTextStyles.captionSemiBold,
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadRequests,
            child: _buildList(_controller.visibleRequests),
          ),
        ),
      ],
    );
  }

  Widget _offlineBanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: const TipBox(
        'هذه البيانات من النسخة المحفوظة على الجهاز وقد لا تكون محدثة. '
        'يرجى التحقق من الاتصال ثم السحب للأسفل للتحديث.',
        icon: Icons.cloud_off_outlined,
      ),
    );
  }

  /// قيد المراجعة | موثّق | مرفوض -- same tab style as the Users list.
  /// Filters the already-loaded list (no new Firestore read).
  Widget _statusTabs() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (final filter in AdminVerificationFilter.values)
            _statusTab(filter),
        ],
      ),
    );
  }

  Widget _statusTab(AdminVerificationFilter filter) {
    final isSelected = _controller.statusFilter == filter;
    final status = AdminVerificationsController.statusValue(filter);
    final label = status == null
        ? 'الكل'
        : AdminUserLabels.verificationStatus(status);

    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _controller.statusFilter = filter),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primaryBlue : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          // One slim line, same as the Users screen's role tabs; the
          // count is shown as "عدد النتائج" under the tabs. With four
          // tabs, a long label shrinks slightly instead of being cut.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: isSelected
                  ? AppTextStyles.labelBold.copyWith(color: AppColors.white)
                  : AppTextStyles.label.copyWith(color: AppColors.grey),
              maxLines: 1,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildList(List<AdminProviderVerificationModel> requests) {
    if (requests.isEmpty) {
      // Full width so the message stays centered inside the
      // RefreshIndicator (same fix as the Users list).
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
      itemCount: requests.length,
      separatorBuilder: (_, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) => _requestCard(requests[index]),
    );
  }

  String _emptyTitle() {
    switch (_controller.statusFilter) {
      case AdminVerificationFilter.all:
        return 'لا توجد طلبات تحقق';
      case AdminVerificationFilter.pending:
        return 'لا توجد طلبات قيد المراجعة';
      case AdminVerificationFilter.approved:
        return 'لا يوجد مقدمو خدمة موثّقون';
      case AdminVerificationFilter.rejected:
        return 'لا توجد طلبات مرفوضة';
    }
  }

  String _emptyMessage() {
    switch (_controller.statusFilter) {
      case AdminVerificationFilter.all:
        return 'ستظهر هنا طلبات توثيق الشركات والخبراء.';
      case AdminVerificationFilter.pending:
        return 'ستظهر هنا طلبات التوثيق الجديدة لتراجعها.';
      case AdminVerificationFilter.approved:
        return 'سيظهر هنا مقدمو الخدمة بعد توثيق حساباتهم.';
      case AdminVerificationFilter.rejected:
        return 'سيظهر هنا مقدمو الخدمة الذين رُفضت طلباتهم.';
    }
  }

  Widget _requestCard(AdminProviderVerificationModel request) {
    final name = request.fullName.isNotEmpty ? request.fullName : 'بدون اسم';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openReview(request),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              _avatar(request),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: AppTextStyles.labelBold,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    if (request.isCompany && request.companyName.isNotEmpty)
                      Text(
                        request.companyName,
                        style: AppTextStyles.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      )
                    else
                      Text(
                        request.email.isNotEmpty
                            ? request.email
                            : 'لا يوجد بريد إلكتروني',
                        style: AppTextStyles.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: request.email.isNotEmpty
                            ? TextDirection.ltr
                            : null,
                      ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        // Same pills as the review screen, so a status
                        // looks identical wherever it appears.
                        StatusPill(
                          label: AdminUserLabels.identityType(
                            request.identityType,
                          ),
                          icon: request.isCompany
                              ? Icons.business_outlined
                              : Icons.workspace_premium_outlined,
                          background: AppColors.honey,
                          foreground: AppColors.textBrown,
                        ),
                        StatusPill.verification(
                          status: request.verificationStatus,
                          label: AdminUserLabels.verificationStatus(
                            request.verificationStatus,
                          ),
                        ),
                        if (!request.hasDocument)
                          const StatusPill(
                            label: 'لا يوجد مستند',
                            icon: Icons.error_outline_rounded,
                            background: AppColors.white,
                            foreground: AppColors.error,
                          ),
                      ],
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

  /// Honey circle with the Provider's avatar, or the first letter of
  /// their name -- same as the Users list.
  Widget _avatar(AdminProviderVerificationModel request) {
    final initial = request.fullName.isNotEmpty
        ? request.fullName.characters.first
        : null;
    final fallback = initial == null
        ? Icon(
            request.isCompany
                ? Icons.business_outlined
                : Icons.workspace_premium_outlined,
            color: AppColors.textBrown,
          )
        : Text(initial, style: AppTextStyles.titleBold);

    return Container(
      width: 48,
      height: 48,
      decoration: const BoxDecoration(
        color: AppColors.honey,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: request.avatarAsset.isEmpty
          ? fallback
          : Padding(
              padding: const EdgeInsets.all(6),
              child: Image.asset(
                request.avatarAsset,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => fallback,
              ),
            ),
    );
  }
}
