import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../models/seeker_registration_model.dart';
import '../../../core/widgets/registration_header.dart';
import 'seeker_registration_step2_controller.dart';
import 'seeker_registration_step3_view.dart';
import '../../../core/widgets/agreement_card.dart';
import '../../../core/widgets/user_agreement_view.dart';
import '../../../core/widgets/tip_box.dart';
import '../../../core/widgets/required_field_label.dart';

/// Seeker Registration -- Step 2: Skills, Availability, and Agreement.
class SeekerRegistrationStep2View extends StatefulWidget {
  const SeekerRegistrationStep2View({super.key, required this.data});

  final SeekerRegistrationModel data;

  @override
  State<SeekerRegistrationStep2View> createState() =>
      _SeekerRegistrationStep2ViewState();
}

class _SeekerRegistrationStep2ViewState
    extends State<SeekerRegistrationStep2View> {
  final _controller = SeekerRegistrationStep2Controller();
  bool _isLoadingSkills = true;
  String? _skillsError;
  bool _showAllSkills = false;
  bool _showValidationErrors = false;
  bool _agreementOpened = false;
  String? _hoursError;
  final _hoursController = TextEditingController();
  final _hoursFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _loadSkills();
    _hoursController.text = '${_controller.weeklyHours}';
    _hoursFocus.addListener(() {
      if (!_hoursFocus.hasFocus) _commitHours();
    });
  }


Future<void> _loadSkills() async {
  setState(() {
    _isLoadingSkills = true;
    _skillsError = null;
  });

  try {
    await _controller.loadSkills();

    if (!mounted) return;

    setState(() {
      _isLoadingSkills = false;
    });
  } catch (e) {
    if (!mounted) return;

    setState(() {
      _isLoadingSkills = false;
      _skillsError = 'تعذر تحميل المهارات. حاول مرة أخرى.';
    });
  }
}


  @override
  void dispose() {
    _hoursController.dispose();
    _hoursFocus.dispose();
    super.dispose();
  }

  void _setHours(int value) {
    final max = SeekerRegistrationStep2Controller.maxWeeklyHours;
    final clamped = value.clamp(1, max).toInt();
    setState(() {
      _controller.weeklyHours = clamped;
      _hoursController.text = '$clamped';
      _hoursError = null;
    });
  }

  void _commitHours() {
    if (!mounted) return;
    final n = int.tryParse(_hoursController.text);
    final max = SeekerRegistrationStep2Controller.maxWeeklyHours;
    setState(() {
      if (n == null) {
        _hoursError = 'أدخل عدد الساعات';
      } else if (n < 1) {
        _hoursError = 'الحد الأدنى ساعة واحدة';
      } else if (n > max) {
        _hoursError = 'الحد الأقصى $max ساعة';
      } else {
        _hoursError = null;
        _controller.weeklyHours = n;
      }
    });
  }

  // NOTE: these hour ranges are placeholders -- adjust to whatever your
  // team actually decides "morning / afternoon / evening" mean for Daoob.
  // Hours in Western digits (0-9), wrapped in a left-to-right isolate
  // (\u2066 ... \u2069) so "8:00 - 12:00" keeps its order inside the
  // Arabic chip label. Display only -- the stored value is the period
  // name (صباحًا / بعد الظهر / مساءً), which is unchanged.
  static const Map<String, String> timePeriodHours = {
    'صباحًا': '\u20668:00 - 12:00\u2069',
    'بعد الظهر': '\u206612:00 - 5:00\u2069',
    'مساءً': '\u20665:00 - 9:00\u2069',
  };

  void _onContinue() {
    _commitHours();
    final error = _controller.validateSelections();

    if (error != null || _hoursError != null) {
      setState(() => _showValidationErrors = true);
      return;
    }

    _controller.collectInto(widget.data);

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SeekerRegistrationStep3View(data: widget.data),
      ),
    );
  }
  Future<void> _openAgreement() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const UserAgreementView()),
    );
    if (!mounted) return;
    setState(() => _agreementOpened = true);
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RegistrationHeader.sheetColor,
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RegistrationHeader(
                title: 'المهارات والتوفر',
                beeAsset: RegistrationHeader.seekerBee,
                stepText: '2 من 3 — المهارات والتوفر',
                currentStep: 2,
                onBack: () => Navigator.pop(context),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),

              Text(
                '* تعني أن الحقل مطلوب',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.error,
                ),
              ),
              const SizedBox(height: 16),

              // ---- Skills ----
              const RequiredFieldLabel('المهارات'),
              const SizedBox(height: 2),
              Text('اختر واحدة أو أكثر', style: AppTextStyles.caption),
              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color:
                        _showValidationErrors &&
                            _controller.selectedSkills.isEmpty
                        ? AppColors.error
                        : Colors.transparent,
                  ),
                ),
                
child: _isLoadingSkills
    ? const Center(
        child: CircularProgressIndicator(),
      )
    : _skillsError != null
        ? Column(
            children: [
              Text(
                _skillsError!,
                style: AppTextStyles.body,
              ),
              TextButton(
                onPressed: _loadSkills,
                child: const Text('إعادة المحاولة'),
              ),
            ],
          )
                  
          : _controller.availableSkills.isEmpty
          ? const Center(
              child: Text('لا توجد مهارات متاحة حاليًا'),
            )
          : Column(
           crossAxisAlignment: CrossAxisAlignment.start,
           children: [
            Wrap(
               spacing: 8,
               runSpacing: 8,
              children: (_showAllSkills
              ? _controller.availableSkills
              : _controller.availableSkills.take(6).toList())
              .map((skill) {
              final isSelected =
                  _controller.selectedSkills.contains(skill.id);

              return FilterChip(
                label: Text(skill.nameAr),
                selected: isSelected,
                color: WidgetStateProperty.resolveWith<Color?>((states) {
                return states.contains(WidgetState.selected)
                ? AppColors.successLight
                : AppColors.white;
                }),
                selectedColor: AppColors.successLight,
                checkmarkColor: AppColors.success,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                side: BorderSide(
                  color: isSelected
                      ? AppColors.success
                      : AppColors.lightGrey,
                ),
                labelStyle: AppTextStyles.body.copyWith(
                  color: isSelected
                      ? AppColors.successDark
                      : null,
                  fontWeight: isSelected
                      ? FontWeight.w600
                      : null,
                ),
                onSelected: (_) {
                  // Only this field's error goes away (it checks its own
                  // value); the other fields keep theirs until filled.
                  setState(() {
                    _controller.toggleSkill(skill.id);
                  });
                },
              );
            }).toList(),
          ),
          if (_controller.availableSkills.length > 6)
        Center(
          child: TextButton(
            onPressed: () {
              setState(() {
                _showAllSkills = !_showAllSkills;
              });
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_showAllSkills ? 'عرض أقل' : 'عرض المزيد'),
                const SizedBox(width: 4),
                Icon(
                  _showAllSkills ? Icons.expand_less : Icons.expand_more,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
    ],
  ),

              ),

              if (_showValidationErrors &&
                  _controller.selectedSkills.isEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'الرجاء اختيار مهارة واحدة على الأقل',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.error,
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // ---- Availability ----
              const RequiredFieldLabel('الأيام المتاحة'),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color:
                        _showValidationErrors &&
                            _controller.selectedDays.isEmpty
                        ? AppColors.error
                        : Colors.transparent,
                  ),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: SeekerRegistrationStep2Controller.weekDays.map((
                    day,
                  ) {
                    final isSelected = _controller.selectedDays.contains(day);

                    return ChoiceChip(
                      label: Text(day),
                      selected: isSelected,
                      color: WidgetStateProperty.resolveWith<Color?>((states) {
                      return states.contains(WidgetState.selected)
                      ? AppColors.successLight
                      : AppColors.white;
                      }),
                      selectedColor: AppColors.successLight,
                      checkmarkColor: AppColors.success,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      side: BorderSide(
                        color: isSelected
                            ? AppColors.success
                            : AppColors.lightGrey,
                      ),
                      labelStyle: AppTextStyles.body.copyWith(
                        color: isSelected ? AppColors.successDark : null,
                        fontWeight: isSelected ? FontWeight.w600 : null,
                      ),
                      onSelected: (_) => setState(() {
                        _controller.toggleDay(day);
                      }),
                    );
                  }).toList(),
                ),
              ),

              if (_showValidationErrors &&
                  _controller.selectedDays.isEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'الرجاء اختيار يوم واحد على الأقل',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.error,
                  ),
                ),
              ],

              const SizedBox(height: 20),

              const RequiredFieldLabel('الفترة المفضلة'),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color:
                        _showValidationErrors &&
                            _controller.selectedTimePeriod == null
                        ? AppColors.error
                        : Colors.transparent,
                  ),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: SeekerRegistrationStep2Controller.timePeriods.map((
                    period,
                  ) {
                    final isSelected = _controller.selectedTimePeriod == period;
                    final hours = timePeriodHours[period] ?? '';

                    return ChoiceChip(
                      label: Text('$period ($hours)'),
                      selected: isSelected,
                      color: WidgetStateProperty.resolveWith<Color?>((states) {
                      return states.contains(WidgetState.selected)
                      ? AppColors.successLight
                      : AppColors.white;
                      }),
                      selectedColor: AppColors.successLight,
                      checkmarkColor: AppColors.success,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      side: BorderSide(
                        color: isSelected
                            ? AppColors.success
                            : AppColors.lightGrey,
                      ),
                      labelStyle: AppTextStyles.body.copyWith(
                        color: isSelected ? AppColors.successDark : null,
                        fontWeight: isSelected ? FontWeight.w600 : null,
                      ),
                      // Tapping the selected chip clears it, the way
                      // tapping a selected day removes that day.
                      onSelected: (isNowSelected) => setState(() {
                        _controller.selectedTimePeriod = isNowSelected
                            ? period
                            : null;
                      }),
                    );
                  }).toList(),
                ),
              ),

              if (_showValidationErrors &&
                  _controller.selectedTimePeriod == null) ...[
                const SizedBox(height: 6),
                Text(
                  'الرجاء اختيار الفترة المفضلة',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.error,
                  ),
                ),
              ],

              const SizedBox(height: 20),

                      const RequiredFieldLabel('عدد الساعات المتاحة أسبوعيًا'),
              const SizedBox(height: 8),

              // Wrapped in a white box so the stepper stands out clearly
              // against the light blue background.
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: _controller.weeklyHours > 1
                          ? () => _setHours(_controller.weeklyHours - 1)
                          : null,
                    ),
                    SizedBox(
                      width: 56,
                      child: TextField(
                        controller: _hoursController,
                        focusNode: _hoursFocus,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          _ArabicDigitsFormatter(),
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(2),
                        ],
                        textAlign: TextAlign.center,
                        style: AppTextStyles.subheading,
                        decoration: InputDecoration(
                          isDense: true,
                          filled: false,
                          contentPadding: const EdgeInsets.only(bottom: 4),
                          enabledBorder: UnderlineInputBorder(
                            borderSide: BorderSide(
                              color: _hoursError != null
                                  ? AppColors.error
                                  : AppColors.lightGrey,
                              width: 1.5,
                            ),
                          ),
                          focusedBorder: UnderlineInputBorder(
                            borderSide: BorderSide(
                              color: _hoursError != null
                                  ? AppColors.error
                                  : AppColors.success,
                              width: 2,
                            ),
                          ),
                        ),
                        onChanged: (_) => _commitHours(),
                        onSubmitted: (_) => _commitHours(),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed:
                          _controller.weeklyHours <
                              SeekerRegistrationStep2Controller.maxWeeklyHours
                          ? () => _setHours(_controller.weeklyHours + 1)
                          : null,
                    ),
                    const SizedBox(width: 8),
                    Text('ساعة', style: AppTextStyles.body),
                  ],
                ),
              ),

                            if (_hoursError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6, right: 4),
                  child: Text(
                    _hoursError!,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                )
              else
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: TipBox(
                    'اضغط على الرقم للكتابة • الحد الأقصى 40 ساعة',
                    icon: Icons.touch_app_outlined,
                  ),
                ),

              const SizedBox(height: 16),

                            AgreementCard(
                title: 'اتفاقية الاستخدام',
                description:
                    'يرجى قراءة اتفاقية استخدام دؤوب قبل إنشاء الحساب.',
                linkText: 'اتفاقية استخدام دؤوب',
                agreed: _controller.agreedToTerms,
                opened: _agreementOpened,
                onOpen: _openAgreement,
                onChanged: (value) => setState(() {
                  _controller.agreedToTerms = value;
                }),
              ),
              if (_showValidationErrors && !_controller.agreedToTerms) ...[
                const SizedBox(height: 6),
                Text(
                  'يجب الموافقة على اتفاقية الاستخدام للمتابعة',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.error,
                  ),
                ),
              ],
              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                onPressed: _isLoadingSkills || _skillsError != null 
                || _controller.availableSkills.isEmpty
                ? null
                : _onContinue,
                child: const Text('التالي: التحقق من رقم الجوال'),
                ),
              ),
              const SizedBox(height: 24),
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

class _ArabicDigitsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    var text = newValue.text;
    for (var i = 0; i < 10; i++) {
      text = text.replaceAll(arabic[i], '$i');
    }
    return newValue.copyWith(text: text);
  }
}