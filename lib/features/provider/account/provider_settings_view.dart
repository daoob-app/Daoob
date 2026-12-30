import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'provider_edit_account_view.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/widgets/delete_account_sheet.dart';
import '../../../services/account_deletion_service.dart';
import '../../auth/logout/logout_controller.dart';
import '../../auth/landing/landing_view.dart';
import 'provider_settings_controller.dart';
import '../../auth/landing/honeycomb_background.dart';
import '../../notifications/notifications_view.dart';
import '../../../services/notification_service.dart';
import '../../payments/provider_payment_history_view.dart';

/// Provider's Settings page -- personal/account-level info (name,
/// email, phone, DOB), Notifications, Payment History,
/// Edit/Logout/Delete. Professional info (experience, expertise,
/// verification status) lives on ProviderAccountView instead -- this
/// page mirrors SeekerSettingsView exactly for consistency.
class ProviderSettingsView extends StatefulWidget {
  const ProviderSettingsView({super.key});

  @override
  State<ProviderSettingsView> createState() => _ProviderSettingsViewState();
}

class _ProviderSettingsViewState extends State<ProviderSettingsView> {
  final ProviderSettingsController _controller = ProviderSettingsController();
  final LogoutController _logoutController = LogoutController();

  String _firstName = '';
  String _lastName = '';
  String _email = '';
  String _phone = '';
  String _dateOfBirth = '';
  bool _isCompany = false;
  String _crNumber = '';

  bool _isLoading = true;
  bool _isCheckingDelete = false;

  /// «حذف الحساب»: first makes sure no opportunity in progress or held
  /// payment blocks it (the Seeker would be left without a counterpart).
  Future<void> _onDeleteAccount() async {
    if (_isCheckingDelete) return;
    setState(() => _isCheckingDelete = true);

    DeletionBlock? block;
    try {
      block = await AccountDeletionService().providerDeletionBlock();
    } catch (_) {
      if (!mounted) return;
      setState(() => _isCheckingDelete = false);
      AppMessageDialog.error(
        context,
        title: 'تعذر التحقق من التزاماتك',
        message: 'تحقق من اتصالك بالإنترنت ثم حاول مرة أخرى.',
      );
      return;
    }

    if (!mounted) return;
    setState(() => _isCheckingDelete = false);

    if (block != null) {
      AppMessageDialog.error(
        context,
        title: block.title,
        message: block.message,
      );
      return;
    }

    DeleteAccountSheet.show(
      context,
      roleCollection: 'providers',
      onDeleted: () {
        Navigator.of(context, rootNavigator: true).pushNamedAndRemoveUntil(
          '/',
          (route) => false,
          // Landing then shows «تم حذف حسابك بنجاح».
          arguments: LandingView.accountDeletedArgument,
        );
      },
    );
  }

  final Stream<List<AppNotification>> _notifications = NotificationService()
      .watch(FirebaseAuth.instance.currentUser?.uid ?? '');

  @override
  void initState() {
    super.initState();
    _loadPersonalInformation();
  }

  Future<void> _loadPersonalInformation() async {
    final provider = await _controller.loadProvider();

    if (!mounted) return;

    if (provider != null) {
      setState(() {
        _firstName = provider.firstName;
        _lastName = provider.lastName;
        _email = provider.email;
        _phone = provider.phone;
        _dateOfBirth = _formatDate(provider.dateOfBirth);
        _isCompany = provider.identityType == 'company';
        _crNumber = provider.commercialRegistrationNumber ?? '';
        _isLoading = false;
      });
    } else {
      setState(() {
        _isLoading = false;
      });
    }
  }

  String _formatDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}/$month/$day';
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: const Color(0xFFF5F9FF),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: _backButton(context),
        title: Text(
          'الإعدادات',
          style: AppTextStyles.heading.copyWith(
            color: AppColors.white,
            fontSize: 26,
          ),
        ),
        actions: [
          _appBarAction(
            icon: Icons.logout_rounded,
            tooltip: 'تسجيل الخروج',
            onPressed: () => _showLogoutConfirmation(context),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Stack(
        children: [
          Container(
            height: 250,
            decoration: const BoxDecoration(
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
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 250,
            child: HoneycombBackground(enterDelay: Duration.zero),
          ),
          Positioned(
            left: 20,
            top: topPad + 18,
            child: Image.asset(
              'assets/images/character/bee_at_laptop.png',
              height: 210,
            ),
          ),
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  child: Column(
                    children: [
                      SizedBox(height: topPad + kToolbarHeight + 124),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF5F9FF),
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(36),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildPersonalInformationCard(),
                            const SizedBox(height: 16),
                            // Live unread count: the dot disappears once
                            // the notifications page has been opened.
                            StreamBuilder<List<AppNotification>>(
                              stream: _notifications,
                              builder: (context, snapshot) {
                                final unread = (snapshot.data ?? const [])
                                    .where((n) => !n.read)
                                    .length;
                                return _buildOption(
                                  icon: Icons.notifications_outlined,
                                  title: 'الإشعارات',
                                  subtitle: unread == 0
                                      ? 'سجل الإشعارات'
                                      : unread == 1
                                      ? 'لديك إشعار جديد'
                                      : 'لديك $unread إشعارات جديدة',
                                  unread: unread,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const NotificationsView(),
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 10),
                            _buildOption(
                              icon: Icons.payment_outlined,
                              title: 'سجل المدفوعات',
                              subtitle: 'العمليات السابقة',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const ProviderPaymentHistoryView(),
                                ),
                              ),
                            ),
                            const SizedBox(height: 28),
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: TextButton(
                                onPressed: _isCheckingDelete
                                    ? null
                                    : _onDeleteAccount,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.delete_outline_rounded,
                                      color: AppColors.error,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'حذف الحساب',
                                      style: AppTextStyles.bodySmall.copyWith(
                                        color: AppColors.error,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
        ],
      ),
    );
  }

  Widget _backButton(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.white,
          shape: BoxShape.circle,
        ),
        child: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios,
            color: AppColors.textBrown,
            size: 18,
          ),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
      ),
    );
  }

  /// Square icon button matching Admin's logout button exactly, so all
  /// three actors share the same app-bar affordance.
  Widget _appBarAction({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.lightGrey),
        ),
        child: IconButton(
          tooltip: tooltip,
          icon: Icon(icon, color: AppColors.peach),
          onPressed: onPressed,
        ),
      ),
    );
  }

  Widget _buildPersonalInformationCard() {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 6,
                  height: 20,
                  margin: const EdgeInsetsDirectional.only(end: 8),
                  decoration: BoxDecoration(
                    color: AppColors.honey,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                Expanded(
                  child: Text(
                    'المعلومات الشخصية',
                    style: AppTextStyles.subheading.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'تعديل المعلومات',
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue.withValues(
                      alpha: 0.15,
                    ),
                  ),
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: AppColors.primaryBlue,
                    size: 20,
                  ),
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ProviderEditAccountView(),
                      ),
                    );
                    if (!mounted) return;
                    _loadPersonalInformation();
                  },
                ),
              ],
            ),
            const SizedBox(height: 18),
            _infoRow('الاسم الأول', value: _firstName),
            _infoRow('اسم العائلة', value: _lastName),
            _infoRow('البريد الإلكتروني', value: _email),
            _infoRow('رقم الجوال', value: _phone),
            _infoRow('تاريخ الميلاد', value: _dateOfBirth),
            if (_isCompany) _infoRow('رقم السجل التجاري', value: _crNumber),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String title, {required String value}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.lightGrey)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value.isEmpty ? 'غير متوفر' : value,
              textAlign: TextAlign.end,
              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    int unread = 0,
  }) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ListTile(
        leading: Badge(
          isLabelVisible: unread > 0,
          backgroundColor: AppColors.error,
          smallSize: 10,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primaryBlue.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: AppColors.primaryBlue),
          ),
        ),
        title: Text(
          title,
          style: AppTextStyles.label.copyWith(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(subtitle, style: AppTextStyles.caption),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: AppColors.grey,
        ),
        onTap: onTap,
      ),
    );
  }

  void _showLogoutConfirmation(BuildContext context) {
    // Sheet-local state: blocks a second tap while signing out, and
    // holds the error shown if sign-out fails.
    var isLoggingOut = false;
    String? errorMessage;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (bottomSheetContext) {
        return StatefulBuilder(
          builder: (bottomSheetContext, setSheetState) => Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 45,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.lightGrey,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 20),
                Image.asset(
                  'assets/images/character/bee_back_view.png',
                  height: 100,
                ),
                const SizedBox(height: 12),
                Text(
                  'هل أنت متأكد من تسجيل الخروج؟',
                  style: AppTextStyles.subheading.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'ستحتاج إلى بريدك الإلكتروني وكلمة المرور لتسجيل الدخول مرة أخرى. '
                  'لن يتم حذف فرصك أو بيانات حسابك.',
                  style: AppTextStyles.bodySmall,
                  textAlign: TextAlign.center,
                ),
                if (errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    errorMessage!,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.error,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: isLoggingOut
                        ? null
                        : () async {
                            // Captured before the await: the root navigator
                            // outlives this sheet, so navigation still works
                            // if the sheet is closed while signing out.
                            final navigator = Navigator.of(
                              bottomSheetContext,
                              rootNavigator: true,
                            );
                            setSheetState(() {
                              isLoggingOut = true;
                              errorMessage = null;
                            });

                            try {
                              await _logoutController.logout();
                            } catch (_) {
                              if (!bottomSheetContext.mounted) return;
                              setSheetState(() {
                                isLoggingOut = false;
                                errorMessage =
                                    'تعذر تسجيل الخروج، حاول مرة أخرى';
                              });
                              return;
                            }

                            // Signed out: back to the first screen, which
                            // shows «تم تسجيل خروجك بنجاح» once (see
                            // LandingView.loggedOutArgument).
                            if (!navigator.mounted) return;
                            navigator.pushNamedAndRemoveUntil(
                              '/',
                              (route) => false,
                              arguments: LandingView.loggedOutArgument,
                            );
                          },
                    child: isLoggingOut
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: AppColors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text('تسجيل الخروج'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: isLoggingOut
                        ? null
                        : () {
                            Navigator.pop(bottomSheetContext);
                          },
                    child: const Text('البقاء في الحساب'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
