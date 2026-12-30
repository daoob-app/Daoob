import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../validators/commercial_registration_validator.dart';

/// Live checklist under the Company «رقم السجل التجاري» field, in the
/// same colours as PhoneValidationIndicator / the email checklist: a peach
/// box while incomplete (green once valid), one requirement per line,
/// a green check for a met requirement and an empty circle for one
/// still missing. Both lines come from CommercialRegistrationValidator,
/// the same rules used when the form is submitted.
///
/// Hidden while the field is empty; shown from the first digit.
/// [showErrors] (the field was left, or «التالي» was tapped) turns any
/// requirement that is still not met red instead of neutral.
class CrNumberValidationIndicator extends StatelessWidget {
  const CrNumberValidationIndicator({
    super.key,
    required this.value,
    this.showErrors = false,
  });

  final String value;
  final bool showErrors;

  @override
  Widget build(BuildContext context) {
    if (value.isEmpty) return const SizedBox.shrink();

    final hasTenDigits = CommercialRegistrationValidator.hasTenDigits(value);
    final startsRight =
        CommercialRegistrationValidator.startsWithAllowedDigit(value);
    final isValid = CommercialRegistrationValidator.isValid(value);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isValid
            ? AppColors.success.withValues(alpha: 0.20)
            : AppColors.peach.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(12),
      ),
      // One requirement per line, stacked (start = right in RTL).
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _requirement('يتكون من 10 أرقام', hasTenDigits),
          const SizedBox(height: 6),
          _requirement('يبدأ بالرقم 7', startsRight),
        ],
      ),
    );
  }

  Widget _requirement(String label, bool met) {
    final failed = !met && showErrors;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          met
              ? Icons.check_circle
              : (failed ? Icons.cancel : Icons.circle_outlined),
          size: 14,
          color: met
              ? AppColors.success
              : (failed ? AppColors.error : AppColors.textBrown),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: AppTextStyles.caption.copyWith(
            color: failed ? AppColors.error : AppColors.textBrown,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
