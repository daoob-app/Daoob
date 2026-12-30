import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Live phone-format feedback, shown while the user types -- matches
/// the exact rule enforced by validatePhone() (must be "05XXXXXXXX",
/// 10 digits total).
class PhoneValidationIndicator extends StatelessWidget {
  const PhoneValidationIndicator({super.key, required this.phone});

  final String phone;

  bool get isDigitsOnly => phone.isNotEmpty && RegExp(r'^\d+$').hasMatch(phone);
  bool get startsWithFive => phone.startsWith('5');
  bool get hasNineDigits => phone.length == 9;

  bool get isValid => isDigitsOnly && startsWithFive && hasNineDigits;

  @override
  Widget build(BuildContext context) {
    if (phone.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isValid
            ? AppColors.success.withValues(alpha: 0.20)
            : AppColors.peach.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        children: [
          _requirement('أرقام فقط', isDigitsOnly),
          _requirement('يبدأ بـ 5', startsWithFive),
          _requirement('9 أرقام ', hasNineDigits),
        ],
      ),
    );
  }

  Widget _requirement(String label, bool met) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          met ? Icons.check_circle : Icons.circle_outlined,
          size: 14,
          color: met ? AppColors.success : AppColors.textBrown,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: AppTextStyles.caption.copyWith(
            color: AppColors.textBrown,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
