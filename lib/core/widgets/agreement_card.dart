import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// The agreement box shown before signing up, applying to an opportunity
/// and publishing one. Same look and rule everywhere: a white card with a
/// title and a short line, and an "I agree" checkbox that stays locked
/// (grey) until the agreement itself has been opened.
///
/// The page keeps the [agreed] and [opened] values; [onOpen] should open
/// the agreement page and mark it as opened when the user comes back.
class AgreementCard extends StatelessWidget {
  const AgreementCard({
    super.key,
    required this.title,
    this.description,
    required this.linkText,
    required this.agreed,
    required this.opened,
    required this.onOpen,
    required this.onChanged,
    this.enabled = true,
  });

  final String title;

  /// Short line under the title; leave it out to show none.
  final String? description;
  /// The agreement's name, shown as the blue link after "أوافق على ".
  final String linkText;

  final bool agreed;
  final bool opened;
  final VoidCallback onOpen;
  final ValueChanged<bool> onChanged;

  /// False while the page is busy (e.g. submitting), to lock everything.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.subheadingBold),
          const SizedBox(height: 8),
            if (description != null) ...[
            const SizedBox(height: 8),
            Text(description!, style: AppTextStyles.bodySmall),
          ],
          Row(
            children: [
              Checkbox(
                value: agreed,
                activeColor: AppColors.primaryBlue,
                // Locked until the agreement has been opened.
                onChanged: !opened || !enabled
                    ? null
                    : (value) => onChanged(value ?? false),
              ),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: AppTextStyles.bodySmall,
                    children: [
                      const TextSpan(text: 'أوافق على '),
                      WidgetSpan(
                        alignment: PlaceholderAlignment.baseline,
                        baseline: TextBaseline.alphabetic,
                        child: GestureDetector(
                          onTap: enabled ? onOpen : null,
                          child: Text(
                            linkText,
                            style: AppTextStyles.link.copyWith(
                              color: AppColors.primaryBlue,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (!opened)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(
                'الرجاء فتح الاتفاقية أولًا لتتمكن من الموافقة.',
                style: AppTextStyles.caption,
              ),
            ),
        ],
      ),
    );
  }
}