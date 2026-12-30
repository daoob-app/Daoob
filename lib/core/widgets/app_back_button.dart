import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// سهم الرجوع الموحد: دائرة بيضاء وسهم بني، زي شاشة «مراجعة طلب التحقق».
/// يُستخدم في leading لأي AppBar.
class AppBackButton extends StatelessWidget {
  const AppBackButton({super.key, this.onPressed});

  /// لو ما انحط شي يرجع للشاشة السابقة بدون نتيجة.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.white,
          shape: BoxShape.circle,
        ),
        child: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios,
            color: AppColors.textBrown,
            size: 18,
          ),
          onPressed: onPressed ?? () => Navigator.maybePop(context),
        ),
      ),
    );
  }
}