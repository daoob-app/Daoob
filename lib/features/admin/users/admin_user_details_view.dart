import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/detail_rows.dart';
import '../../../core/widgets/hero_card.dart';
import '../../../core/widgets/honey_section_card.dart';
import '../../../core/widgets/state_message_view.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/tip_box.dart';
import '../models/admin_user_model.dart';
import '../widgets/admin_profile_header_card.dart';
import 'admin_account_status_pill.dart';
import 'admin_suspension_reason_sheet.dart';
import 'admin_user_details_controller.dart';
import 'admin_user_labels.dart';
import 'seeker_failures_card.dart';
import '../../../core/widgets/app_confirm_dialog.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/widgets/honeycomb_page_scaffold.dart';

import 'package:flutter/services.dart';

/// Admin -- one user's account: name, email, role and account status
/// (plus phone, and identity/verification for Providers), so the Admin
/// has full context before taking any action on the account.
///
/// Layout: the AdminProfileHeaderCard profile card and HoneySectionCards from
/// lib/core/widgets -- the same system as AdminVerificationReviewView.
///
/// Always re-reads the account from Firestore instead of trusting the
/// list's copy, so it never shows stale status.
class AdminUserDetailsView extends StatefulWidget {
  const AdminUserDetailsView({super.key, required this.uid, this.roleHint});

  final String uid;
  final String? roleHint;

  @override
  State<AdminUserDetailsView> createState() => _AdminUserDetailsViewState();
}

class _AdminUserDetailsViewState extends State<AdminUserDetailsView> {
  late final AdminUserDetailsController _controller =
      AdminUserDetailsController(uid: widget.uid, roleHint: widget.roleHint);

  bool _isLoading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final error = await _controller.loadUser();
    if (!mounted) return;

    final hasData = _controller.user != null;
    setState(() {
      _isLoading = false;
      _loadError = hasData ? null : error;
    });

    // Refresh failed but the previous data is still on screen.
    if (error != null && hasData) {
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
    await _loadUser();
  }

  @override
  Widget build(BuildContext context) {
    return HoneycombPageScaffold(
      title: 'تفاصيل الحساب',
      headerHeight: 170,
      sheetTopGap: 44,
      titleSize: 24,
      scrollable: false,
      sheetPadding: EdgeInsets.zero,
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_loadError != null) {
      return StateMessageView(
        imageAsset: 'assets/images/character/bee_hands_on_hips.png',
        title: 'تعذر تحميل الحساب',
        message: _loadError!,
        onRetry: _retry,
      );
    }

    final user = _controller.user;
    if (_controller.notFound || user == null) {
      return StateMessageView(
        imageAsset: 'assets/images/character/bee_back_view.png',
        title: 'الحساب غير موجود',
        message: 'ربما تم حذف هذا الحساب بعد تحميل القائمة.',
        action: TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('العودة إلى القائمة'),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadUser,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(user),
            const SizedBox(height: 16),

            if (_controller.isFromCache) ...[
              const TipBox(
                'هذه البيانات من النسخة المحفوظة على الجهاز وقد لا تكون محدثة. '
                'يرجى التحقق من الاتصال ثم السحب للأسفل للتحديث.',
                icon: Icons.cloud_off_outlined,
              ),
              const SizedBox(height: 16),
            ],

            if (!user.hasProfile) ...[
              const TipBox(
                'لم يكتمل ملف هذا المستخدم، لذلك قد تكون بعض المعلومات غير متوفرة.',
                icon: Icons.warning_amber_rounded,
              ),
              const SizedBox(height: 16),
            ],

            HoneySectionCard(
              title: 'معلومات الحساب',
              icon: Icons.badge_outlined,
              child: DetailRows([
                DetailRow(
                  icon: Icons.person_outline_rounded,
                  label: 'الاسم الكامل',
                  value: DetailValueText(user.fullName),
                ),
                DetailRow(
                  icon: Icons.mail_outline_rounded,
                  label: 'البريد الإلكتروني',
                  value: DetailValueText(
                    user.email,
                    isLtr: user.email.isNotEmpty,
                  ),
                ),
                DetailRow(
                  icon: Icons.call_outlined,
                  label: 'رقم الجوال',
                  value: DetailValueText(
                    _displayPhone(user.phone),
                    isLtr: user.phone.isNotEmpty,
                  ),
                ),
                DetailRow(
                  icon: Icons.manage_accounts_outlined,
                  label: 'الدور',
                  value: DetailValueText(AdminUserLabels.role(user.role)),
                ),
                DetailRow(
                  icon: Icons.toggle_on_outlined,
                  label: 'حالة الحساب',
                  value: AdminAccountStatusPill(
                    status: user.accountStatus,
                    label: AdminUserLabels.accountStatus(user.accountStatus),
                  ),
                ),
                if (user.isSuspended)
                  DetailRow(
                    icon: Icons.report_outlined,
                    label: 'سبب الإيقاف',
                    value: DetailValueText(user.suspensionReason),
                  ),
                if (user.isSuspended && user.suspendedAt != null)
                  DetailRow(
                    icon: Icons.event_outlined,
                    label: 'تاريخ الإيقاف',
                    value: DetailValueText(_formatDate(user.suspendedAt!)),
                  ),
              ]),
            ),

            // Provider-only card: never shown for Seekers.
            if (user.isProvider) ...[
              const SizedBox(height: 16),
              HoneySectionCard(
                title: 'معلومات مقدم الخدمة',
                icon: Icons.workspace_premium_outlined,
                child: DetailRows([
                  DetailRow(
                    icon: Icons.category_outlined,
                    label: 'نوع الحساب',
                    value: DetailValueText(
                      AdminUserLabels.identityType(user.identityType),
                    ),
                  ),
                  DetailRow(
                    icon: Icons.verified_user_outlined,
                    label: 'حالة التحقق',
                    value: StatusPill.verification(
                      status: user.verificationStatus,
                      label: AdminUserLabels.verificationStatus(
                        user.verificationStatus,
                      ),
                    ),
                  ),
                  if (user.identityType == 'company') ...[
                    if (user.companyName.isNotEmpty)
                      DetailRow(
                        icon: Icons.apartment_outlined,
                        label: 'اسم الشركة',
                        value: DetailValueText(user.companyName),
                      ),
                    if (user.commercialRegistrationNumber.isNotEmpty)
                      DetailRow(
                        icon: Icons.badge_outlined,
                        label: 'رقم السجل التجاري',
                        value: _crNumberValue(
                          user.commercialRegistrationNumber,
                        ),
                      ),
                  ],
                  if (user.identityType == 'expert') ...[
                    if (user.expertiseField.isNotEmpty)
                      DetailRow(
                        icon: Icons.auto_awesome_outlined,
                        label: 'مجال الخبرة',
                        value: DetailValueText(user.expertiseField),
                      ),
                    DetailRow(
                      icon: Icons.schedule_outlined,
                      label: 'سنوات الخبرة',
                      value: DetailValueText('${user.experienceYears} سنوات'),
                    ),
                    DetailRow(
                      icon: Icons.description_outlined,
                      label: 'الشهادة',
                      value: user.hasCertificate
                          ? const StatusPill(
                              label: 'مرفوعة',
                              icon: Icons.check_rounded,
                              background: AppColors.successLight,
                              foreground: AppColors.successDark,
                            )
                          : const DetailValueText(''),
                    ),
                  ],
                ]),
              ),
            ],

            if (user.role == 'seeker') ...[
              const SizedBox(height: 16),
              SeekerFailuresCard(seekerId: widget.uid),
            ],
            if (user.canChangeSuspension) ...[
              const SizedBox(height: 24),
              _suspensionButton(user),
            ],
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------
  // Profile card (blue)
  // ---------------------------------------------------------------

  /// Honeycomb profile card (AdminProfileHeaderCard): avatar, name, role and
  /// account status.
  Widget _buildHeader(AdminUserModel user) {
    final name = user.fullName.isNotEmpty ? user.fullName : 'بدون اسم';

    return AdminProfileHeaderCard(
      child: Row(
        children: [
          _avatar(user),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: AppTextStyles.headingSmall.copyWith(
                    fontSize: 21,
                    height: 1.25,
                    color: AppColors.textBrown,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StatusPill(
                      label: AdminUserLabels.role(user.role),
                      icon: _roleIcon(user),
                      background: AppColors.honey,
                      foreground: AppColors.textBrown,
                    ),
                    if (user.isProvider && user.identityType.isNotEmpty)
                      StatusPill(
                        label: AdminUserLabels.identityType(user.identityType),
                        icon: _typeIcon(user.identityType),
                        background: AppColors.white,
                        foreground: AppColors.textBrown,
                      ),
                    AdminAccountStatusPill(
                      status: user.accountStatus,
                      label: AdminUserLabels.accountStatus(user.accountStatus),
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

  /// CR number with a copy button, as in the design.
  Widget _crNumberValue(String number) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DetailValueText(number, isLtr: true),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: const Icon(
            Icons.copy_rounded,
            size: 18,
            color: AppColors.primaryBlue,
          ),
          onPressed: () => Clipboard.setData(ClipboardData(text: number)),
        ),
      ],
    );
  }

  /// Icon for the provider account type pill.
  IconData _typeIcon(String identityType) {
    switch (identityType) {
      case 'company':
        return Icons.business_outlined;
      case 'expert':
        return Icons.workspace_premium_outlined;
      default:
        return Icons.person_outline_rounded;
    }
  }

  /// Display only: 0556759455 becomes +966 55 675 9455. Anything that
  /// does not look like a Saudi mobile number is shown as it is stored.
  String _displayPhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10 && digits.startsWith('05')) {
      final n = digits.substring(1);
      return '+966 ${n.substring(0, 2)} ${n.substring(2, 5)} ${n.substring(5)}';
    }
    return phone;
  }

  IconData _roleIcon(AdminUserModel user) {
    if (user.isProvider) return Icons.storefront_outlined;
    if (user.isSeeker) return Icons.search_rounded;
    return Icons.person_outline_rounded;
  }

  /// The user's chosen avatar -- or the first letter of their name, or
  /// a person icon.
  Widget _avatar(AdminUserModel user) {
    final initial = user.fullName.isNotEmpty
        ? user.fullName.characters.first
        : null;
    final Widget fallback = initial == null
        ? const Icon(Icons.person, size: 40, color: AppColors.textBrown)
        : Text(
            initial,
            style: AppTextStyles.headingSmall.copyWith(fontSize: 30),
          );

    return ProfileAvatar(assetPath: user.avatarAsset, fallback: fallback);
  }

  /// Display only: 5/3/2026.
  String _formatDate(DateTime date) => '${date.day}/${date.month}/${date.year}';

  // ---------------------------------------------------------------
  // Suspension
  // ---------------------------------------------------------------

  /// «إيقاف الحساب» for an active account, «رفع الإيقاف» for a suspended
  /// one. Disabled with a spinner while a request is running, so a
  /// second tap can't send it again.
  Widget _suspensionButton(AdminUserModel user) {
    final busy = _controller.isChangingStatus;
    final suspended = user.isSuspended;

    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: suspended ? AppColors.success : AppColors.error,
        foregroundColor: AppColors.white,
      ),
      onPressed: busy
          ? null
          : () => suspended ? _unsuspend(user) : _suspend(user),
      icon: busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: AppColors.white,
              ),
            )
          : Icon(
              suspended ? Icons.lock_open_rounded : Icons.block_rounded,
              size: 20,
            ),
      label: Text(suspended ? 'رفع الإيقاف' : 'إيقاف الحساب'),
    );
  }

  /// Asks for the (required) reason, then suspends. The sheet shows any
  /// error itself; the screen is redrawn from the re-read account.
  Future<void> _suspend(AdminUserModel user) async {
    if (_controller.isChangingStatus) return;
    final suspended = await AdminSuspensionReasonSheet.show(
      context,
      userName: user.fullName,
      onSubmit: (reason) async {
        if (mounted) setState(() {});
        final error = await _controller.suspend(reason);
        if (mounted) setState(() {});
        return error;
      },
    );
    if (!mounted) return;
    setState(() {});
    if (suspended) {
      await AppMessageDialog.success(
        context,
        title: 'تم إيقاف الحساب',
        message: 'لن يتمكن المستخدم من بدء التزامات جديدة، وسيرى سبب الإيقاف.',
        autoClose: const Duration(seconds: 3),
      );
    }
  }

  /// Confirms, then lifts the Admin suspension.
  Future<void> _unsuspend(AdminUserModel user) async {
    if (_controller.isChangingStatus) return;
    final name = user.fullName.isNotEmpty ? user.fullName : 'هذا المستخدم';
    final confirmed = await AppConfirmDialog.show(
      context,
      title: 'رفع الإيقاف',
      message:
          'هل تريد رفع إيقاف حساب $name؟ سيُحذف سبب الإيقاف ويستعيد '
          'المستخدم وصوله المعتاد إلى دؤوب.',
      confirmLabel: 'تأكيد رفع الإيقاف',
      cancelLabel: 'إلغاء',
      imageAsset: 'assets/images/character/bee_looking_at_screen.png',
    );
    if (confirmed != true || !mounted) return;

    final pending = _controller.unsuspend();
    setState(() {});
    final error = await pending;
    if (!mounted) return;
    setState(() {});
    if (error == null) {
      await AppMessageDialog.success(
        context,
        title: 'تم رفع الإيقاف',
        message: 'عاد الحساب نشطًا.',
        autoClose: const Duration(seconds: 3),
      );
    } else {
      await AppMessageDialog.error(
        context,
        title: 'تعذر رفع الإيقاف',
        message: error,
      );
    }
  }
}
