import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/honeycomb_app_bar.dart';
import '../../../services/expertise_field_service.dart';

/// Picks the field of expertise. Tapping the chosen chip again clears it.
/// Pops with the field id, or with '' when it was cleared.
class ProviderExpertiseFieldView extends StatefulWidget {
  const ProviderExpertiseFieldView({
    super.key,
    required this.fields,
    required this.selectedId,
  });

  final List<ExpertiseField> fields;
  final String? selectedId;

  @override
  State<ProviderExpertiseFieldView> createState() =>
      _ProviderExpertiseFieldViewState();
}

class _ProviderExpertiseFieldViewState
    extends State<ProviderExpertiseFieldView> {
  String? _selectedId;
  String? _error;

  void _confirm() {
    if (_selectedId == null) {
      setState(() => _error = 'الرجاء اختيار مجال الخبرة');
      return;
    }
    Navigator.pop(context, _selectedId);
  }

  @override
  void initState() {
    super.initState();
    _selectedId = widget.selectedId;
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F9FF),
        appBar: const HoneycombAppBar(title: 'مجال الخبرة'),
        bottomNavigationBar: Container(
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
                onPressed: _confirm,
                child: const Text('تأكيد'),
              ),
            ),
          ),
        ),
        body: widget.fields.isEmpty
            ? Center(
                child: Text('تعذر تحميل المجالات', style: AppTextStyles.body),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Container(
                  width: double.infinity,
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
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: widget.fields.map((field) {
                      final selected = _selectedId == field.id;

                      return ChoiceChip(
                        label: Text(field.nameAr),
                        selected: selected,
                        selectedColor: AppColors.successLight,
                        checkmarkColor: AppColors.success,
                        side: BorderSide(
                          color: selected
                              ? AppColors.success
                              : (_error != null
                                    ? AppColors.error
                                    : AppColors.lightGrey),
                        ),
                        labelStyle: AppTextStyles.body.copyWith(
                          color: selected ? AppColors.successDark : null,
                          fontWeight: selected ? FontWeight.w600 : null,
                        ),
                        onSelected: (isNowSelected) => setState(() {
                          _selectedId = isNowSelected ? field.id : null;
                          _error = null;
                        }),
                      );
                    }).toList(),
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
              ),
      ),
    );
  }
}