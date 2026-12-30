import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Small filled pill with an icon and a label -- used for roles and
/// statuses on the blue hero cards and in detail rows.
///
/// Use the named constructors for the stored status values, so every
/// screen colours them the same way. The Arabic [label] is passed in by
/// the caller (e.g. from AdminUserLabels), so this widget knows nothing
/// about any feature.
///
/// Usage:
///   StatusPill.verification(status: 'approved', label: 'موثّق')
///   StatusPill.account(status: 'active', label: 'نشط')
///   StatusPill(label: 'خبير', icon: Icons.workspace_premium_outlined,
///       background: AppColors.honey, foreground: AppColors.textBrown)
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
  });

  /// verificationStatus: 'approved' = green, 'pending' = peach,
  /// 'rejected' = red on white, anything else = grey on white.
  factory StatusPill.verification({
    Key? key,
    required String status,
    required String label,
  }) {
    switch (status) {
      case 'approved':
        return StatusPill(
          key: key,
          label: label,
          icon: Icons.verified_outlined,
          background: AppColors.successLight,
          foreground: AppColors.successDark,
        );
      case 'pending':
        // Light blue, the same as «قيد التنفيذ» on an opportunity:
        // work in progress. Peach read as a warning or a rejection.
        return StatusPill(
          key: key,
          label: label,
          icon: Icons.schedule_rounded,
          background: AppColors.backgroundBlue,
          foreground: AppColors.primaryBlue,
        );
      case 'rejected':
        return StatusPill(
          key: key,
          label: label,
          icon: Icons.cancel_outlined,
          background: Color.alphaBlend(AppColors.error.withValues(alpha: 0.2), AppColors.white),
          foreground: AppColors.error,
        );
      default:
        return StatusPill(
          key: key,
          label: label,
          icon: Icons.help_outline_rounded,
          background: AppColors.white,
          foreground: AppColors.grey,
        );
    }
  }

  /// accountStatus: 'active' = green, 'suspended' = red on white,
  /// anything else = grey on white.
  factory StatusPill.account({
    Key? key,
    required String status,
    required String label,
  }) {
    switch (status) {
      case 'active':
        return StatusPill(
          key: key,
          label: label,
          icon: Icons.check_circle_outline_rounded,
          background: AppColors.successLight,
          foreground: AppColors.successDark,
        );
      case 'suspended':
        return StatusPill(
          key: key,
          label: label,
          icon: Icons.block_rounded,
          background: AppColors.white,
          foreground: AppColors.error,
        );
      default:
        return StatusPill(
          key: key,
          label: label,
          icon: Icons.help_outline_rounded,
          background: AppColors.white,
          foreground: AppColors.grey,
        );
    }
  }
    /// application status: 'accepted' = green, 'pending' = peach,
  /// 'rejected' = red on white, 'closed' = grey on white (the applicant
  /// was never rejected, the opportunity simply got filled).
  factory StatusPill.application({
    Key? key,
    required String status,
    required String label,
  }) {
    switch (status) {
      case 'accepted':
        return StatusPill(
          key: key,
          label: label,
          icon: Icons.check_circle_outline_rounded,
          background: AppColors.successLight,
          foreground: AppColors.successDark,
        );
      case 'pending':
        return StatusPill(
          key: key,
          label: label,
          icon: Icons.schedule_rounded,
          background: AppColors.peach,
          foreground: AppColors.textBrown,
        );
      case 'rejected':
        return StatusPill(
          key: key,
          label: label,
          icon: Icons.cancel_outlined,
          background: Color.alphaBlend(
            AppColors.error.withValues(alpha: 0.2),
            AppColors.white,
          ),
          foreground: AppColors.error,
        );
      case 'closed':
        return StatusPill(
          key: key,
          label: label,
          icon: Icons.lock_outline_rounded,
          background: AppColors.white,
          foreground: AppColors.grey,
        );
      default:
        return StatusPill(
          key: key,
          label: label,
          icon: Icons.help_outline_rounded,
          background: AppColors.white,
          foreground: AppColors.grey,
        );
    }
  }

  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: foreground),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTextStyles.captionBold.copyWith(color: foreground),
          ),
        ],
      ),
    );
  }
}
