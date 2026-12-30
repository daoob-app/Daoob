import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// The show/hide button placed above a password field, next to its label.
/// Same look on every screen: blue eye icon with "إظهار" / "إخفاء".
class PasswordVisibilityToggle extends StatelessWidget {
  const PasswordVisibilityToggle({
    super.key,
    required this.obscured,
    required this.onPressed,
  });

  /// True while the password is hidden.
  final bool obscured;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: onPressed,
      icon: Icon(
        obscured ? Icons.visibility_off : Icons.visibility,
        size: 18,
      ),
      label: Text(
        obscured ? 'إظهار' : 'إخفاء',
        style: AppTextStyles.caption,
      ),
    );
  }
}

/// Blue eye only, used as the suffixIcon of a single password field.
class PasswordVisibilityIcon extends StatelessWidget {
  const PasswordVisibilityIcon({
    super.key,
    required this.obscured,
    required this.onPressed,
  });

  /// True while the password is hidden.
  final bool obscured;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(
        obscured ? Icons.visibility_off : Icons.visibility,
        color: AppColors.primaryBlue,
      ),
      onPressed: onPressed,
    );
  }
}