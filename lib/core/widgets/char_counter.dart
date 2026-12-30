import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Characters left under a text field, like the background counter in
/// registration: grey while within [max], red once the text is longer.
///
/// Listens to [controller] itself, so the screen doesn't need an
/// onChanged/setState just to keep the number up to date.
///
/// Usage (right under the TextFormField):
///   CharCounter(
///     controller: _firstNameController,
///     max: FieldValidators.maxNameLength,
///   ),
class CharCounter extends StatelessWidget {
  const CharCounter({super.key, required this.controller, required this.max});

  final TextEditingController controller;
  final int max;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final left = max - value.text.trim().length;
        return Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              '$left',
              style: AppTextStyles.caption.copyWith(
                color: left < 0 ? AppColors.error : AppColors.grey,
              ),
            ),
          ),
        );
      },
    );
  }
}
