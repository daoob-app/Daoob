import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class RequiredFieldLabel extends StatelessWidget {
  const RequiredFieldLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: AppTextStyles.labelBold),
        const SizedBox(width: 4),
        Text(
          '*',
          style: AppTextStyles.labelBold.copyWith(color: AppColors.error),
        ),
      ],
    );
  }
}
