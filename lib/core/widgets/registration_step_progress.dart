import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Small "step X of N" progress bar, shared by all three registration steps.
class RegistrationStepProgress extends StatelessWidget {
  const RegistrationStepProgress({
    super.key,
    required this.currentStep,
    required this.totalSteps,
  });

  final int currentStep;
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(totalSteps, (i) {
        final isActive = i < currentStep;
        return Expanded(
          child: Container(
            margin: EdgeInsets.only(left: i == totalSteps - 1 ? 0 : 6),
            height: 6,
            decoration: BoxDecoration(
              // A real medium grey (not the near-white lightGrey), so it
              // stays clearly visible against the light blue background
              // regardless of screen brightness.
              color: isActive
                  ? AppColors.primaryBlue
                  : AppColors.grey.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        );
      }),
    );
  }
}
