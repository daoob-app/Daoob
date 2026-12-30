import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Live email-format feedback, shown while the user types -- same
/// visual pattern as PasswordStrengthIndicator (checklist that fills
/// in as requirements are met, card turns green once fully valid).
class EmailValidationIndicator extends StatelessWidget {
  const EmailValidationIndicator({super.key, required this.email});

  final String email;

  bool get hasLocalPart => email.split('@')[0].isNotEmpty;
  bool get hasAtSymbol => email.contains('@');
  bool get hasValidDomain {
    if (!email.contains('@')) return false;

    final parts = email.split('@');
    if (parts.length != 2) return false;

    final domain = parts[1].toLowerCase().trim();

    const validDomains = {
      'gmail.com',
      'outlook.com',
      'hotmail.com',
      'live.com',
      'yahoo.com',
      'icloud.com',
      'me.com',
      'msn.com',
      'proton.me',
      'protonmail.com',
      'aol.com',
      'daoob.com',
    };

    return validDomains.contains(domain);
  }

  bool get isValid => hasLocalPart && hasAtSymbol && hasValidDomain;

  @override
  Widget build(BuildContext context) {
    if (email.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isValid
            ? AppColors.success.withValues(alpha: 0.20)
            : AppColors.peach.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'مثال: ',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textBrown,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'name@gmail.com',
                textDirection: TextDirection.ltr,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textBrown,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _requirement('الاسم (مثل: name)', hasLocalPart),
          const SizedBox(height: 4),
          _requirement('علامة @', hasAtSymbol),
          const SizedBox(height: 4),
          _requirement('نطاق صحيح (مثل: gmail.com)', hasValidDomain),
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
