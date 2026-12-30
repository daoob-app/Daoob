import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/widgets/avatar_picker.dart';
import '../../../core/widgets/skill_chip.dart';
import '../../../services/skill_service.dart';
import '../../auth/landing/honeycomb_background.dart';
import 'seeker_account_controller.dart';
import 'seeker_settings_view.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../ratings/reputation_badge.dart';
import '../../portfolio/my_portfolio_view.dart';
import '../../../services/portfolio_service.dart';
import '../../portfolio/portfolio_item_model.dart';
import '../../portfolio/portfolio_account_card.dart';

class SeekerAccountView extends StatefulWidget {
  const SeekerAccountView({super.key});

  @override
  State<SeekerAccountView> createState() => _SeekerAccountViewState();
}

class _SeekerAccountViewState extends State<SeekerAccountView> {
  final SeekerAccountController _controller = SeekerAccountController();

  String? _firstName;
  String? _lastName;
  double _rating = 0.0;
  String _avatarAsset = '';

  List<String> _skills = [];
  List<String> _availableDays = [];
  String _timePeriod = '';
  int _weeklyHours = 0;
  List<String> _portfolio = [];
    int _completedCount = 0;

  bool _isLoading = true;

  // Replace these paths if your six avatar filenames are different.
  final List<String> _avatarPaths = [
    'assets/images/character/icon_seeker_1.png',
    'assets/images/character/icon_seeker_2.png',
    'assets/images/character/icon_seeker_3.png',
    'assets/images/character/icon_seeker_4.png',
    'assets/images/character/icon_seeker_5.png',
    'assets/images/character/icon_seeker_6.png',
  ];

  @override
  void initState() {
    super.initState();
    _loadAccount();
  }

  Future<void> _loadAccount() async {
    final seeker = await _controller.loadSeeker();

    // The profile stores skill ids; the names come from the `skills`
    // collection (same as expertise fields).
        final skillNames = seeker == null
        ? const <String>[]
        : await SkillService().namesForIds(seeker.skills);
    final completed = seeker == null
        ? 0
        : await _controller.loadCompletedOpportunitiesCount();
    if (!mounted) return;

    if (seeker != null) {
      setState(() {
        _firstName = seeker.firstName;
        _lastName = seeker.lastName;
        _rating = seeker.rating;
        _avatarAsset = seeker.avatarAsset;

        _skills = skillNames;
        _availableDays = seeker.availableDays;
        _timePeriod = seeker.timePeriod;
        _weeklyHours = seeker.weeklyHours;
        _portfolio = seeker.portfolio;
        _completedCount = completed;
        _isLoading = false;
      });
    } else {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _chooseAvatar() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) {
        return AvatarPicker(avatarPaths: _avatarPaths);
      },
    );

    if (selected == null || !mounted) return;

        // A failed save used to fail silently (the picture just didn't
    // change); now the reason is shown, same as the Provider's page.
    try {
      final seeker = await _controller.loadSeeker();
      if (seeker == null) return;

      await _controller.updateAvatar(seeker, selected);
      if (!mounted) return;

      setState(() => _avatarAsset = selected);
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

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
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
                        builder: (_) => const SeekerSettingsView(),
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
                : _buildAccountBody(),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountBody() {
    if (_firstName == null) {
      return Center(
        child: Text('تعذر تحميل بيانات الحساب', style: AppTextStyles.body),
      );
    }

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
                    _buildHeader(),

                    const SizedBox(height: 20),

                    _buildStats(),

                    const SizedBox(height: 16),

                    _buildSkillsCard(),

                    const SizedBox(height: 12),

                    _buildAvailabilityCard(),

                    const SizedBox(height: 12),

                    const PortfolioAccountCard(),
                  ],
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Center(child: _buildAvatar()),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar() {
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
          child: _avatarAsset.isEmpty
              ? const Icon(Icons.person, size: 44, color: AppColors.textBrown)
              : Padding(
                  padding: const EdgeInsets.all(7),
                  child: Image.asset(_avatarAsset, fit: BoxFit.contain),
                ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        Text(
          '$_firstName $_lastName',
          textAlign: TextAlign.center,
          style: AppTextStyles.heading.copyWith(fontSize: 24),
        ),

        const SizedBox(height: 8),

        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.honey,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'باحث عن فرص',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.textBrown,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            // The rating is shown once, in the «التقييم» tile below.
          ],
        ),
      ],
    );
  }

  Widget _buildStats() {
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
            _completedCount == 0 ? 'لا يوجد' : '$_completedCount',
            'الفرص المكتملة',
          ),
        ),        const SizedBox(width: 10),
                Expanded(
          child: StreamBuilder<List<PortfolioItem>>(
            stream: PortfolioService().watchMine(),
            builder: (_, snap) =>
                _statTile('${snap.data?.length ?? 0}', 'أعمال'),
          ),
        ),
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

  Widget _buildSkillsCard() {
    return _sectionCard(
      title: 'المهارات',
      icon: Icons.workspace_premium_outlined,
      child: _skills.isEmpty
          ? Text('لم تتم إضافة مهارات بعد', style: AppTextStyles.bodySmall)
          : Wrap(
              spacing: 8,
              runSpacing: 8,
              // Shared with the applicant profile a Provider opens.
              children: _skills.map((skill) => SkillChip(skill)).toList(),
            ),
    );
  }

  Widget _buildAvailabilityCard() {
    return _sectionCard(
      title: 'التوفر',
      icon: Icons.calendar_month_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
  Text(
    'الأيام',
    style: AppTextStyles.caption.copyWith(
      fontWeight: FontWeight.w600,
      color: AppColors.grey,
    ),
  ),
  const SizedBox(height: 8),
          _availableDays.isEmpty
              ? Text('لم يتم تحديد الأيام', style: AppTextStyles.bodySmall)
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _availableDays
                 .map((day) => SkillChip(day))
                 .toList(),
                ),
          const Divider(height: 24),
          _availabilityRow(
            label: 'الفترة',
            value: _timePeriod.isEmpty ? 'لم يتم تحديد الفترة' : _timePeriod,
          ),
          const Divider(height: 24),
          _availabilityRow(
            label: 'الساعات الأسبوعية',
            value: '$_weeklyHours ساعة',
          ),
        ],
      ),
    );
  }

    /// Same row as the Provider's account page: grey label on one side,
  /// the value on the other.
 Widget _availabilityRow({required String label, required String value}) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      // Fixed label grey, the Seeker's own value brown.
      Text(
        label,
        style: AppTextStyles.caption.copyWith(
          fontWeight: FontWeight.w600,
          color: AppColors.grey,
        ),
      ),
      const SizedBox(width: 12),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: AppTextStyles.body,
        ),
      ),
    ],
  );
}

  Widget _buildPortfolioCard() {
    return _sectionCard(
      title: 'معرض الأعمال',
      icon: Icons.folder_open_outlined,
      child: _portfolio.isEmpty
          ? Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppColors.primaryBlue.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.photo_library_outlined,
                    color: AppColors.primaryBlue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'لا توجد أعمال في معرضك حتى الآن',
                        style: AppTextStyles.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'ستظهر الأعمال هنا بعد إكمال الفرص.',
                        style: AppTextStyles.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            )
          : Text('${_portfolio.length} أعمال', style: AppTextStyles.body),
    );
  }
  Widget _buildMyPortfolioCard() {
    return _sectionCard(
      title: 'معرض أعمالي',
      icon: Icons.folder_open_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.primaryBlue.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.photo_library_outlined,
                  color: AppColors.primaryBlue,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'أعمالك المعتمدة، وأنت من يقرر ما يظهر منها للآخرين.',
                  style: AppTextStyles.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MyPortfolioView()),
            ),
            child: const Text('فتح معرضي'),
          ),
        ],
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