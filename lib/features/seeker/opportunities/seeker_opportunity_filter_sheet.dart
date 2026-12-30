import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../services/skill_service.dart';
import 'seeker_opportunity_filter.dart';

/// يفتح شيت التصفية. يرجّع الفلتر الجديد، أو null إذا انغلق بدون تطبيق.
Future<OpportunityFilter?> showOpportunityFilterSheet(
  BuildContext context,
  OpportunityFilter current,
) {
  return showModalBottomSheet<OpportunityFilter>(
    context: context,
    isScrollControlled: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.of(context).size.height * 0.6,
    ),
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _OpportunityFilterSheet(initial: current),
  );
}

class _OpportunityFilterSheet extends StatefulWidget {
  const _OpportunityFilterSheet({required this.initial});

  final OpportunityFilter initial;

  @override
  State<_OpportunityFilterSheet> createState() =>
      _OpportunityFilterSheetState();
}

class _OpportunityFilterSheetState extends State<_OpportunityFilterSheet> {
  late final TextEditingController _min = TextEditingController(
    text: _format(widget.initial.minAmount),
  );
  late final TextEditingController _max = TextEditingController(
    text: _format(widget.initial.maxAmount),
  );
  String? _error;
  late DateTime? _from = widget.initial.deadlineFrom;
  late DateTime? _to = widget.initial.deadlineTo;
  String? _dateError;
  late final Set<String> _skills = {...widget.initial.skillIds};
  late final Future<List<SeekerSkill>> _skillsFuture = SkillService()
      .getActiveSkills();

  /// عدد المهارات اللي تظهر قبل «عرض المزيد».
  static const int _collapsedCount = 6;
  bool _showAll = false;
  bool _expandChecked = false;

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  String _format(double? value) =>
      value == null ? '' : value.toStringAsFixed(0);

  /// يقبل الأرقام العربية والإنجليزية.
  double? _parse(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    final latin = trimmed.split('').map((c) {
      final i = arabic.indexOf(c);
      return i == -1 ? c : '$i';
    }).join();
    return double.tryParse(latin);
  }

  void _apply() {
    final min = _parse(_min.text);
    final max = _parse(_max.text);

    if (min != null && max != null && min > max) {
      setState(() => _error = 'الحد الأدنى يجب ألا يتجاوز الحد الأعلى');
      return;
    }

    if (_from != null && _to != null && _from!.isAfter(_to!)) {
      setState(() => _dateError = 'تاريخ البداية يجب ألا يتجاوز تاريخ النهاية');
      return;
    }

    Navigator.pop(
      context,
      OpportunityFilter(
        minAmount: min,
        maxAmount: max,
        deadlineFrom: _from,
        deadlineTo: _to,
        skillIds: _skills,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 45,
                        height: 5,
                        decoration: BoxDecoration(
                          color: AppColors.lightGrey,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text('تصفية الفرص', style: AppTextStyles.titleBold),
                    const SizedBox(height: 20),

                    // ---- ستوري 22: نطاق المبلغ ----
                    Text(
                      'نطاق مبلغ الدفع',
                      style: AppTextStyles.subheadingBold,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: _amountField(_min, 'من')),
                        const SizedBox(width: 12),
                        Expanded(child: _amountField(_max, 'إلى')),
                      ],
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                    ],
                    // ---- ستوري 23: الموعد النهائي ----
                    const SizedBox(height: 20),
                    Text('الموعد النهائي', style: AppTextStyles.subheadingBold),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _dateField(
                            'من تاريخ',
                            _from,
                            (d) => _from = d,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _dateField('إلى تاريخ', _to, (d) => _to = d),
                        ),
                      ],
                    ),
                    if (_dateError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _dateError!,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                    ],
                    // ---- ستوري 21: المهارات المطلوبة ----
                    const SizedBox(height: 20),
                    Text(
                      'المهارات المطلوبة',
                      style: AppTextStyles.subheadingBold,
                    ),
                    const SizedBox(height: 10),
                    FutureBuilder<List<SeekerSkill>>(
                      future: _skillsFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        final skills = snapshot.data ?? const <SeekerSkill>[];
                        if (snapshot.hasError || skills.isEmpty) {
                          return Text(
                            'تعذر تحميل المهارات',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.grey,
                            ),
                          );
                        }

                        // أول مرة: لو فيه مهارة مختارة مخفية، افتح القائمة كاملة.
                        if (!_expandChecked) {
                          _expandChecked = true;
                          final hiddenSelected = skills.asMap().entries.any(
                            (e) =>
                                e.key >= _collapsedCount &&
                                _skills.contains(e.value.id),
                          );
                          if (hiddenSelected) _showAll = true;
                        }

                        final visible = _showAll
                            ? skills
                            : skills.take(_collapsedCount).toList();

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: visible.map((skill) {
                                final selected = _skills.contains(skill.id);
                                return FilterChip(
                                  label: Text(skill.nameAr),
                                  selected: selected,
                                  selectedColor: AppColors.successLight,
                                  checkmarkColor: AppColors.success,
                                  backgroundColor: AppColors.white,
                                  side: BorderSide(
                                    color: selected
                                        ? AppColors.success
                                        : AppColors.lightGrey,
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
                                    if (!_skills.remove(skill.id)) {
                                      _skills.add(skill.id);
                                    }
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
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _apply,
                      child: const Text('تطبيق'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () =>
                          Navigator.pop(context, OpportunityFilter.none),
                      child: const Text('مسح التصفية'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate(
    DateTime? current,
    void Function(DateTime?) assign,
  ) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: current != null && !current.isBefore(today)
          ? current
          : today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365 * 2)),
    );
    if (picked == null) return;
    setState(() {
      assign(DateTime(picked.year, picked.month, picked.day));
      _dateError = null;
    });
  }

  Widget _dateField(
    String label,
    DateTime? value,
    void Function(DateTime?) assign,
  ) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _pickDate(value, assign),
      child: InputDecorator(
        isEmpty: value == null,
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: value == null
              ? const Icon(Icons.event_outlined)
              : IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => setState(() => assign(null)),
                ),
        ),
        child: Text(
          value == null ? '' : '${value.day}/${value.month}/${value.year}',
          style: AppTextStyles.bodySmall,
        ),
      ),
    );
  }

  Widget _amountField(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩]')),
        LengthLimitingTextInputFormatter(5),
      ],
      onChanged: (_) {
        if (_error != null) setState(() => _error = null);
      },
      decoration: InputDecoration(labelText: label, suffixText: 'ريال'),
    );
  }
}
