import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/bar_section_card.dart';
import '../../core/widgets/honeycomb_page_scaffold.dart';
import '../../core/widgets/state_message_view.dart';
import '../../services/notification_service.dart';

/// «الإشعارات»: the signed-in user's notifications, newest first.
/// Opening the page marks them as read (the dot on the settings
/// option disappears).
///
/// Shared by every role -- it only shows the current user's own.
class NotificationsView extends StatefulWidget {
  const NotificationsView({super.key});

  @override
  State<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends State<NotificationsView> {
  final NotificationService _service = NotificationService();
  late final Stream<List<AppNotification>> _stream;
  StreamSubscription<List<AppNotification>>? _markReadSub;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    _stream = _service.watch(uid).asBroadcastStream();
    // Anything that arrives while the page is open counts as read too.
    _markReadSub = _stream.listen(_service.markAllRead);
  }

  @override
  void dispose() {
    _markReadSub?.cancel();
    super.dispose();
  }

  /// Notifications that were unread when they first showed up here.
  /// Opening the page marks them read at once, so the blue dot is kept
  /// from this set until the page closes.
  final Set<String> _unreadOnOpen = {};

  /// Selected filter; null = «الكل».
  String? _filter;

  static const List<String> _categoryOrder = [
    'الطلبات',
    'المدفوعات',
    'الاعتراضات',
    'حالة العمل',
    'الرسائل',
    'توثيق الحساب',
    'إشعار',
  ];

  static String _two(int v) => v.toString().padLeft(2, '0');

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// «اليوم» / «أمس» / «سابقًا».
  String _groupOf(DateTime? date) {
    if (date == null) return 'اليوم';
    final today = _day(DateTime.now());
    final day = _day(date);
    if (day == today) return 'اليوم';
    if (day == today.subtract(const Duration(days: 1))) return 'أمس';
    return 'سابقًا';
  }

  /// Time for today and yesterday (the group says the day), date for older.
  String _formatTime(DateTime? date) {
    if (date == null) return 'الآن';
    final time = '${_two(date.hour)}:${_two(date.minute)}';
    if (_groupOf(date) != 'سابقًا') return time;
    return '${date.year}/${_two(date.month)}/${_two(date.day)}  $time';
  }

  @override
  Widget build(BuildContext context) {
    return HoneycombPageScaffold(
      title: 'الإشعارات',
      headerHeight: 170,
      sheetTopGap: 44,
      titleSize: 24,
      scrollable: false,
      sheetPadding: EdgeInsets.zero,
      child: StreamBuilder<List<AppNotification>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const StateMessageView(
              imageAsset: 'assets/images/character/bee_hands_on_hips.png',
              title: 'تعذر تحميل الإشعارات',
              message: 'تحقق من اتصالك بالإنترنت وحاول مرة أخرى.',
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final items = snapshot.data!;
            for (final n in items) {
            if (!n.read) _unreadOnOpen.add(n.id);
          }
          if (items.isEmpty) {
            return const StateMessageView(
              imageAsset: 'assets/images/character/bee_holding_phone.png',
              title: 'لا توجد إشعارات',
              message: 'ستظهر هنا الإشعارات المتعلقة بحسابك.',
            );
          }

                    // Only the categories that have notifications get a chip.
          final present = items.map((n) => n.typeLabel).toSet();
          final categories =
              _categoryOrder.where(present.contains).toList();
          final filter = present.contains(_filter) ? _filter : null;
          final shown = filter == null
              ? items
              : items.where((n) => n.typeLabel == filter).toList();

          final children = <Widget>[];
          String? group;
          for (final n in shown) {
            final g = _groupOf(n.createdAt);
            if (g != group) {
              group = g;
              children.add(
                Padding(
                  padding: EdgeInsets.only(
                    top: children.isEmpty ? 0 : 8,
                    bottom: 10,
                  ),
                  child: Text(
                    g,
                    style: AppTextStyles.labelBold.copyWith(
                      color: AppColors.grey,
                      fontSize: 15,
                    ),
                  ),
                ),
              );
            }
            children
              ..add(_buildItem(n))
              ..add(const SizedBox(height: 12));
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 18),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    _chip('الكل', filter == null, () => _filter = null),
                    for (final c in categories)
                      _chip(c, filter == c, () => _filter = c),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  children: children,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback select) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: Material(
        color: selected ? AppColors.primaryBlue : AppColors.white,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(select),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Center(
              child: Text(
                label,
                style: selected
                    ? AppTextStyles.labelBold.copyWith(color: AppColors.white)
                    : AppTextStyles.labelBold,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Icon and colour of a notification's category. Bad news keeps the
  /// red colour whatever its category.
  ({IconData icon, Color color, Color tint}) _lookOf(AppNotification n) {
    if (!n.isPositive) {
      return (
        icon: Icons.info_outline_rounded,
        color: AppColors.error,
        tint: AppColors.error.withValues(alpha: 0.12),
      );
    }
    switch (n.typeLabel) {
      case 'المدفوعات':
        return (
          icon: Icons.payments_outlined,
          color: AppColors.successDark,
          tint: AppColors.successLight,
        );
      case 'الطلبات':
        return (
          icon: n.type == NotificationService.typeNewApplication
              ? Icons.person_add_alt_1_rounded
              : Icons.check_rounded,
          color: AppColors.primaryBlue,
          tint: AppColors.backgroundBlue,
        );
      case 'الاعتراضات':
        return (
          icon: Icons.verified_user_outlined,
          color: AppColors.honeyDark,
          tint: AppColors.honey.withValues(alpha: 0.35),
        );
      case 'الرسائل':
        return (
          icon: Icons.chat_bubble_outline_rounded,
          color: AppColors.primaryBlue,
          tint: AppColors.backgroundBlue,
        );
      case 'توثيق الحساب':
        return (
          icon: Icons.verified_outlined,
          color: AppColors.successDark,
          tint: AppColors.successLight,
        );
      default:
        return (
          icon: Icons.assignment_turned_in_outlined,
          color: AppColors.primaryBlue,
          tint: AppColors.backgroundBlue,
        );
    }
  }

  Widget _buildItem(AppNotification n) {
    final look = _lookOf(n);
    final unread = _unreadOnOpen.contains(n.id);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: BarSectionCard.shadow,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TintedIconTile(
            icon: look.icon,
            color: look.color,
            background: look.tint,
            size: 48,
            radius: 16,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        n.title,
                        style: AppTextStyles.titleBold.copyWith(fontSize: 16),
                      ),
                    ),
                    if (unread)
                      Container(
                        width: 9,
                        height: 9,
                        margin: const EdgeInsetsDirectional.only(
                          start: 8,
                          top: 6,
                        ),
                        decoration: const BoxDecoration(
                          color: AppColors.primaryBlue,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  n.body,
                  style: AppTextStyles.bodySmall.copyWith(
                    height: 1.6,
                    color: AppColors.textBrown.withValues(alpha: 0.75),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: look.tint,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        n.typeLabel,
                        style: AppTextStyles.captionBold.copyWith(
                          color: look.color,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(_formatTime(n.createdAt), style: AppTextStyles.caption),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
