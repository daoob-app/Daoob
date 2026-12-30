import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/count_text.dart';
import '../../../core/widgets/logout_confirmation_sheet.dart';
import '../../../core/widgets/state_message_view.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/tip_box.dart';
import '../models/admin_dashboard_stats.dart';
import '../widgets/admin_profile_header_card.dart';
import '../users/admin_user_labels.dart';
import 'admin_dashboard_controller.dart';
import '../../../core/widgets/app_message_dialog.dart';

/// Admin -- Dashboard: total users, Seekers, Providers, pending
/// verification requests and Providers by identity type, with
/// pull-to-refresh.
///
/// Informational only: none of the numbers are tappable. Browsing
/// users is done from the Users tab, and reviewing verification
/// requests belongs to the Verifications story.
class AdminDashboardView extends StatefulWidget {
  const AdminDashboardView({super.key});

  @override
  State<AdminDashboardView> createState() => _AdminDashboardViewState();
}

class _AdminDashboardViewState extends State<AdminDashboardView> {
  final AdminDashboardController _controller = AdminDashboardController();

  bool _isLoading = true;

  /// Only set when there are no numbers to show at all (first load
  /// failed).
  String? _loadError;

  /// Rebuilds the header just after midnight so the date stays right
  /// even if the Dashboard is left open overnight.
  Timer? _midnightTimer;

  static const List<String> _arabicWeekdays = [
    'الاثنين', // DateTime.monday == 1
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد', // DateTime.sunday == 7
  ];

  static const List<String> _arabicMonths = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  @override
  void initState() {
    super.initState();
    _scheduleMidnightRefresh();
    _loadStats();
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    super.dispose();
  }

  void _scheduleMidnightRefresh() {
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    _midnightTimer = Timer(
      nextMidnight.difference(now) + const Duration(seconds: 1),
      () {
        if (!mounted) return;
        setState(() {});
        _scheduleMidnightRefresh();
      },
    );
  }

  Future<void> _loadStats() async {
    final error = await _controller.loadStats();
    if (!mounted) return;

    setState(() {
      _isLoading = false;
      _loadError = _controller.hasLoaded ? null : error;
    });

    // A refresh failed but we still have the previous numbers: keep
    // them on screen and just tell the Admin they couldn't be updated.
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
    await _loadStats();
  }

  // ---------------------------------------------------------------
  // Date helpers (no extra package needed)
  // ---------------------------------------------------------------

  /// e.g. "الخميس، 24 سبتمبر" for the device's current local date.
  static String _arabicDate(DateTime date) {
    final weekday = _arabicWeekdays[date.weekday - 1];
    final month = _arabicMonths[date.month - 1];
    return '$weekday، ${CountText.digits(date.day)} $month';
  }

  // ---------------------------------------------------------------
  // Layout
  // ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundBlue,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        centerTitle: false,
        toolbarHeight: 76,
        titleSpacing: 20,
        title: _header(),
        actions: [
          Padding(
            padding: const EdgeInsets.only(left: 20),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.lightGrey),
              ),
              child: IconButton(
                tooltip: 'تسجيل الخروج',
                icon: const Icon(Icons.logout_rounded, color: AppColors.peach),
                onPressed: () => LogoutConfirmationSheet.show(
                  context,
                  onConfirm: _controller.logout,
                ),
              ),
            ),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  /// App logo + title + today's date, at the start of the app bar.
  Widget _header() {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.asset(
            'assets/images/logo/logo.png',
            width: 48,
            height: 48,
            fit: BoxFit.cover,
            // A missing image must never break the header.
            errorBuilder: (context, error, stackTrace) =>
                const SizedBox(width: 48, height: 48),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'لوحة التحكم',
                style: AppTextStyles.headingSmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                '${_arabicDate(DateTime.now())} • مشرف دؤوب',
                style: AppTextStyles.caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final stats = _controller.stats;
    if (_loadError != null || stats == null) {
      return StateMessageView(
        imageAsset: 'assets/images/character/bee_hands_on_hips.png',
        title: 'تعذر تحميل لوحة التحكم',
        message: _loadError ?? 'حدث خطأ غير متوقع، يرجى المحاولة مرة أخرى',
        onRetry: _retry,
      );
    }

    // Zero values are valid: the cards simply show 0.
    return RefreshIndicator(
      onRefresh: _loadStats,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          if (_controller.isFromCache) ...[
            _offlineBanner(),
            const SizedBox(height: 12),
          ],
          _totalUsersCard(stats),
          const SizedBox(height: 16),
          _pendingVerificationsCard(stats.pendingVerifications),
          const SizedBox(height: 16),
          _providerTypesCard(stats),
        ],
      ),
    );
  }

  /// Same message as the users list's banner: Firestore served these
  /// numbers from its offline cache, so they may be out of date.
  Widget _offlineBanner() {
    return const TipBox(
      'هذه البيانات من النسخة المحفوظة على الجهاز وقد لا تكون محدثة. '
      'يرجى التحقق من الاتصال ثم السحب للأسفل للتحديث.',
      icon: Icons.cloud_off_outlined,
    );
  }

  /// White rounded card used by the Dashboard sections. Plain container,
  /// no InkWell -- nothing here is tappable.
  Widget _sectionCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x121F5082),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }

  // ---------------------------------------------------------------
  // Total users
  // ---------------------------------------------------------------

  /// The hero card: total users, a bar split by the real Seeker /
  /// Provider counts, and the two counts in large type underneath.
  /// Uses the same sky-blue honeycomb card as the Admin profile screens.
  Widget _totalUsersCard(AdminDashboardStats stats) {
    return AdminProfileHeaderCard(
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.passthrough,
        children: [
          // The Daoob bee, at the far end of the card.
          PositionedDirectional(
            end: -8,
            top: -14,
            child: Transform.flip(
              flipX: true,
              child: Image.asset(
                'assets/images/character/bee_happy.png',
                width: 92,
                height: 92,
                fit: BoxFit.contain,
                // A missing image must never break the card.
                errorBuilder: (context, error, stackTrace) =>
                    const SizedBox(width: 92, height: 92),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.groups_rounded,
                    color: AppColors.textBrown,
                    size: 20,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'إجمالي المستخدمين',
                    style: AppTextStyles.labelBold.copyWith(
                      color: AppColors.textBrown,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // Leaves room for the bee at the other end.
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 96),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    CountText.digits(stats.totalUsers),
                    style: AppTextStyles.heading.copyWith(
                      fontSize: 60,
                      height: 1.05,
                      color: AppColors.textBrown,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _distributionBar(stats),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _roleCount(
                      label: 'الباحثون عن فرص',
                      value: stats.seekers,
                      dotColor: const Color(0xFF1F7FD6),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _roleCount(
                      label: 'مقدمو الخدمة',
                      value: stats.providers,
                      dotColor: AppColors.honey,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// A bar split in proportion to the real Seeker / Provider counts
  /// (Expanded flex = each count, so no division is needed). On the sky
  /// card the Seekers' part is deep blue and the Providers' part is
  /// honey, matching the dots below. With no users at all the bar shows
  /// only its pale track.
  ///
  /// The SizedBox is full-width and the Row stretches its children:
  /// a ColoredBox with no child takes the SMALLEST size it is allowed,
  /// so without tight width/height constraints it collapses to 0 and
  /// the bar is invisible.
  Widget _distributionBar(AdminDashboardStats stats) {
    const double barHeight = 12;
    final seekers = stats.seekers;
    final providers = stats.providers;

    return ClipRRect(
      borderRadius: BorderRadius.circular(barHeight),
      child: SizedBox(
        width: double.infinity,
        height: barHeight,
        child: ColoredBox(
          color: AppColors.white.withValues(alpha: 0.5),
          child: stats.totalUsers == 0
              ? const SizedBox.expand()
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (seekers > 0)
                      Expanded(
                        flex: seekers,
                        child: const ColoredBox(color: Color(0xFF1F7FD6)),
                      ),
                    // Small gap between the two colors.
                    if (seekers > 0 && providers > 0) const SizedBox(width: 4),
                    if (providers > 0)
                      Expanded(
                        flex: providers,
                        child: const ColoredBox(color: AppColors.white),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  /// One role under the bar, on a translucent tile: a colored dot
  /// matching the bar, the label, and the count in large type.
  Widget _roleCount({
    required String label,
    required int value,
    required Color dotColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.white.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: AppTextStyles.captionBold.copyWith(
                    color: AppColors.grey,
                    fontSize: 12.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          CountText(value, size: 36, color: AppColors.textBrown),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  // Pending verification requests
  // ---------------------------------------------------------------

  /// Pending verification requests on a honey card. When there are
  /// none it shows only "لا يوجد" (no status badge); otherwise the
  /// number with the "قيد المراجعة" badge.
  Widget _pendingVerificationsCard(int pending) {
    final hasPending = pending > 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFFFFF3D9), Color(0xFFFDDDA3)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.honey.withValues(alpha: 0.9)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x29EE9A73),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('طلبات التحقق المعلقة', style: AppTextStyles.labelBold),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    hasPending ? CountText.digits(pending) : 'لا يوجد',
                    style: AppTextStyles.heading.copyWith(
                      fontSize: hasPending ? 46 : 30,
                      height: hasPending ? 1.05 : 1.2,
                    ),
                  ),
                ),
                if (hasPending) ...[
                  const SizedBox(height: 8),
                  StatusBadge(
                    label: AdminUserLabels.verificationStatus('pending'),
                    color: AdminUserLabels.verificationStatusColor('pending'),
                    backgroundColor: AppColors.white,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 14),
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33EE9A73),
                  blurRadius: 10,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.pending_actions_outlined,
              color: AppColors.peach,
              size: 30,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  // Providers by identity type
  // ---------------------------------------------------------------

  /// Providers split by identityType: شركة | فرد | خبير. Labels come
  /// from AdminUserLabels so they match the account details screen.
  Widget _providerTypesCard(AdminDashboardStats stats) {
    return _sectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.category_outlined,
                color: AppColors.primaryBlue,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'مقدمو الخدمة حسب النوع',
                  style: AppTextStyles.titleBold.copyWith(fontSize: 17),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // The three tiles share one structure (icon, fixed-height
          // number, one-line label), so they are always the same height.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _typeTile(
                  label: AdminUserLabels.identityType('company'),
                  value: stats.companyProviders,
                  icon: Icons.business_outlined,
                  tint: const Color(0xFFEAF4FF),
                  iconColor: AppColors.primaryBlue,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _typeTile(
                  label: AdminUserLabels.identityType('normalPerson'),
                  value: stats.individualProviders,
                  icon: Icons.person_outline_rounded,
                  tint: const Color(0xFFFFF4DF),
                  iconColor: const Color(0xFFD9962A),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _typeTile(
                  label: AdminUserLabels.identityType('expert'),
                  value: stats.expertProviders,
                  icon: Icons.workspace_premium_outlined,
                  tint: const Color(0xFFFDECE4),
                  iconColor: AppColors.peach,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// One provider-type count: icon, number, label. All three tiles use
  /// the same CountText (same style, fixed height, forced strut), so
  /// their numbers line up exactly.
  Widget _typeTile({
    required String label,
    required int value,
    required IconData icon,
    required Color tint,
    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(13),
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(height: 8),
          CountText(
            value,
            size: 32,
            color: AppColors.textBrown,
            alignment: Alignment.center,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: AppTextStyles.labelBold.copyWith(
              color: AppColors.grey,
              fontSize: 13,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
