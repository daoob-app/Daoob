import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// One tab of [SegmentedTabs].
class SegmentedTab<T> {
  const SegmentedTab({required this.value, required this.label});

  final T value;
  final String label;
}

class SegmentedTabs<T> extends StatelessWidget {
  const SegmentedTabs({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onChanged,
  });

  final List<SegmentedTab<T>> tabs;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(children: [for (final tab in tabs) _buildTab(tab)]),
    );
  }

  Widget _buildTab(SegmentedTab<T> tab) {
    final isSelected = tab.value == selected;

    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => onChanged(tab.value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primaryBlue : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          // Shrinks a long label (e.g. "قيد المراجعة (١)") to fit its
          // tab instead of cutting it off.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              tab.label,
              style: isSelected
                  ? AppTextStyles.labelBold.copyWith(color: AppColors.white)
                  : AppTextStyles.label.copyWith(color: AppColors.grey),
              maxLines: 1,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
