import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../services/applicant_review_service.dart';
import '../../../services/suspension_service.dart';
import '../../payments/seeker_wallet_view.dart';
import '../../provider/applicants/provider_submitted_work_view.dart';
import '../../seeker/applications/seeker_application_details_view.dart';
import '../../seeker/applications/seeker_application_item.dart';
import '../../work/work_rules.dart';
import '../logout/logout_controller.dart';

/// Where support requests go. Replace with the team's real address.
class SupportConfig {
  SupportConfig._();

  static const String email = 'daoob444@gmail.com';
}

/// Shown instead of the home screen while the account is suspended.
///
/// Shows why (the Admin's saved reason, or the missed deadlines), and
/// «مراسلة الدعم» opens the mail app with an appeal that already carries
/// the account id, email and reason, so the Admin can find the account
/// and lift the suspension. Without a mail app, the support address is
/// shown with a copy button.
///
/// A suspended account can't start anything new (no home screen, so no
/// applying, publishing or accepting), but work accepted BEFORE the
/// suspension can still be finished from «التزامات قائمة»: the Seeker
/// delivers, the Provider reviews. A Seeker can also still take out the
/// money already earned (their wallet is theirs either way).
///
/// «تحديث الحالة» checks again, so a lifted suspension lets the user in
/// without signing in again. After an app restart the login checks it
/// again (SuspensionService.check), so the restriction stays.
class SuspendedView extends StatefulWidget {
  const SuspendedView({super.key, required this.info, required this.role});

  final SuspensionInfo info;
  final String role;

  static Future<void> replace(
    BuildContext context, {
    required SuspensionInfo info,
    required String role,
  }) {
    return Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => SuspendedView(info: info, role: role),
      ),
      (route) => false,
    );
  }

  @override
  State<SuspendedView> createState() => _SuspendedViewState();
}

class _SuspendedViewState extends State<SuspendedView> {
  final SuspensionService _service = SuspensionService();

  late SuspensionInfo _info = widget.info;

  List<OngoingCommitment> _commitments = const [];
  bool _loadingCommitments = true;
  bool _checkingStatus = false;
  bool _openingCommitment = false;

  @override
  void initState() {
    super.initState();
    _loadCommitments();
  }

  Future<void> _loadCommitments() async {
    final list = await _service.ongoingCommitments(role: widget.role);
    if (!mounted) return;
    setState(() {
      _commitments = list;
      _loadingCommitments = false;
    });
  }

  // ---------------------------------------------------------------
  // Status
  // ---------------------------------------------------------------

  /// Checks again: the home opens if the suspension was lifted.
  Future<void> _refreshStatus() async {
    if (_checkingStatus) return;
    setState(() => _checkingStatus = true);
    final SuspensionInfo? info;
    try {
      // Strict: a failed read must not open the home screen.
      info = await _service.check(role: widget.role, failOpen: false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _checkingStatus = false);
      await AppMessageDialog.error(
        context,
        title: 'تعذر التحقق من حالة الحساب',
        message: 'تحقق من اتصالك بالإنترنت ثم حاول مرة أخرى.',
      );
      return;
    }
    if (!mounted) return;
    if (info == null) {
      // No session any more: back to the start, not into the home.
      final signedIn = FirebaseAuth.instance.currentUser != null;
      Navigator.of(context).pushNamedAndRemoveUntil(
        !signedIn
            ? '/'
            : widget.role == 'provider'
            ? '/provider-account'
            : '/seeker-account',
        (route) => false,
      );
      return;
    }
    setState(() {
      _info = info!;
      _checkingStatus = false;
    });
    await _loadCommitments();
    if (!mounted) return;
    AppMessageDialog.success(
      context,
      title: 'لا يزال الحساب موقوفًا',
      message: 'سيُتاح لك الدخول بعد رفع الإيقاف.',
      autoClose: const Duration(seconds: 3),
    );
  }

  // ---------------------------------------------------------------
  // Support
  // ---------------------------------------------------------------

  /// The appeal, ready to send.
  /// Each value sits on its own line under its Arabic label, so the
  /// English account id and email never mix with the Arabic text. The
  /// blank lines after «توضيحي» are where the user writes.
  String _supportMessage() {
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email;
    return (StringBuffer()
          ..writeln('السلام عليكم ورحمة الله وبركاته،')
          ..writeln()
          ..writeln('فريق دؤوب المحترم،')
          ..writeln()
          ..writeln('أرجو مراجعة قرار إيقاف حسابي والنظر في إمكانية رفع الإيقاف.')
          ..writeln()
          ..writeln('بيانات الحساب:')
          ..writeln()
          ..writeln('معرّف الحساب:')
          ..writeln(user?.uid ?? 'غير متوفر')
          ..writeln()
          ..writeln('البريد الإلكتروني:')
          ..writeln(email != null && email.isNotEmpty ? email : 'غير متوفر')
          ..writeln()
          ..writeln('سبب الإيقاف:')
          ..writeln(_info.reason)
          ..writeln()
          ..writeln('توضيحي بخصوص سبب الإيقاف:')
          ..writeln()
          ..writeln()
          ..writeln()
          ..writeln('شكرًا لكم.'))
        .toString();
  }

  Future<void> _contactSupport() async {
    final uri = Uri(
      scheme: 'mailto',
      path: SupportConfig.email,
      query:
          'subject=${Uri.encodeComponent('طلب مراجعة إيقاف حساب')}'
          '&body=${Uri.encodeComponent(_supportMessage())}',
    );
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!opened && mounted) await _showSupportFallback();
  }

  /// No mail app: the address (and the prepared message) to copy.
  Future<void> _showSupportFallback() {
    return showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (dialogContext) => Dialog(
        backgroundColor: AppColors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.mail_outline_rounded,
                size: 48,
                color: AppColors.primaryBlue,
              ),
              const SizedBox(height: 10),
              Text(
                'تعذر فتح تطبيق البريد',
                style: AppTextStyles.titleBold.copyWith(
                  color: AppColors.primaryBlue,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'راسل فريق الدعم على العنوان التالي، واذكر معرّف حسابك وسبب '
                'الإيقاف.',
                style: AppTextStyles.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.backgroundBlue,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: SelectableText(
                  SupportConfig.email,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.subheadingBold,
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: () => _copy(
                  dialogContext,
                  SupportConfig.email,
                  'تم نسخ البريد الإلكتروني',
                ),
                icon: const Icon(Icons.copy_rounded, size: 20),
                label: const Text('نسخ البريد الإلكتروني'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _copy(
                  dialogContext,
                  _supportMessage(),
                  'تم نسخ نص الرسالة',
                ),
                icon: const Icon(Icons.description_outlined, size: 20),
                label: const Text('نسخ نص الرسالة'),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('إغلاق'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _copy(BuildContext dialogContext, String text, String done) {
    return Clipboard.setData(ClipboardData(text: text)).then((_) {
      if (!dialogContext.mounted) return;
      AppMessageDialog.success(
        dialogContext,
        title: done,
        autoClose: const Duration(seconds: 2),
      );
    });
  }

  // ---------------------------------------------------------------
  // Ongoing commitments
  // ---------------------------------------------------------------

  /// Opens the existing screen where this work is finished: the Seeker's
  /// application details (deliver), or the Provider's review screen.
  Future<void> _openCommitment(OngoingCommitment commitment) async {
    if (_openingCommitment) return;
    if (widget.role == 'provider') {
      final opportunity = commitment.opportunity;
      if (opportunity == null) return;
      setState(() => _openingCommitment = true);
      String? error;
      try {
        final result = await ApplicantReviewService().getApplicant(
          applicationId: commitment.application.id,
          opportunity: opportunity,
        );
        final applicant = result.data;
        if (!mounted) return;
        setState(() => _openingCommitment = false);
        if (applicant == null) {
          error = 'لم يعد هذا العمل متاحًا.';
        } else {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ProviderSubmittedWorkView(
                opportunity: opportunity,
                applicant: applicant,
              ),
            ),
          );
        }
      } catch (e) {
        error = e.toString();
      }
      if (!mounted) return;
      if (_openingCommitment) setState(() => _openingCommitment = false);
      if (error != null) {
        await AppMessageDialog.error(
          context,
          title: 'تعذر فتح العمل',
          message: error,
        );
      }
    } else {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => SeekerApplicationDetailsView(
            item: SeekerApplicationItem(
              application: commitment.application,
              opportunity: commitment.opportunity,
            ),
          ),
        ),
      );
    }
    if (!mounted) return;
    setState(() => _loadingCommitments = true);
    await _loadCommitments();
  }

  String _stageLabel(OngoingCommitment commitment) {
    if (commitment.application.isDisputeOpen) return 'اعتراض قيد المراجعة';
    switch (commitment.stage) {
      case WorkStage.working:
        return 'قيد التنفيذ';
      case WorkStage.submitted:
        return widget.role == 'provider'
            ? 'بانتظار مراجعتك'
            : 'بانتظار مراجعة مقدم الفرصة';
      case WorkStage.revision:
        return 'مطلوب تعديل';
      default:
        return '';
    }
  }

  // ---------------------------------------------------------------
  // Sign out
  // ---------------------------------------------------------------

  Future<void> _logout() async {
    try {
      await LogoutController().logout();
    } catch (_) {}
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
  }

  // ---------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final info = _info;

    return Scaffold(
      backgroundColor: AppColors.backgroundBlue,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshStatus,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: _logoutAction(),
                ),
                Image.asset(
                  'assets/images/character/bee_hands_on_hips.png',
                  height: 118,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.block_rounded,
                    size: 80,
                    color: AppColors.error,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'تم إيقاف حسابك',
                  style: AppTextStyles.heading.copyWith(fontSize: 26),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    info.isFailureBased
                        ? 'أُوقف حسابك تلقائيًا بسبب تكرار عدم التسليم في الموعد.'
                        : 'أوقف فريق دؤوب حسابك لمخالفته اتفاقية مستخدمي دؤوب.',
                    style: AppTextStyles.body,
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 16),
                _reasonCard(info),
                if (_loadingCommitments || _commitments.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _commitmentsCard(),
                ],
                const SizedBox(height: 40),
                Text(
                  info.isFailureBased
                      ? 'انتهى موعد التسليم دون تسليم ${info.failures} مرات، والحد '
                            '${WorkRules.failuresToSuspend}. إن كان لديك عذر، راسل '
                            'الدعم ليراجعه الفريق ويرفع الإيقاف إن ثبت.'
                      : 'للاستفسار أو الاعتراض على القرار، راسل الدعم وسيراجع '
                            'الفريق حالتك.',
                  style: AppTextStyles.bodySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: _contactSupport,
                  icon: const Icon(Icons.mail_outline_rounded),
                  label: const Text('مراسلة الدعم'),
                ),
                if (widget.role == 'seeker') ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const SeekerWalletView(),
                      ),
                    ),
                    icon: const Icon(Icons.account_balance_wallet_outlined),
                    label: const Text('المحفظة وسحب الرصيد'),
                  ),
                ],
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _checkingStatus ? null : _refreshStatus,
                  icon: _checkingStatus
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        )
                      : const Icon(Icons.refresh_rounded),
                  label: const Text('تحديث حالة الحساب'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// «تسجيل الخروج» at the top, in the same white tile as the Admin
  /// logout action, with a red icon. Same logout as before.
  Widget _logoutAction() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.lightGrey),
      ),
      child: IconButton(
        tooltip: 'تسجيل الخروج',
        icon: const Icon(Icons.logout_rounded, color: AppColors.error),
        onPressed: _logout,
      ),
    );
  }

  /// The saved reason, on its own card so it reads as the decision.
  Widget _reasonCard(SuspensionInfo info) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: AppColors.error.withValues(alpha: 0.08),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                const Icon(
                  Icons.report_outlined,
                  size: 20,
                  color: AppColors.error,
                ),
                const SizedBox(width: 6),
                Text(
                  'سبب الإيقاف',
                  style: AppTextStyles.subheadingBold.copyWith(
                    color: AppColors.error,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Text(
              info.reason,
              style: AppTextStyles.body.copyWith(height: 1.7),
            ),
          ),
        ],
      ),
    );
  }

  /// Accepted work that may still be finished.
  Widget _commitmentsCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.assignment_turned_in_outlined,
                size: 20,
                color: AppColors.primaryBlue,
              ),
              const SizedBox(width: 6),
              Text('التزامات قائمة', style: AppTextStyles.subheadingBold),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            widget.role == 'provider'
                ? 'لا يمكنك نشر فرص جديدة أو قبول متقدمين، لكن يمكنك مراجعة '
                      'الأعمال المقبولة قبل الإيقاف وإنهاؤها.'
                : 'لا يمكنك التقديم على فرص جديدة، لكن يمكنك إكمال الأعمال '
                      'المقبولة قبل الإيقاف وتسليمها.',
            style: AppTextStyles.bodySmall,
          ),
          const SizedBox(height: 10),
          if (_loadingCommitments)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                ),
              ),
            )
          else
            for (final commitment in _commitments)
              _commitmentTile(commitment),
        ],
      ),
    );
  }

  Widget _commitmentTile(OngoingCommitment commitment) {
    final stage = _stageLabel(commitment);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Material(
        color: AppColors.backgroundBlue,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _openingCommitment ? null : () => _openCommitment(commitment),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        commitment.title,
                        style: AppTextStyles.subheadingBold,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (stage.isNotEmpty)
                        Text(stage, style: AppTextStyles.bodySmall),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_left_rounded,
                  color: AppColors.primaryBlue,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
