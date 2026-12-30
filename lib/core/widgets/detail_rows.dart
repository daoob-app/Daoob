import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Label/value rows separated by thin grey dividers -- for use inside a
/// (white) HoneySectionCard.
///
/// Usage:
///   DetailRows([
///     DetailRow(
///       icon: Icons.mail_outline_rounded,
///       label: 'البريد الإلكتروني',
///       value: DetailValueText(email, isLtr: true),
///     ),
///     ...
///   ])
class DetailRows extends StatelessWidget {
  const DetailRows(this.rows, {super.key});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Divider(
                height: 1,
                thickness: 1,
                color: AppColors.lightGrey,
              ),
            ),
          rows[i],
        ],
      ],
    );
  }
}

/// One detail row: a small icon tile, then the [label] in grey with the
/// [value] under it.
class DetailRow extends StatelessWidget {
  const DetailRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            // Light-blue tile: the cards are white now.
            color: AppColors.backgroundBlue,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 18, color: AppColors.primaryBlue),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppTextStyles.captionSemiBold),
              const SizedBox(height: 2),
              value,
            ],
          ),
        ),
      ],
    );
  }
}

/// A plain text value for a [DetailRow]. Shows "غير متوفر" when empty.
/// Use [isLtr] for emails and phone numbers so characters like "@" and
/// "+" are not reordered inside the Arabic layout.
class DetailValueText extends StatelessWidget {
  const DetailValueText(this.value, {super.key, this.isLtr = false});

  final String value;
  final bool isLtr;

  @override
  Widget build(BuildContext context) {
    return Text(
      value.isEmpty ? 'غير متوفر' : value,
      style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w500),
      textAlign: isLtr ? TextAlign.end : TextAlign.start,
      textDirection: isLtr ? TextDirection.ltr : null,
    );
  }
}
