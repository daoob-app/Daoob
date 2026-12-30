import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/state_message_view.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/tip_box.dart';
import '../models/admin_user_model.dart';
import 'admin_account_status_pill.dart';
import 'admin_user_details_view.dart';
import 'admin_user_labels.dart';
import 'admin_users_list_controller.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../widgets/admin_empty_state.dart';
import '../../../core/widgets/honeycomb_page_scaffold.dart';
import '../../../core/widgets/segmented_tabs.dart';

/// Admin -- list of every registered user (Seekers and Providers),
/// with search, a role filter, and pull-to-refresh. Tapping a user
/// opens their account details.
class AdminUsersListView extends StatefulWidget {
  const AdminUsersListView({
    super.key,
    this.initialFilter = AdminRoleFilter.all,
  });

  /// Which role filter the screen opens on. Lets the Dashboard's
  /// numbers act as shortcuts -- e.g. tapping "مقدمو الخدمة" opens this
  /// screen already filtered to Providers.
  final AdminRoleFilter initialFilter;

  @override
  State<AdminUsersListView> createState() => _AdminUsersListViewState();
}

class _AdminUsersListViewState extends State<AdminUsersListView> {
  final AdminUsersListController _controller = AdminUsersListController();
  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;

  /// Only set when there is no list to show at all (first load failed).
  String? _loadError;

  /// Provider identityType chosen under "مقدمو الخدمة" ('company' /
  /// 'normalPerson' / 'expert'), or null for all providers. Only
  /// applied while the Providers tab is selected.
  String? _providerType;

  /// identityType values written by provider registration, in the
  /// order the filter shows them. Labels come from AdminUserLabels.
  static const List<String> _providerTypes = [
    'company',
    'normalPerson',
    'expert',
  ];

  @override
  void initState() {
    super.initState();
    _controller.roleFilter = widget.initialFilter;
    _loadUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    final error = await _controller.loadUsers();
    if (!mounted) return;

    setState(() {
      _isLoading = false;
      _loadError = _controller.hasLoaded ? null : error;
    });

    // A refresh failed but we still have the previous list: keep it on
    // screen and just tell the Admin it couldn't be updated.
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
    await _loadUsers();
  }

  /// Switches the main role tab. Leaving "مقدمو الخدمة" drops the
  /// provider-type choice so it can't affect the other tabs.
  void _selectRole(AdminRoleFilter filter) {
    setState(() {
      _controller.roleFilter = filter;
      if (filter != AdminRoleFilter.providers) _providerType = null;
    });
  }

  /// The controller's list (role + search), narrowed by provider type
  /// when one is chosen on the Providers tab. Uses the identityType
  /// already loaded with each user -- no extra Firestore read.
  List<AdminUserModel> _visibleUsers() {
    final users = _controller.visibleUsers;
    final type = _providerType;
    if (_controller.roleFilter != AdminRoleFilter.providers || type == null) {
      return users;
    }
    return users.where((user) => user.identityType == type).toList();
  }

  void _openDetails(AdminUserModel user) {
    // Guards against a double tap pushing the same screen twice.
    if (ModalRoute.of(context)?.isCurrent != true) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            AdminUserDetailsView(uid: user.uid, roleHint: user.role),
      ),
    ).then((_) {
      // The Admin may have suspended or unsuspended the account there:
      // re-read the list so its status matches the details screen.
      if (mounted) _loadUsers();
    });
  }

  @override
  Widget build(BuildContext context) {
    return HoneycombPageScaffold(
      title: 'المستخدمون',
      showBackButton: false,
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
        title: 'تعذر تحميل المستخدمين',
        message: _loadError!,
        onRetry: _retry,
      );
    }

    final visibleUsers = _visibleUsers();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_controller.isFromCache) _offlineBanner(),
        _buildSearchAndFilters(),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadUsers,
            child: _buildList(visibleUsers),
          ),
        ),
      ],
    );
  }

  /// Firestore served this list from its offline cache, so it may not
  /// reflect the latest signups or status changes.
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

  Widget _buildSearchAndFilters() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            onChanged: (value) =>
                setState(() => _controller.searchQuery = value),
            decoration: InputDecoration(
              hintText: _searchHint(),
              suffixIcon: _controller.searchQuery.isEmpty
                  ? const Icon(Icons.search, color: AppColors.grey)
                  : IconButton(
                      icon: const Icon(Icons.close, color: AppColors.grey),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _controller.searchQuery = '');
                      },
                    ),
            ),
          ),
          const SizedBox(height: 12),
          _roleTabs(),
          if (_controller.roleFilter == AdminRoleFilter.providers) ...[
            const SizedBox(height: 10),
            _providerTypeFilter(),
          ],
        ],
      ),
    );
  }

  /// Search hint that names the selected tab's users.
  String _searchHint() {
    switch (_controller.roleFilter) {
      case AdminRoleFilter.all:
        return 'ابحث بالاسم أو البريد أو رقم الجوال';
      case AdminRoleFilter.seekers:
        return 'ابحث عن باحث بالاسم أو البريد أو رقم الجوال';
      case AdminRoleFilter.providers:
        return 'ابحث عن مقدم خدمة بالاسم أو البريد أو رقم الجوال';
    }
  }

  /// The three role tabs: الكل | الباحثون | مقدمو الخدمة. Selecting one
  /// filters the already-loaded list right away (no new Firestore
  /// read); the search text is kept and applies within the tab.
  Widget _roleTabs() {
    return SegmentedTabs<AdminRoleFilter>(
      tabs: const [
        SegmentedTab(value: AdminRoleFilter.all, label: 'الكل'),
        SegmentedTab(value: AdminRoleFilter.seekers, label: 'الباحثون'),
        SegmentedTab(value: AdminRoleFilter.providers, label: 'مقدمو الخدمة'),
      ],
      selected: _controller.roleFilter,
      onChanged: _selectRole,
    );
  }

  /// Secondary filter, shown only on the Providers tab:
  /// شركة | فرد | خبير. The selected chip shows a small × inside it;
  /// tapping that chip again clears it, showing all providers.
  Widget _providerTypeFilter() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final type in _providerTypes)
          ChoiceChip(
            label: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_providerType == type) ...[
                  const Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: AppColors.textBrown,
                  ),
                  const SizedBox(width: 4),
                ],
                Text(AdminUserLabels.identityType(type)),
              ],
            ),
            labelStyle: AppTextStyles.label,
            showCheckmark: false,
            visualDensity: VisualDensity.compact,
            selected: _providerType == type,
            selectedColor: AppColors.honey,
            backgroundColor: AppColors.white,
            side: const BorderSide(color: AppColors.lightGrey),
            onSelected: (selected) =>
                setState(() => _providerType = selected ? type : null),
          ),
      ],
    );
  }

  Widget _buildList(List<AdminUserModel> users) {
    if (!_controller.hasAnyUsers) {
      // Full width so it stays centered (see the no-results note below).
      return const SizedBox(
        width: double.infinity,
        child: AdminEmptyState(
          title: 'لا يوجد مستخدمون بعد',
          message: 'سيظهر هنا كل من يسجّل في دؤوب من باحثين ومقدمي خدمة.',
        ),
      );
    }

    if (users.isEmpty) {
      // Full width: RefreshIndicator's Stack lets its child shrink to
      // its content, which pushed this message to the right in RTL.
      return const SizedBox(
        width: double.infinity,
        child: AdminEmptyState(
          title: 'لا توجد نتائج',
          message: 'لا يوجد مستخدم يطابق البحث أو التصفية الحالية.',
        ),
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      itemCount: users.length + 1,
      separatorBuilder: (_, index) => SizedBox(height: index == 0 ? 8 : 10),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Text(
            'عدد النتائج: ${users.length}',
            style: AppTextStyles.captionSemiBold,
          );
        }
        return _userCard(users[index - 1]);
      },
    );
  }

  Widget _userCard(AdminUserModel user) {
    final name = user.fullName.isNotEmpty ? user.fullName : 'بدون اسم';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetails(user),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              _initialsAvatar(user),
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
                    Text(
                      user.email.isNotEmpty
                          ? user.email
                          : 'لا يوجد بريد إلكتروني',
                      style: AppTextStyles.caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: user.email.isNotEmpty
                          ? TextDirection.ltr
                          : null,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        StatusBadge(
                          label: AdminUserLabels.role(user.role),
                          color: AppColors.textBrown,
                          backgroundColor: AppColors.honey.withValues(
                            alpha: 0.4,
                          ),
                        ),
                        AdminAccountStatusPill(
                          status: user.accountStatus,
                          label: AdminUserLabels.accountStatus(
                            user.accountStatus,
                          ),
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

  /// Honey circle with the user's chosen avatar -- or the first letter
  /// of their name if they haven't picked one (or the saved path is
  /// no longer a valid asset).
  Widget _initialsAvatar(AdminUserModel user) {
    final initial = user.fullName.isNotEmpty
        ? user.fullName.characters.first
        : null;
    final fallback = initial == null
        ? const Icon(Icons.person, color: AppColors.textBrown)
        : Text(initial, style: AppTextStyles.titleBold);

    return Container(
      width: 48,
      height: 48,
      decoration: const BoxDecoration(
        color: AppColors.honey,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: user.avatarAsset.isEmpty
          ? fallback
          : Padding(
              padding: const EdgeInsets.all(6),
              child: Image.asset(
                user.avatarAsset,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => fallback,
              ),
            ),
    );
  }
}
