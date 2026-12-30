import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../services/notification_service.dart';
import '../../../services/push_service.dart';
import '../../../services/suspension_service.dart';
import '../../auth/suspended/suspended_view.dart';
import '../../chat/views/chat_list_view.dart';
import '../account/seeker_account_view.dart';
import '../applications/seeker_application_item.dart';
import '../applications/seeker_applications_view.dart';
import '../opportunities/seeker_opportunities_view.dart';

class SeekerNavigationView extends StatefulWidget {
  const SeekerNavigationView({super.key});

  @override
  State<SeekerNavigationView> createState() => _SeekerNavigationViewState();
}

class _SeekerNavigationViewState extends State<SeekerNavigationView> {
  int _currentIndex = 0;
  int _applicationsVersion = 0;
  int _opportunitiesVersion = 0;

  SeekerApplicationFilter? _applicationsFilter;

  final NotificationService _notificationService = NotificationService();
  StreamSubscription<List<AppNotification>>? _notificationSub;

  /// Notifications already popped up on this screen. The stream can
  /// deliver one again before its popupShown flag is back (cache, then
  /// server), which showed the same message twice.
  final Set<String> _poppedIds = {};

  @override
  void initState() {
    super.initState();
    _checkSuspension();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      _notificationSub = _notificationService
          .watch(uid)
          .listen(_onNotifications, onError: (_) {});
    }
    // Notifications sent from the Firebase console.
    unawaited(PushService.start(role: 'seeker', onForeground: _onPush));
  }

  /// A Firebase notification that arrived with the app open.
  void _onPush(String title, String body) {
    if (!mounted) return;
    AppMessageDialog.success(
      context,
      title: title,
      message: body,
      autoClose: const Duration(seconds: 4),
    );
  }

  @override
  void dispose() {
    _notificationSub?.cancel();
    super.dispose();
  }

  /// A third missed deadline can happen while signed in: checked again
  /// whenever the home opens.
  Future<void> _checkSuspension() async {
    final info = await SuspensionService().check(role: 'seeker');
    if (info == null || !mounted) return;
    await SuspendedView.replace(context, info: info, role: 'seeker');
  }

  /// Work news (accepted, revision asked, deadline extended, approved...)
  /// pops up once, like on the Provider's side, and refreshes «طلباتي».
  Future<void> _onNotifications(List<AppNotification> items) async {
    final fresh = items
        .where((n) => !n.popupShown && !_poppedIds.contains(n.id))
        .toList();
    if (fresh.isEmpty || !mounted) return;
    for (final n in fresh) {
      _poppedIds.add(n.id);
      _notificationService.markPopupShown(n.id);
    }
    final latest = fresh.first;
    if (latest.isPositive) {
      AppMessageDialog.success(
        context,
        title: latest.title,
        message: latest.body,
        autoClose: const Duration(seconds: 4),
      );
    } else {
      AppMessageDialog.error(context, title: latest.title, message: latest.body);
    }
    if (NotificationService.workTypes.contains(latest.type)) {
      setState(() => _applicationsVersion++);
      if (latest.type == NotificationService.typeWorkFailed) {
        await _checkSuspension();
      }
    }
  }

  void _goToApplications() {
    setState(() {
      _currentIndex = 1;
      _applicationsFilter = SeekerApplicationFilter.underReview;
      _applicationsVersion++;
    });
  }

  List<Widget> get _tabs => [
    SeekerOpportunitiesView(
      key: ValueKey(_opportunitiesVersion),
      onApplied: _goToApplications,
    ),
        SeekerApplicationsView(
      key: ValueKey(_applicationsVersion),
      initialFilter: _applicationsFilter,
    ),
    const _ComingSoonTab(title: 'الاستشارات'),
    const ChatListView(),
    const SeekerAccountView(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _tabs),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() {
          _currentIndex = index;
          if (index == 0) _opportunitiesVersion++;
          if (index == 1) {
            _applicationsFilter = null;
            _applicationsVersion++;
          }
        }),
        type: BottomNavigationBarType.fixed,
        backgroundColor: AppColors.white,
        selectedItemColor: AppColors.primaryBlue,
        unselectedItemColor: AppColors.honey,
        items: const [
          BottomNavigationBarItem(
            icon: _NavIcon(Icons.work_outline, isSelected: false),
            activeIcon: _NavIcon(Icons.work_outline, isSelected: true),
            label: 'الفرص',
          ),
          BottomNavigationBarItem(
            icon: _NavIcon(Icons.assignment_outlined, isSelected: false),
            activeIcon: _NavIcon(Icons.assignment_outlined, isSelected: true),
            label: 'طلباتي',
          ),
          BottomNavigationBarItem(
            icon: _NavIcon(Icons.support_agent_outlined, isSelected: false),
            activeIcon: _NavIcon(
              Icons.support_agent_outlined,
              isSelected: true,
            ),
            label: 'الاستشارات',
          ),
          BottomNavigationBarItem(
            icon: _NavIcon(Icons.chat_bubble_outline, isSelected: false),
            activeIcon: _NavIcon(Icons.chat_bubble_outline, isSelected: true),
            label: 'الرسائل',
          ),
          BottomNavigationBarItem(
            icon: _NavIcon(Icons.person_outline, isSelected: false),
            activeIcon: _NavIcon(Icons.person_outline, isSelected: true),
            label: 'حسابي',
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

/// Simple placeholder shown for the three tabs that don't have a real
/// screen built yet.
class _ComingSoonTab extends StatelessWidget {
  const _ComingSoonTab({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundBlue,
      body: Center(child: Text('$title -- قريبًا', style: AppTextStyles.body)),
    );
  }
}
