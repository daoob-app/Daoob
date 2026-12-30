import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../dashboard/admin_dashboard_view.dart';
import '../disputes/admin_disputes_view.dart';
import '../users/admin_users_list_controller.dart';
import '../users/admin_users_list_view.dart';
import '../verifications/admin_verifications_view.dart';

/// The Admin's main screen after login -- same bottom-bar pattern as
/// SeekerNavigationView / ProviderNavigationView.
///
class AdminNavigationView extends StatefulWidget {
  const AdminNavigationView({super.key});

  @override
  State<AdminNavigationView> createState() => _AdminNavigationViewState();
}

class _AdminNavigationViewState extends State<AdminNavigationView> {
  int _currentIndex = 0;
  final AdminRoleFilter _usersFilter = AdminRoleFilter.all;

  @override
  Widget build(BuildContext context) {
    final tabs = [
      const AdminDashboardView(),
      AdminUsersListView(
        key: ValueKey(_usersFilter),
        initialFilter: _usersFilter,
      ),
      const AdminVerificationsView(),
      const AdminDisputesView(),
    ];

    return Scaffold(
      // sizing: expand makes every tab fill the body. Without it,
      // IndexedStack measures loosely and a page that divides its own
      // height (the honeycomb scaffold) is squeezed.
      body: IndexedStack(
        index: _currentIndex,
        sizing: StackFit.expand,
        children: tabs,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed,
        backgroundColor: AppColors.white,
        selectedItemColor: AppColors.primaryBlue,
        unselectedItemColor: AppColors.honey,
        items: const [
          BottomNavigationBarItem(
            icon: _NavIcon(Icons.dashboard_outlined, isSelected: false),
            activeIcon: _NavIcon(Icons.dashboard_outlined, isSelected: true),
            label: 'لوحة التحكم',
          ),
          BottomNavigationBarItem(
            icon: _NavIcon(Icons.group_outlined, isSelected: false),
            activeIcon: _NavIcon(Icons.group_outlined, isSelected: true),
            label: 'المستخدمون',
          ),
          BottomNavigationBarItem(
            icon: _NavIcon(Icons.verified_user_outlined, isSelected: false),
            activeIcon: _NavIcon(
              Icons.verified_user_outlined,
              isSelected: true,
            ),
            label: 'التحقق',
          ),
          BottomNavigationBarItem(
            icon: _NavIcon(Icons.gavel_outlined, isSelected: false),
            activeIcon: _NavIcon(Icons.gavel_outlined, isSelected: true),
            label: 'الاعتراضات',
          ),
        ],
      ),
    );
  }
}

/// Bottom-navigation icon. The selected tab gets a soft light-blue pill
/// behind its icon; unselected icons keep the same padding (transparent)
/// so every tab stays the same height and the labels stay aligned.
class _NavIcon extends StatelessWidget {
  const _NavIcon(this.icon, {required this.isSelected});

  final IconData icon;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      decoration: BoxDecoration(
        color: isSelected ? AppColors.backgroundBlue : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Icon(icon),
    );
  }
}
