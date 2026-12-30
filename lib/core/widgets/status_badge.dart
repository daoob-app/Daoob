import 'package:flutter/material.dart';

import '../theme/app_text_styles.dart';

/// Small rounded pill showing a status or category -- e.g. "نشط",
/// "قيد المراجعة", "مقدم خدمة". Same look as the verification badge on
/// ProviderAccountView: a light tint of [color] behind bold text in
/// [color]. Pass [backgroundColor] to override the tint (e.g. the
/// honey role chip).
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.backgroundColor,
  });

  final String label;
  final Color color;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor ?? color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: AppTextStyles.captionBold.copyWith(color: color),
      ),
    );
  }
}
