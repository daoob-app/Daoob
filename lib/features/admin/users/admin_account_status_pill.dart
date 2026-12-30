import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/status_pill.dart';
import '../models/admin_user_model.dart';

/// The account-status badge on the Admin users list and user details.
///
/// «موقوف» is the same StatusPill as «نشط» (same shape, size, padding,
/// radius, font and icon size); only the colours change: a soft red
/// background with red text and icon, instead of soft green. Every
/// other status is exactly StatusPill.account, so «نشط» is unchanged.
///
/// Lives here rather than in the shared core StatusPill, so no other
/// screen is affected.
class AdminAccountStatusPill extends StatelessWidget {
  const AdminAccountStatusPill({
    super.key,
    required this.status,
    required this.label,
  });

  final String status;
  final String label;

  /// Soft red: the error colour, lightly tinted over white, so it reads
  /// the same on a white card and on the blue profile header.
  static final Color suspendedBackground = Color.alphaBlend(
    AppColors.error.withValues(alpha: 0.16),
    AppColors.white,
  );

  @override
  Widget build(BuildContext context) {
    if (status == AdminUserModel.statusSuspended) {
      return StatusPill(
        label: label,
        icon: Icons.block_rounded,
        background: suspendedBackground,
        foreground: AppColors.error,
      );
    }
    return StatusPill.account(status: status, label: label);
  }
}
