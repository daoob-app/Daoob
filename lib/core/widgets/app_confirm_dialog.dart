import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// A yes/no question in the same look as [AppMessageDialog]: rounded
/// card, a bee on top, a coloured title and full-width buttons.
///
/// Returns true if the user taps the confirm button, false if they tap
/// the cancel button, and null if the dialog is dismissed.
class AppConfirmDialog extends StatelessWidget {
  const AppConfirmDialog._({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.isDanger,
    required this.imageAsset,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final bool isDanger;
  final String imageAsset;

  static Future<bool?> show(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    String cancelLabel = 'رجوع',
    bool isDanger = false,
    String imageAsset = 'assets/images/character/bee_looking_right.png',
  }) {
    return showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (_) => AppConfirmDialog._(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        isDanger: isDanger,
        imageAsset: imageAsset,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = isDanger ? AppColors.error : AppColors.primaryBlue;

    return Dialog(
      backgroundColor: AppColors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              imageAsset,
              height: 110,
              fit: BoxFit.contain,
              // A missing image falls back to an icon, never to nothing.
              errorBuilder: (context, error, stackTrace) => Icon(
                Icons.help_outline_rounded,
                size: 64,
                color: color,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: AppTextStyles.titleBold.copyWith(color: color),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: AppTextStyles.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: ElevatedButton.styleFrom(backgroundColor: color),
                child: Text(confirmLabel),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(cancelLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}