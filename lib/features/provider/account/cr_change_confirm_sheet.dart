import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Shown before saving a changed CR number: the number goes back to the
/// Admin for review, so «إنشاء فرصة» is locked until it is approved.
/// Same look as DiscardChangesSheet. Pops true when the user confirms.
class CrChangeConfirmSheet extends StatelessWidget {
  const CrChangeConfirmSheet({super.key});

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
              'تغيير رقم السجل التجاري؟',
              style: AppTextStyles.titleBold,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'سيُرسل الرقم الجديد للمراجعة، ولن تتمكن من نشر فرص جديدة حتى تتم الموافقة عليه. فرصك الحالية لن تتأثر.',
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('تأكيد التغيير'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('متابعة التعديل'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}