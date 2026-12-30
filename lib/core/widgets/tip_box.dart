import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// A small honey-tinted "tip" box with an icon, used across the app for
/// short informational hints (e.g. "we'll use this number to verify
/// your account", "this helps us rank applicants later").
///
/// Shared so every screen uses the exact same visual style instead of
/// each one rebuilding its own version.
class TipBox extends StatelessWidget {
  const TipBox(this.text, {super.key, this.icon = Icons.info_outline});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.honey.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.honey, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: AppTextStyles.bodySmall)),
        ],
      ),
    );
  }
}
