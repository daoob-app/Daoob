import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Live password-strength feedback, shared by Seeker and Provider
/// registration and the change-password screen. Shows the four
/// requirements in two columns inside a light-blue box: a met one turns
/// green with a check, a missing one is red with a cross, as the user types.
class PasswordStrengthIndicator extends StatelessWidget {
  const PasswordStrengthIndicator({
    super.key,
    required this.password,
    this.soft = false,
  });

  final String password;

  /// Softer look (change-password page): a missing requirement is an
  /// empty grey circle instead of a red cross, on a peach box that turns
  /// green once everything is met.
  final bool soft;

  bool get hasMinLength => password.length >= 8;
  bool get hasUppercase => password.contains(RegExp(r'[A-Z]'));
  bool get hasLowercase => password.contains(RegExp(r'[a-z]'));
  bool get hasNumber => password.contains(RegExp(r'[0-9]'));

  /// Whether the password satisfies every requirement -- used by the
  /// controller's validator so the actual rule and the displayed
  /// checklist can never drift out of sync with each other.
  bool get isValid => hasMinLength && hasUppercase && hasLowercase && hasNumber;

  @override
  Widget build(BuildContext context) {
    if (password.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
            color: !soft
            ? AppColors.backgroundBlue.withValues(alpha: 0.6)
            : (isValid
                  ? AppColors.successLight
                  : AppColors.peach.withValues(alpha: 0.18)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _requirement('8 أحرف على الأقل', hasMinLength)),
              const SizedBox(width: 10),
              Expanded(child: _requirement('حرف كبير (A-Z)', hasUppercase)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _requirement('حرف صغير (a-z)', hasLowercase)),
              const SizedBox(width: 10),
              Expanded(child: _requirement('رقم واحد على الأقل', hasNumber)),
            ],
          ),
        ],
      ),
    );
  }

  /// One requirement: a small round badge (green check when met, red
  /// cross when missing) and its label in the same colour.
  Widget _requirement(String label, bool met) {
    if (soft) return _softRequirement(label, met);
    final Color color = met ? AppColors.successDark : AppColors.error;
    return Row(
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: met
                ? AppColors.successLight
                : AppColors.error.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(
            met ? Icons.check_rounded : Icons.close_rounded,
            size: 14,
            color: color,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: color,
              fontSize: 13,
              fontWeight: met ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _softRequirement(String label, bool met) {
    return Row(
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: met ? AppColors.success : Colors.transparent,
            shape: BoxShape.circle,
            border: met
                ? null
                : Border.all(color: AppColors.textBrown, width: 1.4),
          ),
          child: met
              ? const Icon(Icons.check_rounded, size: 14, color: AppColors.white)
              : null,
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            style: AppTextStyles.labelBold.copyWith(fontSize: 13),
          ),
        ),
      ],
    );
  }
}