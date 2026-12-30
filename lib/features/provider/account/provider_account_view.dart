import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/widgets/avatar_picker.dart';
import '../../../core/widgets/skill_chip.dart';
import '../../../core/widgets/status_pill.dart';
import '../../auth/landing/honeycomb_background.dart';
import '../models/provider_model.dart';
import 'provider_account_controller.dart';
import 'provider_settings_view.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../ratings/reputation_badge.dart';


/// Provider's own Account page -- shows identity-type-appropriate info
/// (Company and Expert show their field and background; Expert also
/// shows years of experience; a Normal Person sees neither card),
/// plus a verification-status badge. The gear icon leads to a Settings
/// page (mirrors Seeker's pattern), where the rest of the private
/// info, Payment History, and Notifications live.
class ProviderAccountView extends StatefulWidget {
  const ProviderAccountView({super.key});

  @override
  State<ProviderAccountView> createState() => _ProviderAccountViewState();
}

class _ProviderAccountViewState extends State<ProviderAccountView> {
  final ProviderAccountController _controller = ProviderAccountController();

  ProviderModel? _provider;
  bool _isLoading = true;

  /// Expertise is stored as field ids; these are the Arabic names
  /// resolved for display.
  List<String> _fieldNames = [];

  /// Opportunities this Provider has closed (work approved), from
  /// Firestore. 0 until loaded.
  int _completedCount = 0;

  @override
  void initState() {
    super.initState();
    _loadAccount();
  }

  Future<void> _loadAccount() async {
    final provider = await _controller.loadProvider();

    // Stored expertise is a list of field ids, so the Arabic names are
    // looked up for display. A lookup failure isn't fatal: the ids are
    // shown instead and the rest of the page still loads.
    var names = <String>[];
    var completed = 0;
    if (provider != null) {
      names = await _controller.loadFieldNames(provider.fieldsOfExpertise);
      completed = await _controller.loadCompletedOpportunitiesCount();
    }

    if (!mounted) return;
    setState(() {
      _provider = provider;
      _fieldNames = names;
      _completedCount = completed;
      _isLoading = false;
    });
  }

  Future<void> _chooseAvatar() async {
    if (_provider == null) return;

    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AvatarPicker(
        avatarPaths: _provider!.identityType == 'company'
            ? ProviderAccountController.companyAvatarOptions
            : ProviderAccountController.avatarOptions,
      ),
    );

    if (selected == null || !mounted) return;

    // A failed save used to fail silently (the picture just didn't
    // change); now the reason is shown, and printed in the console.
    try {
      final updated = await _controller.updateAvatar(_provider!, selected);
      if (!mounted) return;
      setState(() => _provider = updated);
    } catch (e) {
      debugPrint('updateAvatar failed: $e');
      if (!mounted) return;
      await AppMessageDialog.error(
        context,
        title: 'تعذر تغيير الصورة',
        message: 'تحقق من اتصالك بالإنترنت وحاول مرة أخرى.',
      );
    }
  }

  String _identityLabel(String identityType) {
    switch (identityType) {
      case 'company':
        return 'شركة';
      case 'expert':
        return 'خبير';
      default:
        return 'فرد';
    }
  }

  /// The real verification status: موثّق / قيد المراجعة / غير موثّق.
  /// (It used to always say «موثوق», even for a pending account.)
  Widget _verificationBadge() {
    final status = _provider?.verificationStatus ?? 'approved';

    // Verified: the same «موثّق» pill the Admin screens show
    // (StatusPill.verification -- light green, dark green text, check
    // icon). Which accounts count as verified is unchanged.
    if (status == 'approved') {
      return StatusPill.verification(status: 'approved', label: 'موثّق');
    }

    final (Color color, String label) = switch (status) {
      'pending' => (AppColors.peach, 'قيد المراجعة'),
      _ => (AppColors.error, 'غير موثّق'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(
          color: color,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: const Color(0xFFF5F9FF),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        title: Text(
          'حسابي',
          style: AppTextStyles.heading.copyWith(
            color: AppColors.white,
            fontSize: 28,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Container(
              decoration: const BoxDecoration(
                color: AppColors.white,
                shape: BoxShape.circle,
              ),
              child: IconButton(
                icon: const Icon(
                  Icons.settings_outlined,
                  color: AppColors.textBrown,
                ),
                   onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ProviderSettingsView(),
                    ),
                  );
                  if (!mounted) return;
                  _loadAccount();
                },
              ),
            ),
          ),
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
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _provider == null
              ? Center(
                  child: Text(
                    'تعذر تحميل بيانات الحساب',
                    style: AppTextStyles.body,
                  ),
                )
              : _buildBody(_provider!),
        ],
      ),
    );
  }

  Widget _buildBody(ProviderModel provider) {
    final isExpert = provider.identityType == 'expert';

    final topSpace = MediaQuery.paddingOf(context).top + kToolbarHeight + 8;

    return SingleChildScrollView(
      child: Column(
        children: [
          SizedBox(height: topSpace),
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 52),
                padding: const EdgeInsets.fromLTRB(20, 64, 20, 24),
                decoration: const BoxDecoration(
                  color: Color(0xFFF5F9FF),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(36)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(provider),
                    const SizedBox(height: 20),
                    _buildStats(provider),
                    const SizedBox(height: 16),

                    // Card 1 -- Expertise: Company and Expert only. A Normal
                    // Person has no field, no years and no background, so the
                    // whole card is hidden for them.
                    if (provider.identityType != 'normalPerson') ...[
                      _sectionCard(
                        title: 'الخبرة والمجال',
                        icon: Icons.workspace_premium_outlined,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Same badges as the Seeker's skills (SkillChip), so a
                            // field reads the same way a skill does.
                            Text(
                              'المجال',
                              style: AppTextStyles.caption.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (_fieldNames.isEmpty)
                              Text('غير محدد', style: AppTextStyles.bodySmall)
                            else
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: _fieldNames
                                    .map((name) => SkillChip(name))
                                    .toList(),
                              ),
                            // Years of experience: Expert only.
                            if (isExpert) ...[
                              const SizedBox(height: 10),
                              _infoRow(
                                label: 'سنوات الخبرة',
                                value: '${provider.experience} سنوات',
                              ),
                            ],
                            const SizedBox(height: 14),
                            const Divider(
                              color: AppColors.lightGrey,
                              thickness: 1,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              provider.identityType == 'company'
                                  ? 'نبذة عن الشركة'
                                  : 'الخلفية المهنية',
                              style: AppTextStyles.caption.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            // Long bios start as a 5-line preview with
                            // "قراءة المزيد"; short ones show in full.
                            provider.professionalBackground.isEmpty
                                ? Text(
                                    'لم تتم إضافة نبذة بعد',
                                    style: AppTextStyles.body,
                                  )
                                : _ExpandableBio(
                                    text: provider.professionalBackground,
                                    style: AppTextStyles.body,
                                  ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),
                    ],

                    // Card 2 -- Activity: completed consultations (Expert) or
                    // completed opportunities (Company/Normal Person). Rating is
                    // deliberately not repeated here -- it's already shown in the
                    // header above.
                    _sectionCard(
                      title: 'النشاط',
                      icon: Icons.insights_outlined,
                      child: _infoRow(
                        label: isExpert
                            ? 'الاستشارات المكتملة'
                            : 'الفرص المكتملة',
                        value: _completedLabel(isExpert),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Center(child: _buildAvatar(provider)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// One row: label on the right (grey, smaller), value on the far
  /// left -- used for the expertise and activity cards above.
  /// The value wraps onto extra lines instead of overflowing when the
  /// text is long (e.g. a long field-of-expertise name).
  Widget _infoRow({required String label, required String value}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 130),
          child: Text(
            label,
            style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            softWrap: true,
            style: AppTextStyles.body,
          ),
        ),
      ],
    );
  }

  Widget _buildAvatar(ProviderModel provider) {
    return GestureDetector(
      onTap: _chooseAvatar,
      child: Container(
        width: 104,
        height: 104,
        padding: const EdgeInsets.all(5),
        decoration: const BoxDecoration(
          color: AppColors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 14,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Container(
          decoration: const BoxDecoration(
            color: AppColors.honey,
            shape: BoxShape.circle,
          ),
          child: provider.avatarAsset.isEmpty
              ? const Icon(Icons.person, size: 44, color: AppColors.textBrown)
              : Padding(
                  padding: const EdgeInsets.all(7),
                  child: Image.asset(provider.avatarAsset, fit: BoxFit.contain),
                ),
        ),
      ),
    );
  }

  Widget _buildHeader(ProviderModel provider) {
    return Column(
      children: [
        Text(
          provider.identityType == 'company' && provider.companyName.isNotEmpty
              ? provider.companyName
              : '${provider.firstName} ${provider.lastName}',
          textAlign: TextAlign.center,
          style: AppTextStyles.heading.copyWith(fontSize: 24),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.honey,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                _identityLabel(provider.identityType),
                style: AppTextStyles.label.copyWith(
                  color: AppColors.textBrown,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            _verificationBadge(),
            // The rating is shown once, in the «التقييم» tile below.
          ],
        ),
      ],
    );
  }

  /// The completed count as shown: the real number of completed
  /// opportunities, or «لا يوجد» for none. Experts' consultations
  /// aren't built yet, so they always see «لا يوجد».
  String _completedLabel(bool isExpert) =>
      isExpert || _completedCount == 0 ? 'لا يوجد' : '$_completedCount';

  /// Rating, completed count, and (Expert only) years of experience.
  Widget _buildStats(ProviderModel provider) {
    final isExpert = provider.identityType == 'expert';

    return Row(
      children: [
        Expanded(
            child: ReputationBuilder(
            userId: FirebaseAuth.instance.currentUser?.uid ?? '',
            builder: (_, rep) => _statTile(rep?.averageLabel ?? '...', 'التقييم'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _statTile(
            _completedLabel(isExpert),
            isExpert ? 'الاستشارات المكتملة' : 'الفرص المكتملة',
          ),
        ),
        if (isExpert) ...[
          const SizedBox(width: 10),
          Expanded(child: _statTile('${provider.experience}', 'سنوات الخبرة')),
        ],
      ],
    );
  }

  Widget _statTile(String value, String label) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
        child: Column(
          children: [
            Text(value, style: AppTextStyles.heading.copyWith(fontSize: 20)),
            const SizedBox(height: 2),
                        // Fixed label grey, number brown (the value above).
            Text(
              label,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySmall.copyWith(
                fontSize: 13,
                color: AppColors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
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
                  decoration: BoxDecoration(
                    color: AppColors.honey,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(icon, color: AppColors.primaryBlue, size: 22),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: AppTextStyles.subheading.copyWith(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

/// A biography that starts as a [collapsedLines]-line preview. The
/// "قراءة المزيد" link appears only when the text really is cut off at
/// the current width and text size; tapping it shows the whole text
/// (no line limit), and "عرض أقل" collapses it again. Display only --
/// the text itself is never changed.
class _ExpandableBio extends StatefulWidget {
  const _ExpandableBio({
    required this.text,
    required this.style,
  });

  final String text;
  final TextStyle style;

  @override
  State<_ExpandableBio> createState() => _ExpandableBioState();
}

class _ExpandableBioState extends State<_ExpandableBio> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Measure the text exactly as it will be drawn to know whether
        // the preview would cut it off.
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: widget.style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 5,
        )..layout(maxWidth: constraints.maxWidth);
        final isLong = painter.didExceedMaxLines;
        painter.dispose();

        if (!isLong) {
          return Text(widget.text, style: widget.style);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.text,
              style: widget.style,
              maxLines: _isExpanded ? null : 5,
              overflow: _isExpanded
                  ? TextOverflow.visible
                  : TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            Semantics(
              button: true,
              child: InkWell(
                onTap: () => setState(() => _isExpanded = !_isExpanded),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    _isExpanded ? 'عرض أقل' : 'قراءة المزيد',
                    style: AppTextStyles.link,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}