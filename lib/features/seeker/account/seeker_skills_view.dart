import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/validators/field_validators.dart';
import '../../../core/widgets/count_text.dart';
import '../../../core/widgets/honeycomb_app_bar.dart';
import '../../../services/skill_service.dart';

/// Seeker edit -- the skills on their own page (same idea as the
/// Provider's «مجال الخبرة» page). Pops with the chosen skill ids once
/// at least one is chosen; going back changes nothing.
class SeekerSkillsView extends StatefulWidget {
  const SeekerSkillsView({
    super.key,
    required this.skills,
    required this.selectedIds,
  });

  final List<SeekerSkill> skills;
  final Set<String> selectedIds;

  @override
  State<SeekerSkillsView> createState() => _SeekerSkillsViewState();
}

class _SeekerSkillsViewState extends State<SeekerSkillsView> {
  /// How many skills show before «عرض المزيد».
  static const int _collapsedCount = 6;

  late final Set<String> _selected = {...widget.selectedIds};
  late bool _showAll = widget.skills.asMap().entries.any(
    // Opens the full list if a chosen skill would be hidden.
    (e) => e.key >= _collapsedCount && _selected.contains(e.value.id),
  );
  String? _error;

  void _confirm() {
    final error = FieldValidators.validateSkills(_selected);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, _selected);
  }

  @override
  Widget build(BuildContext context) {
    final skills = widget.skills;
    final visible = _showAll
        ? skills
        : skills.take(_collapsedCount).toList();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F9FF),
        appBar: const HoneycombAppBar(title: 'المهارات'),
        bottomNavigationBar: _ConfirmBar(onPressed: _confirm),
        body: skills.isEmpty
            ? Center(
                child: Text('تعذر تحميل المهارات', style: AppTextStyles.body),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'اختر واحدة أو أكثر',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.grey,
                              ),
                            ),
                          ),
                          // «3 مختارة» -- green once something is chosen.
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _selected.isEmpty
                                  ? AppColors.lightGrey
                                  : AppColors.successLight,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${CountText.digits(_selected.length)} مختارة',
                              style: AppTextStyles.captionBold.copyWith(
                                color: _selected.isEmpty
                                    ? AppColors.grey
                                    : AppColors.successDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x12000000),
                            blurRadius: 10,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Same green chips as the Provider's field page.
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: visible.map((skill) {
                              final selected = _selected.contains(skill.id);
                              return FilterChip(
                                label: Text(skill.nameAr),
                                selected: selected,
                                selectedColor: AppColors.successLight,
                                checkmarkColor: AppColors.success,
                                backgroundColor: AppColors.white,
                                side: BorderSide(
                                  color: selected
                                      ? AppColors.success
                                      : (_error != null
                                            ? AppColors.error
                                            : AppColors.lightGrey),
                                ),
                                labelStyle: AppTextStyles.body.copyWith(
                                  color: selected
                                      ? AppColors.successDark
                                      : null,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : null,
                                ),
                                onSelected: (_) => setState(() {
                                  if (!_selected.remove(skill.id)) {
                                    _selected.add(skill.id);
                                  }
                                  _error = null;
                                }),
                              );
                            }).toList(),
                          ),
                          if (skills.length > _collapsedCount)
                            Center(
                              child: TextButton.icon(
                                onPressed: () =>
                                    setState(() => _showAll = !_showAll),
                                iconAlignment: IconAlignment.end,
                                icon: Icon(
                                  _showAll
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.keyboard_arrow_down_rounded,
                                ),
                                label: Text(
                                  _showAll ? 'عرض أقل' : 'عرض المزيد',
                                ),
                              ),
                            ),
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Text(
                                _error!,
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.error,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

/// The «تأكيد» button in a white bar at the bottom -- same as the
/// Provider's field and background pages.
class _ConfirmBar extends StatelessWidget {
  const _ConfirmBar({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: const BoxDecoration(
        color: AppColors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: onPressed,
            child: const Text('تأكيد'),
          ),
        ),
      ),
    );
  }
}
