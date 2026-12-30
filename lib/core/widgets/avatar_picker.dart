import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Shared avatar-picker bottom sheet. Shows a grid of image options and
/// returns the tapped asset path via Navigator.pop -- reusable for both
/// Seeker and Provider by passing in a different [avatarPaths] list.
///
/// Usage:
///   final selected = await showModalBottomSheet String(
///     context: context,
///     builder: (_) => AvatarPicker(avatarPaths: [...]),
///   );
///   if (selected != null) { ... save it ... }
class AvatarPicker extends StatelessWidget {
  const AvatarPicker({super.key, required this.avatarPaths});

  final List<String> avatarPaths;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('اختر صورة حسابك', style: AppTextStyles.subheadingBold),
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: avatarPaths.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
              ),
              itemBuilder: (context, index) {
                final path = avatarPaths[index];
                return InkWell(
                  borderRadius: BorderRadius.circular(50),
                  onTap: () => Navigator.of(context).pop(path),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.backgroundBlue,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.primaryBlue.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Image.asset(path, fit: BoxFit.contain),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
