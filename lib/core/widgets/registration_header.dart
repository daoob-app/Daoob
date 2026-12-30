import 'package:flutter/material.dart';

import '../../features/auth/landing/honeycomb_background.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'registration_step_progress.dart';

/// Top of every registration step (Provider and Seeker, Steps 1 - 3):
/// a blue honeycomb banner with the back button, the step title in
/// white and the role's bee, then the start of the light content sheet
/// with the "X من 3 — ..." label and the shared progress bar.
///
/// Layout only: the screen passes its own back action, and everything
/// below this header (fields, validation, buttons) is unchanged.
class RegistrationHeader extends StatelessWidget {
  const RegistrationHeader({
    super.key,
    required this.title,
    required this.beeAsset,
    required this.stepText,
    required this.currentStep,
    this.totalSteps = 3,
    this.onBack,
  });

  /// Background of the content sheet (and of the screen under it).
  static const Color sheetColor = Color(0xFFF5F9FF);

  static const String providerBee =
      'assets/images/character/bee_role_provider.png';
  static const String seekerBee = 'assets/images/character/bee_role_seeker.png';

  static const double _bannerHeight = 214;
  static const double _sheetRadius = 36;

  final String title;
  final String beeAsset;

  /// The step line exactly as shown, e.g. «1 من 3 — المعلومات الأساسية».
  final String stepText;
  final int currentStep;
  final int totalSteps;

  /// Defaults to closing this screen.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final width = MediaQuery.sizeOf(context).width;
    // The bee shrinks on narrow phones so the title keeps its room.
    final beeSize = (width * 0.42).clamp(120.0, 176.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: topInset + _bannerHeight,
          child: Stack(
            children: [
              const Positioned.fill(
                child: DecoratedBox(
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
              ),
              const Positioned.fill(
                child: HoneycombBackground(enterDelay: Duration.zero),
              ),
              // Rounded top of the content sheet.
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: _sheetRadius,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: sheetColor,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(_sheetRadius),
                    ),
                  ),
                ),
              ),
              // The role's bee, standing on the edge of the sheet.
              PositionedDirectional(
                end: 6,
                bottom: 0,
                width: beeSize,
                height: beeSize,
                child: ExcludeSemantics(
                  child: Image.asset(
                    beeAsset,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) =>
                        const SizedBox.shrink(),
                  ),
                ),
              ),
              PositionedDirectional(
                start: 16,
                top: topInset + 12,
                child: Container(
                  decoration: const BoxDecoration(
                    color: AppColors.white,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    tooltip: 'رجوع',
                    icon: const Icon(
                      Icons.arrow_back_ios,
                      color: AppColors.textBrown,
                      size: 18,
                    ),
                    onPressed: onBack ?? () => Navigator.maybePop(context),
                  ),
                ),
              ),
              PositionedDirectional(
                start: 20,
                end: beeSize + 14,
                top: topInset + 64,
                bottom: _sheetRadius + 8,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.heading.copyWith(
                        color: AppColors.white,
                        height: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        ColoredBox(
          color: sheetColor,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(stepText, style: AppTextStyles.labelBold),
                const SizedBox(height: 8),
                RegistrationStepProgress(
                  currentStep: currentStep,
                  totalSteps: totalSteps,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
