import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/hero_card.dart';
import '../../../core/widgets/honeycomb_page_scaffold.dart';
import '../../../core/widgets/state_message_view.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/tip_box.dart';
import '../models/admin_provider_verification_model.dart';
import '../users/admin_user_labels.dart';
import '../widgets/admin_profile_header_card.dart';
import 'admin_document_viewer_view.dart';
import 'admin_verification_decision_sheet.dart';
import 'admin_verification_review_controller.dart';
import '../../../core/widgets/app_message_dialog.dart';

/// Admin -- review one Provider's verification request:
///   - background: field, years of experience (Expert), rating and
///     professional background / company description (R88);
///   - the submitted document, as one card that opens the full-screen
///     viewer in a single tap: Commercial Registration for a Company
///     (R89) or credentials/certificates for an Expert (R92);
///   - approve / reject, tied to that document: CR for a Company
///     (R90 / R91), credentials for an Expert (R93 / R94);
///   - the current verification status (R95).
///
/// Always re-reads the request from Firestore. Pops with `true` when a
/// decision was saved, so the list reloads.
class AdminVerificationReviewView extends StatefulWidget {
  const AdminVerificationReviewView({super.key, required this.uid});

  final String uid;

  @override
  State<AdminVerificationReviewView> createState() =>
      _AdminVerificationReviewViewState();
}

class _AdminVerificationReviewViewState
    extends State<AdminVerificationReviewView> {
  late final AdminVerificationReviewController _controller =
      AdminVerificationReviewController(uid: widget.uid);

  bool _isLoading = true;
  String? _loadError;

  /// Which button is busy while a decision is being saved.
  bool? _decidingApprove;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final error = await _controller.load();
    if (!mounted) return;

    final hasData = _controller.request != null;
    setState(() {
      _isLoading = false;
      _loadError = hasData ? null : error;
    });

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
    await _load();
  }

  void _close() => Navigator.pop(context, _controller.hasChanges);

  // ---------------------------------------------------------------
  // Decision
  // ---------------------------------------------------------------

  Future<void> _confirmAndDecide({required bool approve}) async {
    final request = _controller.request;
    if (request == null || _controller.isDeciding) return;

    final name = request.fullName.isNotEmpty ? request.fullName : 'هذا الحساب';
    final documentName = request.isCompany
        ? 'السجل التجاري المدخل'
        : 'الشهادة المرفوعة';
    final newStatus = AdminUserLabels.verificationStatus(
      approve
          ? AdminProviderVerificationModel.statusApproved
          : AdminProviderVerificationModel.statusRejected,
    );

    final confirmed = await AdminVerificationDecisionSheet.show(
      context,
      title: approve ? 'اعتماد طلب التحقق؟' : 'رفض طلب التحقق؟',
      message: 'بناءً على $documentName، ستتغير حالة التحقق لـ «$name» '
          'إلى «$newStatus». لا يمكن تغيير القرار من هذه الصفحة بعد حفظه.',
      confirmLabel: approve ? 'اعتماد' : 'رفض',
      confirmColor: approve ? AppColors.success : AppColors.error,
    );
    if (!confirmed || !mounted) return;

    setState(() => _decidingApprove = approve);
    final error = await _controller.decide(approve: approve);
    if (!mounted) return;
    setState(() => _decidingApprove = null);

    if (error != null) {
      AppMessageDialog.error(
        context,
        title: 'تعذر حفظ القرار',
        message: error,
      );
    } else {
      AppMessageDialog.success(
        context,
        title: approve ? 'تم اعتماد طلب التحقق بنجاح' : 'تم رفض طلب التحقق',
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
        title: 'مراجعة طلب التحقق',
        onBack: _close,
        headerHeight: 170,
        sheetTopGap: 44,
        titleSize: 24,
        // The content is a column taller than the screen, so the
        // scaffold scrolls it and runs pull-to-refresh.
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
        title: 'تعذر تحميل الطلب',
        message: _loadError!,
        onRetry: _retry,
      );
    }

    final request = _controller.request;
    if (_controller.notFound || request == null) {
      return StateMessageView(
        imageAsset: 'assets/images/character/bee_back_view.png',
        title: 'الحساب غير موجود',
        message: 'ربما تم حذف هذا الحساب بعد تحميل القائمة.',
        action: TextButton(
          onPressed: _close,
          child: const Text('العودة إلى القائمة'),
        ),
      );
    }

    // No scroll view here: the scaffold already provides one, and
    // nesting two is what clipped the content.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(request),
          const SizedBox(height: 16),

          if (_controller.isFromCache) ...[
            const TipBox(
              'هذه البيانات من النسخة المحفوظة على الجهاز وقد لا تكون محدثة. '
              'يرجى التحقق من الاتصال ثم السحب للأسفل للتحديث.',
              icon: Icons.cloud_off_outlined,
            ),
            const SizedBox(height: 16),
          ],

          if (!request.isCompany && !request.isExpert) ...[
            const TipBox(
              'هذا الحساب ليس شركة أو خبيرًا، لذلك لا يحتاج إلى مراجعة مستند.',
              icon: Icons.warning_amber_rounded,
            ),
            const SizedBox(height: 16),
          ],

          _accountCard(request),
          const SizedBox(height: 16),
          _backgroundCard(request),
          const SizedBox(height: 16),
          _documentCard(request),
          const SizedBox(height: 24),
          _decisionSection(request),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  // Profile card (blue)
  // ---------------------------------------------------------------

  /// Honeycomb profile card: avatar, name, the account type and current verification
  /// status (R95).
  Widget _buildHeader(AdminProviderVerificationModel request) {
    final name = request.fullName.isNotEmpty ? request.fullName : 'بدون اسم';

    return AdminProfileHeaderCard(
      child: Row(
        children: [
          ProfileAvatar(
            assetPath: request.avatarAsset,
            fallback: Icon(
              request.isCompany ? Icons.business_outlined : Icons.person,
              size: 40,
              color: AppColors.textBrown,
            ),
          ),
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
                    color: AppColors.white,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StatusPill(
                      label: AdminUserLabels.identityType(request.identityType),
                      icon: request.isCompany
                          ? Icons.business_outlined
                          : Icons.workspace_premium_outlined,
                      background: AppColors.honey,
                      foreground: AppColors.textBrown,
                    ),
                    // R95: the Provider's current verification status.
                    StatusPill.verification(
                      status: request.verificationStatus,
                      label: AdminUserLabels.verificationStatus(
                        request.verificationStatus,
                      ),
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

  // ---------------------------------------------------------------
  // Honey information cards
  // ---------------------------------------------------------------

  Widget _accountCard(AdminProviderVerificationModel request) {
    return _ReviewSectionCard(
      title: 'معلومات الحساب',
      icon: Icons.badge_outlined,
      child: _ReviewDetailRows([
        if (request.isCompany)
          _ReviewDetailRow(
            icon: Icons.apartment_outlined,
            label: 'اسم الشركة',
            value: _ReviewDetailValueText(request.companyName),
          ),
        _ReviewDetailRow(
          icon: Icons.mail_outline_rounded,
          label: 'البريد الإلكتروني',
          value: _ReviewDetailValueText(
            request.email,
            isLtr: request.email.isNotEmpty,
          ),
        ),
        _ReviewDetailRow(
          icon: Icons.call_outlined,
          label: 'رقم الجوال',
          value: _ReviewDetailValueText(
            request.phone,
            isLtr: request.phone.isNotEmpty,
          ),
        ),
      ]),
    );
  }

  /// R88 -- experience, expertise, professional background and rating.
  /// Years of experience are collected for Experts only (registration
  /// asks Companies for a description instead), so the row is shown for
  /// Experts only -- same rule as ProviderAccountView.
  Widget _backgroundCard(AdminProviderVerificationModel request) {
    final rating = request.rating;
    final fieldNames = _controller.fieldNames;

    return _ReviewSectionCard(
      title: 'الخبرة والخلفية المهنية',
      icon: Icons.workspace_premium_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ReviewDetailRows([
            _ReviewDetailRow(
              icon: Icons.interests_outlined,
              label: 'المجال',
              value: fieldNames.isEmpty
                  ? const _ReviewDetailValueText('')
                  : Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final field in fieldNames) _fieldChip(field),
                      ],
                    ),
            ),
            if (request.isExpert)
              _ReviewDetailRow(
                icon: Icons.timeline_rounded,
                label: 'سنوات الخبرة',
                value: _ReviewDetailValueText('${request.experience} سنوات'),
              ),
            _ReviewDetailRow(
              icon: Icons.star_outline_rounded,
              label: 'التقييم',
              value: rating == null
                  ? const _ReviewDetailValueText('')
                  : _ratingText(rating),
            ),
          ]),
          const SizedBox(height: 14),
          // Straight on the honey card: the text is part of the card,
          // not a separate white panel inside it.
          Text(
            request.isCompany ? 'نبذة عن الشركة' : 'الخلفية المهنية',
            style: AppTextStyles.captionSemiBold,
          ),
          const SizedBox(height: 6),
          Text(
            request.professionalBackground.isEmpty
                ? 'غير متوفر'
                : request.professionalBackground,
            style: AppTextStyles.body.copyWith(height: 1.7),
          ),
        ],
      ),
    );
  }

  /// "⭐ 0.0 / 5.0" as plain text on the card: no pill, border or
  /// background. Laid out left-to-right as one unit, so the star is
  /// always on the left and the whole value -- score, slash and 5.0 --
  /// reads in order, in one brown bold style, even inside RTL.
  Widget _ratingText(double rating) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded, color: AppColors.honey, size: 20),
          const SizedBox(width: 6),
          Text(
            '${rating.toStringAsFixed(1)} / 5.0',
            style: AppTextStyles.labelBold.copyWith(
              color: AppColors.textBrown,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }

  Widget _fieldChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.honey.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(label, style: AppTextStyles.labelBold),
    );
  }

  // ---------------------------------------------------------------
  // Document card (R89 / R92)
  // ---------------------------------------------------------------

  /// What the Admin checks before deciding:
  ///   * a Company that registered with a CR number -- the number
  ///     itself, large, with a copy button, how to verify it and the
  ///     reminder that the check is done by hand;
  ///   * an Expert (or an older Company that uploaded an image) -- a
  ///     small preview that opens the full-screen viewer.
  /// A missing or unreadable document shows the reason and cannot be
  /// opened.
  Widget _documentCard(AdminProviderVerificationModel request) {
    final bytes = _controller.documentBytes;

    // New Company registrations give a CR number instead of an image;
    // older ones keep their uploaded image.
    if (bytes == null && request.hasValidCrNumber) {
      return _crNumberCard(request);
    }

    final title = request.isCompany ? 'السجل التجاري' : 'الشهادات والمؤهلات';
    final icon = request.isCompany
        ? Icons.description_outlined
        : Icons.card_membership_outlined;

    if (bytes == null) {
      return _ReviewSectionCard(
        title: title,
        icon: icon,
        child: Row(
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 20,
              color: AppColors.error,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                request.hasDocumentImage
                    ? 'تعذر عرض المستند، الملف المحفوظ غير صالح.'
                    : 'لم يرفع مقدم الخدمة أي مستند.',
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
              ),
            ),
          ],
        ),
      );
    }

    void openViewer() => Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AdminDocumentViewerView(title: title, bytes: bytes),
      ),
    );

    return _ReviewSectionCard(
      title: title,
      icon: icon,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Small preview: enough to tell at a glance that a real
          // document was uploaded, before opening it full screen.
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: openViewer,
                child: Container(
                  height: 185,
                  width: double.infinity,
                  color: const Color(0xFFE9EEF6),
                  child: Image.memory(
                    bytes,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    errorBuilder: (context, error, stackTrace) => Center(
                      child: Text(
                        'تعذر عرض المعاينة',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: openViewer,
            icon: const Icon(Icons.fullscreen_rounded, size: 21),
            label: Text(
              request.isCompany
                  ? 'عرض السجل التجاري بالحجم الكامل'
                  : 'عرض الشهادة بالحجم الكامل',
            ),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF236BA6),
            ),
          ),
        ],
      ),
    );
  }

  /// The CR number as the document: shown large and selectable, with a
  /// copy button, because the Admin verifies it by hand on the Ministry
  /// of Commerce website -- the app itself cannot confirm it.
  Widget _crNumberCard(AdminProviderVerificationModel request) {
    return _ReviewSectionCard(
      title: 'رقم السجل التجاري',
      icon: Icons.description_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('رقم السجل التجاري', style: AppTextStyles.captionSemiBold),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Expanded(
                  // Digits read left to right and stay selectable, so
                  // the number can also be copied by hand.
                  child: SelectableText(
                    request.crNumber,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.start,
                    style: AppTextStyles.heading.copyWith(
                      fontSize: 26,
                      letterSpacing: 2,
                      color: AppColors.textBrown,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton(
                  tooltip: 'نسخ الرقم',
                  onPressed: () => _copyCrNumber(request.crNumber),
                  icon: const Icon(
                    Icons.copy_rounded,
                    color: AppColors.primaryBlue,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // How the number is checked.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF5FF),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.fact_check_outlined,
                      size: 20,
                      color: AppColors.primaryBlue,
                    ),
                    const SizedBox(width: 8),
                    Text('كيفية التحقق', style: AppTextStyles.labelBold),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '1. انسخ رقم السجل التجاري من الأعلى.\n'
                  '2. افتح خدمة الاستعلام عن سجل تجاري في موقع وزارة التجارة.\n'
                  '3. تأكد من مطابقة اسم الشركة وأن السجل ساري المفعول.',
                  style: AppTextStyles.bodySmall.copyWith(height: 1.9),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          const TipBox(
            'التحقق من صحة السجل التجاري يتم يدويًا عبر موقع وزارة التجارة. '
            'لا يتحقق التطبيق من الرقم تلقائيًا.',
            icon: Icons.info_outline,
          ),
        ],
      ),
    );
  }

  Future<void> _copyCrNumber(String crNumber) async {
    await Clipboard.setData(ClipboardData(text: crNumber));
    if (!mounted) return;
    AppMessageDialog.success(context, title: 'تم نسخ رقم السجل التجاري');
  }

  // ---------------------------------------------------------------
  // Decision (R90 / R91 / R93 / R94)
  // ---------------------------------------------------------------

  /// Approve / reject, tied to the document: CR for a Company,
  /// credentials for an Expert. Only shown while the request is
  /// pending; approval also needs a document the Admin could view.
  Widget _decisionSection(AdminProviderVerificationModel request) {
    if (!request.isCompany && !request.isExpert) {
      return const SizedBox.shrink();
    }

    // A decided request shows no actions (its status is already on the
    // profile card), so nothing is rendered here.
    if (!request.isPending) {
      return const SizedBox.shrink();
    }

    // A viewable image, or (Company) a valid CR number.
    final canApprove =
        _controller.documentBytes != null || request.hasValidCrNumber;
    final isBusy = _decidingApprove != null;
    final approveLabel = request.isCompany
        ? 'اعتماد السجل التجاري'
        : 'اعتماد الشهادات';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!canApprove) ...[
          const TipBox(
            'لا يمكن اعتماد الطلب بدون مستند صالح، يمكنك رفضه.',
            icon: Icons.info_outline,
          ),
          const SizedBox(height: 12),
        ],
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.success,
            foregroundColor: AppColors.white,
          ),
          onPressed: canApprove && !isBusy
              ? () => _confirmAndDecide(approve: true)
              : null,
          icon: _decidingApprove == true
              ? _buttonSpinner(AppColors.white)
              : const Icon(Icons.check_circle_outline_rounded),
          label: Text(approveLabel),
        ),
        const SizedBox(height: 10),
        ElevatedButton.icon(
          // Same red as «رفض» everywhere else (applicants, the sheet).
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.error,
            foregroundColor: AppColors.white,
          ),
          onPressed: isBusy ? null : () => _confirmAndDecide(approve: false),
          icon: _decidingApprove == false
              ? _buttonSpinner(AppColors.white)
              : const Icon(Icons.cancel_outlined),
          label: const Text('رفض الطلب'),
        ),
      ],
    );
  }

  Widget _buttonSpinner(Color color) {
    return SizedBox(
      width: 20,
      height: 20,
      child: CircularProgressIndicator(color: color, strokeWidth: 2),
    );
  }
}

/// New admin review style only: shared HoneySectionCard/DetailRows remain
/// unchanged for screens outside the verification review flow.
class _ReviewSectionCard extends StatelessWidget {
  const _ReviewSectionCard({required this.title, required this.icon, required this.child});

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
          BoxShadow(color: Color(0x100E3859), blurRadius: 14, offset: Offset(0, 5)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 5, height: 25,
                decoration: BoxDecoration(
                  color: AppColors.honey,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(width: 9),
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
        if (i != 0) const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Divider(height: 1, thickness: 1, color: Color(0xFFEBEEF2)),
        ),
        rows[i],
      ],
    ],
  );
}

class _ReviewDetailRow extends StatelessWidget {
  const _ReviewDetailRow({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final Widget value;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 36, height: 36,
        decoration: BoxDecoration(
          color: const Color(0xFFE6F1FF),
          borderRadius: BorderRadius.circular(11),
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: 19, color: const Color(0xFF246BA4)),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(label, style: AppTextStyles.bodySmall.copyWith(
          color: AppColors.grey,
        )),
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
  const _ReviewDetailValueText(this.value, {this.isLtr = false});
  final String value;
  final bool isLtr;
  @override
  Widget build(BuildContext context) => Text(
    value.isEmpty ? 'غير متوفر' : value,
    textDirection: isLtr ? TextDirection.ltr : null,
    textAlign: TextAlign.start,
    softWrap: true,
    style: AppTextStyles.body.copyWith(
      color: AppColors.textBrown,
      fontWeight: FontWeight.w700,
    ),
  );
}
