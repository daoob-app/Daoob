import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// The "discard unsaved changes?" bottom sheet -- same visual language
/// as LogoutConfirmationSheet, shared so any edit screen's back arrow
/// can show the same confirmation instead of each one rebuilding it.
///
/// [onDiscard] is called when the user confirms -- it should close
/// this sheet AND leave the edit screen (the caller decides how).
class DiscardChangesSheet extends StatelessWidget {
  const DiscardChangesSheet({
    super.key,
    required this.onDiscard,
    this.message = defaultMessage,
  });

  static const String defaultMessage = 'التغييرات التي قمت بها لن يتم حفظها.';

  final VoidCallback onDiscard;
  final String message;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 45,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.lightGrey,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'تجاهل التغييرات؟',
              style: AppTextStyles.titleBold,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: onDiscard,
                child: const Text('تجاهل التغييرات'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('متابعة التعديل'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}