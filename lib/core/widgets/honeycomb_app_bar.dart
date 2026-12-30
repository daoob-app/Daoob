import 'package:flutter/material.dart';

import '../../features/auth/landing/honeycomb_background.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'app_back_button.dart';

/// The blue gradient header with the honeycomb and a rounded bottom edge,
/// the same one as the opportunities list, with the shared back button.
class HoneycombAppBar extends StatelessWidget implements PreferredSizeWidget {
  const HoneycombAppBar({super.key, required this.title, this.onBack});

  final String title;

  /// What the back button does; by default it just goes back.
  final VoidCallback? onBack;

  // 76 for the toolbar + 24 for the rounded bottom edge.
  @override
  Size get preferredSize => const Size.fromHeight(100);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: false,
      leading: AppBackButton(onPressed: onBack),
      centerTitle: false,
      toolbarHeight: 76,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: AppColors.primaryBlue,
      flexibleSpace: const Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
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
          HoneycombBackground(enterDelay: Duration.zero),
        ],
      ),
      title: Text(
        title,
        style: AppTextStyles.heading.copyWith(
          color: AppColors.white,
          fontSize: 24,
        ),
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(24),
        child: Container(
          height: 24,
          decoration: const BoxDecoration(
            color: Color(0xFFF5F9FF),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
        ),
      ),
    );
  }
}