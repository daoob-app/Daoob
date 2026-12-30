import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../services/notification_service.dart';
import '../../../services/push_service.dart';
import '../../../services/auth_service.dart';
import '../../../services/provider_service.dart';
import '../../chat/views/chat_list_view.dart';
import '../account/provider_account_view.dart';
import '../models/provider_model.dart';
import '../opportunities/provider_opportunities_view.dart';

/// The Provider's main navigation screen. Tabs differ by identity type:
/// - Expert:                 Account, Messages, Consultations
/// - Company / Normal Person: Account, Messages, Opportunities
///
/// Loads the Provider's own data once (just to know identityType and
/// verificationStatus), separately from ProviderAccountView's own load
/// -- a small, deliberate duplication, kept simple rather than sharing
/// state across screens this late in the build.
class ProviderNavigationView extends StatefulWidget {
  const ProviderNavigationView({super.key});

  @override
  State<ProviderNavigationView> createState() => _ProviderNavigationViewState();
}

class _ProviderNavigationViewState extends State<ProviderNavigationView> {
  final AuthService _authService = AuthService();
  final ProviderService _providerService = ProviderService();

  int _currentIndex = 0;
  ProviderModel? _provider;
  bool _isLoading = true;

  final NotificationService _notificationService = NotificationService();
  StreamSubscription<List<AppNotification>>? _notificationSub;

  /// Notifications already popped up on this screen. The stream can
  /// deliver one again before its popupShown flag is back (cache, then
  /// server), which showed the same message twice.
  final Set<String> _poppedIds = {};

  @override
  void initState() {
    super.initState();
    _load();
    final uid = _authService.currentUser?.uid;
    if (uid != null) {
      _notificationSub = _notificationService
          .watch(uid)
          .listen(_onNotifications, onError: (_) {});
    }
    // Notifications sent from the Firebase console.
    unawaited(PushService.start(role: 'provider', onForeground: _onPush));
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

  /// A new notification (e.g. the Admin approved or rejected the
  /// verification) pops up once as the app's own message -- also when
  /// it arrived while the app was closed, on the next open.
  Future<void> _onNotifications(List<AppNotification> items) async {
    final fresh = items
        .where((n) => !n.popupShown && !_poppedIds.contains(n.id))
        .toList();
    if (fresh.isEmpty || !mounted) return;

    for (final n in fresh) {
      _poppedIds.add(n.id);
      _notificationService.markPopupShown(n.id);
    }

    // The list is newest first: only the latest one is shown.
    // Payment notifications are written by this phone right after the
    // screen already showed the result, so they only go to the list.
    final popups = fresh.where((n) => !n.type.startsWith('payment')).toList();
    if (popups.isEmpty) return;
    final latest = popups.first;
    if (latest.isPositive) {
      AppMessageDialog.success(
        context,
        title: latest.title,
        message: latest.body,
        autoClose: const Duration(seconds: 4),
      );
    } else {
      AppMessageDialog.error(
        context,
        title: latest.title,
        message: latest.body,
      );
    }

    // The verification status changed: reload it, so the soft lock on
    // «إنشاء فرصة» updates without logging out and in again.
    final isVerification =
        latest.type == NotificationService.typeVerificationApproved ||
        latest.type == NotificationService.typeVerificationRejected;
    if (isVerification) await _load();
  }

  Future<void> _load() async {
    final uid = _authService.currentUser?.uid;
    if (uid != null) {
      _provider = await _providerService.getProvider(uid);
      final provider = _provider;
      if (provider != null) {
        // Seekers see the picture from the public profile.
        unawaited(_providerService.syncPublicAvatar(provider));
      }
    }
    if (mounted) setState(() => _isLoading = false);
  }

  bool get _isExpert => _provider?.identityType == 'expert';

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.backgroundBlue,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final thirdTabLabel = _isExpert ? 'الاستشارات' : 'الفرص';
    final thirdTabIcon = _isExpert
        ? Icons.support_agent_outlined
        : Icons.work_outline;

    final tabs = [
      _isExpert
          ? const _ComingSoonTab(title: 'الاستشارات')
          // Soft lock: a Company still under review (or rejected) can
          // see the tab but not create opportunities.
          : ProviderOpportunitiesView(
              verificationStatus:
                  _provider?.verificationStatus ?? 'approved',
            ),

      const ChatListView(),

      const ProviderAccountView(),
    ];

    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: tabs),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() => _currentIndex = index);
          // Reload the status, so a CR change (or an Admin decision)
          // updates the soft lock on «إنشاء فرصة».
          _load();
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: AppColors.white,
        selectedItemColor: AppColors.primaryBlue,
        unselectedItemColor: AppColors.honey,
        items: [
          BottomNavigationBarItem(
            icon: _NavIcon(thirdTabIcon, isSelected: false),
            activeIcon: _NavIcon(thirdTabIcon, isSelected: true),
            label: thirdTabLabel,
          ),
          const BottomNavigationBarItem(
            icon: _NavIcon(Icons.chat_bubble_outline, isSelected: false),
            activeIcon: _NavIcon(Icons.chat_bubble_outline, isSelected: true),
            label: 'الرسائل',
          ),
          const BottomNavigationBarItem(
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

/// Simple placeholder for Messages, until that feature is built.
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
