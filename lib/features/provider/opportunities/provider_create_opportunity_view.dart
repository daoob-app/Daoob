import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import 'provider_create_opportunity_controller.dart';
import '../../../core/widgets/required_field_label.dart';
import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/widgets/app_back_button.dart';
import '../../../core/widgets/tip_box.dart';
import '../models/provider_opportunity_model.dart';

class ProviderCreateOpportunityView extends StatefulWidget {
  const ProviderCreateOpportunityView({super.key, this.initial});

  /// «إعادة نشر الفرصة»: an earlier opportunity whose details fill the
  /// form. Only a new deadline (and the agreement) are needed.
  final ProviderOpportunityModel? initial;

  @override
  State<ProviderCreateOpportunityView> createState() =>
      _ProviderCreateOpportunityViewState();
}

class _ProviderCreateOpportunityViewState
    extends State<ProviderCreateOpportunityView> {
  final ProviderCreateOpportunityController _controller =
      ProviderCreateOpportunityController();

  bool _isSaving = false;
  bool _showValidationErrors = false;
  bool _isLoadingSkills = true;
  String? _skillsLoadError;
  bool _showAllSkills = false;

  // A field's error shows once the user leaves it (or after pressing
  // create), same as the edit-account and registration screens.
  final _titleFocus = FocusNode();
  final _descriptionFocus = FocusNode();
  final _paymentFocus = FocusNode();
  bool _titleTouched = false;
  bool _descriptionTouched = false;
  bool _paymentTouched = false;

    @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) _controller.fillFrom(initial);
    _loadSkills();

    _titleFocus.addListener(() {
      if (!_titleFocus.hasFocus) setState(() => _titleTouched = true);
    });
    _descriptionFocus.addListener(() {
      if (!_descriptionFocus.hasFocus) {
        setState(() => _descriptionTouched = true);
      }
    });
    _paymentFocus.addListener(() {
      if (!_paymentFocus.hasFocus) setState(() => _paymentTouched = true);
    });
  }

  Future<void> _loadSkills() async {
    setState(() {
      _isLoadingSkills = true;
      _skillsLoadError = null;
    });

    try {
      await _controller.loadSkills();
      if (!mounted) return;
      setState(() => _isLoadingSkills = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingSkills = false;
        _skillsLoadError = 'تعذر تحميل المهارات. حاول مرة أخرى.';
      });
    }
  }

  // Per-field validation messages, shown under each field after the user
  // presses the create button. They mirror the rules and Arabic messages in
  // ProviderCreateOpportunityController.validate(), which stays the gate.
  String? get _titleError {
    // Shown straight away while typing, like the background in
    // registration -- not only after pressing create.
    if (_controller.isTitleTooLong) {
      return 'العنوان يجب ألا يتجاوز '
          '${ProviderCreateOpportunityController.maxTitleLength} حرفًا';
    }
       if (!_showValidationErrors && !_titleTouched) return null;
        if (_controller.titleController.text.trim().isEmpty) {
      return 'الرجاء إدخال عنوان الفرصة';
    }
    if (_controller.isTitleTooShort) {
      return ProviderCreateOpportunityController.titleTooShortMessage;
    }
    return null;
  }

  String? get _descriptionError {
    if (_controller.isDescriptionTooLong) {
      return 'الوصف يجب ألا يتجاوز '
          '${ProviderCreateOpportunityController.maxDescriptionLength} حرف';
    }
       if (!_showValidationErrors && !_descriptionTouched) return null;
        if (_controller.descriptionController.text.trim().isEmpty) {
      return 'الرجاء إدخال وصف الفرصة';
    }
    if (_controller.isDescriptionTooShort) {
      return ProviderCreateOpportunityController.descriptionTooShortMessage;
    }
    return null;
  }
  
  String? get _skillsError {
    if (!_showValidationErrors) return null;
    if (_controller.selectedSkills.isEmpty) {
      return 'الرجاء اختيار مهارة واحدة على الأقل';
    }
    return null;
  }

  String? get _paymentError {
    if (!_showValidationErrors && !_paymentTouched) return null;    final paymentText = _controller.paymentController.text.trim();
    final payment = double.tryParse(paymentText);
    if (payment == null || payment <= 0) {
      return 'الرجاء إدخال مبلغ دفع صحيح';
    }
    if (paymentText.length > 6) {
      return 'مبلغ الدفع يجب ألا يتجاوز 6 خانات';
    }
    return null;
  }

  String? get _deadlineError {
    if (!_showValidationErrors) return null;
    if (_controller.deadline == null) {
      return 'الرجاء اختيار الموعد النهائي';
    }
    if (!_controller.deadline!.isAfter(DateTime.now())) {
      return 'يجب أن يكون الموعد النهائي في المستقبل';
    }
    return null;
  }

  @override
  void dispose() {
        _controller.dispose();
    _titleFocus.dispose();
    _descriptionFocus.dispose();
    _paymentFocus.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();

    final firstDate = DateTime(now.year, now.month, now.day + 1);

    final selected = await showDatePicker(
      context: context,
      initialDate: _controller.deadline ?? firstDate,
      firstDate: firstDate,
      lastDate: DateTime(now.year + 5),
    );

    if (selected == null || !mounted) return;

    setState(() {
      _controller.deadline = DateTime(
        selected.year,
        selected.month,
        selected.day,
        23,
        59,
      );
    });
  }

  Future<void> _create() async {
    final error = _controller.validate();

    if (error != null) {
      setState(() => _showValidationErrors = true);

      // Check whether the error actually returned by validate() belongs to
      // one of the form fields (and is therefore shown under that field).
      final isFieldError = <String?>{
        _titleError,
        _descriptionError,
        _skillsError,
        _paymentError,
        _deadlineError,
      }.contains(error);

      // Errors not tied to a form field (e.g. expired login session)
      // are still shown to the user instead of being suppressed.
      if (!isFieldError) {
        _showMessage(error);
      }
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final opportunity = _controller.createOpportunity();

      if (!mounted) {
        return;
      }

      await Navigator.pushNamed(
        context,
        '/provider-publish-opportunity',
        arguments: opportunity,
      );

      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        _showMessage(e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    // The app's own message (no built-in SnackBar).
    AppMessageDialog.error(
      context,
      title: 'تعذر إنشاء الفرصة',
      message: message,
    );
  }

  String _formatDate(DateTime? date) {
    if (date == null) {
      return 'اختر الموعد النهائي';
    }

    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundBlue,

      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const AppBackButton(),
        title: Text(
          widget.initial == null ? 'إنشاء فرصة' : 'إعادة نشر الفرصة',
          style: AppTextStyles.subheadingBold,
        ),
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.initial != null) ...[
              const TipBox(
                'عبّأنا بيانات الفرصة السابقة. اختر موعدًا نهائيًا جديدًا، '
                'وراجع البيانات، ثم وافق على الاتفاقية لنشرها.',
                icon: Icons.replay_rounded,
              ),
              const SizedBox(height: 14),
            ],
            const RequiredFieldLabel('عنوان الفرصة'),
                        const SizedBox(height: 6),

            _textField(
              controller: _controller.titleController,
                            focusNode: _titleFocus,
              hint: 'مثال: كتابة وصف لمنتج جديد',
              hasError: _titleError != null,
              onChanged: (_) {
                setState(() {});
              },
            ),

            _errorText(_titleError),

            _charCounter(
              _controller.titleCharsLeft,
              _controller.isTitleTooLong,
            ),

            const SizedBox(height: 16),

            const RequiredFieldLabel('وصف الفرصة'),
                        const SizedBox(height: 6),

            _textField(
              controller: _controller.descriptionController,
                            focusNode: _descriptionFocus,
              hint: 'اكتب تفاصيل العمل والمتطلبات',
              maxLines: 5,
              hasError: _descriptionError != null,
              onChanged: (_) {
                setState(() {});
              },
            ),

            _errorText(_descriptionError),

            _charCounter(
              _controller.descriptionCharsLeft,
              _controller.isDescriptionTooLong,
            ),

            const SizedBox(height: 18),

            const RequiredFieldLabel('المهارات المطلوبة'),
                        const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _skillsError != null
                      ? AppColors.error
                      : Colors.transparent,
                ),
              ),
              child: _isLoadingSkills
                  ? const Center(child: CircularProgressIndicator())
                  : _skillsLoadError != null
                  ? Column(
                      children: [
                        Text(_skillsLoadError!, style: AppTextStyles.body),
                        TextButton(
                          onPressed: _loadSkills,
                          child: const Text('إعادة المحاولة'),
                        ),
                      ],
                    )
                  : Wrap(
  spacing: 8,
  runSpacing: 8,
  children: (_showAllSkills
          ? _controller.availableSkills
          : _controller.availableSkills.take(6).toList())
      .map((skill) {
    final selected =
        _controller.selectedSkills.contains(skill.id);

    return FilterChip(
            label: Text(skill.nameAr),
      labelStyle: AppTextStyles.body.copyWith(
        color: selected ? AppColors.successDark : null,
        fontWeight: selected ? FontWeight.w600 : null,
      ),
      side: BorderSide(
        color: selected ? AppColors.success : AppColors.lightGrey,
      ),
      selected: selected,
      color: WidgetStateProperty.resolveWith<Color?>(
        (states) {
          return states.contains(WidgetState.selected)
              ? AppColors.successLight
              : AppColors.white;
        },
      ),
      selectedColor: AppColors.successLight,
      checkmarkColor: AppColors.success,
      onSelected: (value) {
        setState(() {
          if (value) {
            _controller.selectedSkills.add(skill.id);
          } else {
            _controller.selectedSkills.remove(skill.id);
          }
        });
      },
    );
  }).toList(),
 ),
),
if(_controller.availableSkills.length > 6)
  Align(
    alignment: Alignment.centerRight,
    child: TextButton(
      onPressed: () {
        setState(() {
          _showAllSkills = !_showAllSkills;
        });
      },
      child: Text(
               _showAllSkills ? 'عرض أقل' : 'عرض المزيد',
      ),
    ),
  ),

            _errorText(_skillsError),

            const SizedBox(height: 18),

            const RequiredFieldLabel('مبلغ الدفع (ريال)'),
                        const SizedBox(height: 6),

            _textField(
              controller: _controller.paymentController,
                            focusNode: _paymentFocus,
              hint: 'مثال: 150',
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(5),
              ],
              hasError: _paymentError != null,
              onChanged: (_) {
                setState(() {});
              },
            ),

            _errorText(_paymentError),

            const SizedBox(height: 18),

            const RequiredFieldLabel('الموعد النهائي'),
                                    const SizedBox(height: 6),


                        // Looks like the text fields above (white, rounded, red border
            // on error), but opens the date picker when tapped.
            InkWell(
              onTap: _pickDeadline,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _deadlineError != null
                        ? AppColors.error
                        : Colors.transparent,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _formatDate(_controller.deadline),
                        style: _controller.deadline == null
                            ? AppTextStyles.caption
                            : AppTextStyles.body,
                      ),
                    ),
                    const Icon(
                      Icons.calendar_today_outlined,
                      color: AppColors.primaryBlue,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),

            _errorText(_deadlineError),
            
 

            const SizedBox(height: 18),

            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlue.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.photo_library_outlined,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'معرض الباحث',
                              style: AppTextStyles.labelBold.copyWith(
                                fontSize: 15,
                              ),
                            ),
                            InkWell(
                              onTap: _showPortfolioInfo,
                              customBorder: const CircleBorder(),
                              child: const Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(
                                  Icons.info_outline_rounded,
                                  size: 18,
                                  color: AppColors.grey,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          _controller.allowPortfolio
                              ? 'مفتوح: يمكن للباحث عرض العمل'
                              : 'مغلق: لن يُعرض العمل',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _controller.allowPortfolio,
                    thumbColor: WidgetStateProperty.all(AppColors.white),
                    trackColor: WidgetStateProperty.resolveWith(
                      (states) => states.contains(WidgetState.selected)
                          ? AppColors.primaryBlue
                          : AppColors.lightGrey,
                    ),
                    trackOutlineColor: WidgetStateProperty.all(
                      Colors.transparent,
                    ),
                    onChanged: (value) {
                      setState(() => _controller.allowPortfolio = value);
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            ElevatedButton(
              onPressed: _isSaving ? null : _create,
              child: _isSaving
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      'إنشاء ومراجعة اتفاقية الخدمة',
                      style: AppTextStyles.button,
                    ),
            ),
          ],
        ),
      ),
    );
  }

    Widget _textField({
    required TextEditingController controller,
    required String hint,
    required ValueChanged<String> onChanged,
    FocusNode? focusNode,
    int maxLines = 1,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    bool hasError = false,
  }) {
    final errorBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.error),
    );

    return TextField(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      maxLines: maxLines,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      style: AppTextStyles.body,

      decoration: InputDecoration(
        hintText: hint,

        filled: true,
        fillColor: AppColors.white,

        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),

        // Red border only while the field is invalid; otherwise null so the
        // existing styling is unchanged.
        enabledBorder: hasError ? errorBorder : null,
        focusedBorder: hasError ? errorBorder : null,
      ),
    );
  }
  void _showPortfolioInfo() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('معرض الباحث', style: AppTextStyles.titleBold),
              const SizedBox(height: 12),
              Text(
                '-إن فعّلته، يحق للباحث عرض العمل المنجز ضمن أعماله بعد اعتماده.',
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.grey),
              ),
              const SizedBox(height: 8),
              Text(
                '-لا يُعرض إلا صور مصغّرة محمية بعلامة «دؤوب · معاينة».',
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.grey),
              ),
              const SizedBox(height: 8),
              Text(
                '-هويتك والمبلغ وروابط التسليم تبقى مخفية تمامًا.',
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.grey),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('حسنًا'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  Widget _errorText(String? error) {
    if (error == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        error,
        style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
      ),
    );
  }

  /// Characters left, under the field -- same as the background counter
  /// in registration step 2. Turns red once the limit is passed.
  Widget _charCounter(int charsLeft, bool tooLong) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Text(
          '$charsLeft',
          style: AppTextStyles.caption.copyWith(
            color: tooLong ? AppColors.error : AppColors.grey,
          ),
        ),
      ),
    );
  }
}
