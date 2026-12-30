import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../services/cr_index_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/validators/field_validators.dart';
import '../../../core/validators/commercial_registration_validator.dart';
import '../../../core/widgets/cr_number_validation_indicator.dart';
import '../../../core/widgets/registration_header.dart';
import '../models/provider_registration_model.dart';
import 'provider_registration_step2_controller.dart';
import 'provider_registration_step3_view.dart';
import '../../../core/widgets/agreement_card.dart';
import '../../../core/widgets/user_agreement_view.dart';
import '../../../core/widgets/tip_box.dart';
import '../../../core/widgets/required_field_label.dart';


/// Provider Registration -- Step 2: Identity type, expertise, and
/// verification. Every identity type continues to Step 3 for phone OTP;
/// Company/Expert carry their verification document with them, and the
/// account is created only after the OTP is confirmed.
class ProviderRegistrationStep2View extends StatefulWidget {
  const ProviderRegistrationStep2View({super.key, required this.data});

  final ProviderRegistrationModel data;

  @override
  State<ProviderRegistrationStep2View> createState() =>
      _ProviderRegistrationStep2ViewState();
}

class _ProviderRegistrationStep2ViewState
    extends State<ProviderRegistrationStep2View> {
  final _controller = ProviderRegistrationStep2Controller();
  String? _errorMessage;
  bool _showValidationErrors = false;
    bool _agreementOpened = false;
  String? _experienceError;
  final _experienceController = TextEditingController();
  final _experienceFocus = FocusNode();
  final _companyNameFocus = FocusNode();
  final _backgroundFocus = FocusNode();
  final _crFocus = FocusNode();
  bool _companyNameTouched = false;
  bool _crTouched = false;
  Timer? _crDebounce;
  int _crCheckGeneration = 0;
  bool _crChecking = false;
  bool _crTaken = false;
  String? _crAvailabilityError;
  String? _lastCheckedCr;

  void _onCrChanged(String _) {
    _crDebounce?.cancel();
    ++_crCheckGeneration;
    setState(() {
      _crTaken = false;
      _crChecking = false;
      _crAvailabilityError = null;
      _lastCheckedCr = null;
    });
    final number = _controller.crNumber;
    if (!CommercialRegistrationValidator.isValid(number)) return;
    _crDebounce = Timer(const Duration(milliseconds: 350), () {
      _checkCrAvailability(number);
    });
  }

  Future<bool> _checkCrAvailability(String number) async {
    final generation = ++_crCheckGeneration;
    setState(() {
      _crChecking = true;
      _crTaken = false;
      _crAvailabilityError = null;
    });
    try {
      final taken = await CrIndexService().isTaken(number);
      if (!mounted || generation != _crCheckGeneration ||
          _controller.identityType != 'company' ||
          _controller.crNumber != number) {
        return false;
      }
      setState(() {
        _crChecking = false;
        _crTaken = taken;
        _lastCheckedCr = number;
      });
      return !taken;
    } catch (_) {
      if (!mounted || generation != _crCheckGeneration ||
    _controller.crNumber != number) {
  return false;
}
      setState(() {
        _crChecking = false;
        _crAvailabilityError = 'تعذّر التحقق من رقم السجل التجاري. يُرجى التحقق من الاتصال بالإنترنت والمحاولة مجددًا.';
      });
      return false;
    }
  }

  bool _backgroundTouched = false;
  bool _showAllExpertiseFields = false;
  bool _isLoadingExpertiseFields = false;
  Future<void> _loadExpertiseFields() async {
    setState(() {
      _isLoadingExpertiseFields = true;
    });

    await _controller.loadExpertiseFields();

    if (!mounted) return;

    setState(() {
      _isLoadingExpertiseFields = false;
    });
  }

  @override
  void initState() {
    super.initState();
    _loadExpertiseFields();
    _experienceController.text = '${_controller.experienceYears}';
    _experienceFocus.addListener(() {
      if (!_experienceFocus.hasFocus) _commitExperience();
    });
    _companyNameFocus.addListener(() {
      if (!_companyNameFocus.hasFocus) {
        setState(() => _companyNameTouched = true);
      }
    });
    _backgroundFocus.addListener(() {
      if (!_backgroundFocus.hasFocus) {
        setState(() => _backgroundTouched = true);
      }
    });
    _crFocus.addListener(() {
      if (!_crFocus.hasFocus && mounted) {
        setState(() => _crTouched = true);
        final number = _controller.crNumber;
        if (_controller.identityType == 'company' &&
            CommercialRegistrationValidator.isValid(number) &&
            _lastCheckedCr != number && !_crChecking) {
          _crDebounce?.cancel();
          _checkCrAvailability(number);
        }
      }
    });
  }

  @override
  void dispose() {
    _crDebounce?.cancel();
    _controller.dispose();
    _experienceController.dispose();
    _experienceFocus.dispose();
    _companyNameFocus.dispose();
    _backgroundFocus.dispose();
    _crFocus.dispose();
    super.dispose();
  }

  void _setExperience(int value) {
    final max = ProviderRegistrationStep2Controller.maxExperienceYears;
    final clamped = value.clamp(0, max).toInt();

    setState(() {
      _controller.experienceYears = clamped;
      _experienceController.text = '$clamped';
      _experienceError = null;
    });
  }

  void _commitExperience() {
    if (!mounted) return;

    final n = int.tryParse(_experienceController.text);
    final max = ProviderRegistrationStep2Controller.maxExperienceYears;

    setState(() {
      if (n == null) {
        _experienceError = 'أدخل عدد سنوات الخبرة';
      } else if (n > max) {
        _experienceError = 'الحد الأقصى $max سنة';
      } else {
        _experienceError = null;
        _controller.experienceYears = n;
      }
    });
  }

  // Field-specific validation messages.
  // They appear after the user presses Continue.
  String? get _typeError {
    if (!_showValidationErrors) return null;
    if (_controller.identityType == null) {
      return 'الرجاء اختيار نوع الهوية';
    }
    return null;
  }

  String? get _fieldError {
    if (!_showValidationErrors) return null;

    if (_controller.identityType != null &&
        _controller.identityType != 'normalPerson' &&
        _controller.selectedField == null) {
      return 'الرجاء اختيار مجال الخبرة';
    }

    return null;
  }

  String? get _companyNameError {
    if (_controller.identityType != 'company') return null;

    // Too long shows straight away while typing, like the background.
    if (_controller.isCompanyNameTooLong) {
      return FieldValidators.companyNameTooLongMessage;
    }

    if (!_showValidationErrors && !_companyNameTouched) return null;

    // Same rules and messages as the edit screen.
    return FieldValidators.validateCompanyName(
      _controller.companyNameController.text,
    );
  }

  String? get _backgroundError {
    if (_controller.isBackgroundTooLong) {
      final label = _controller.identityType == 'company'
          ? 'النبذة'
          : 'الخلفية المهنية';
      return '$label يجب ألا تتجاوز '
          '${ProviderRegistrationStep2Controller.maxBackgroundLength} حرف';
    }

    if (!_showValidationErrors && !_backgroundTouched) return null;

    if (_controller.identityType == null ||
        _controller.identityType == 'normalPerson') {
      return null;
    }

    // Same rules and messages as the edit screen: required, and at
    // least FieldValidators.minBackgroundLength characters.
    return FieldValidators.validateBackground(
      _controller.backgroundController.text,
      isCompany: _controller.identityType == 'company',
    );
  }

  String? get _documentError {
    // Preserve the original file validation errors.
    if (_controller.documentError != null) {
      return _controller.documentError;
    }

    if (!_showValidationErrors) return null;

    // Only an Expert uploads a document; a Company gives its CR number.
    if (_controller.identityType == 'expert' &&
        _controller.selectedDocument == null) {
      return 'الرجاء رفع الشهادة أو المؤهل';
    }

    return null;
  }

  /// The CR number's own line under the field: only for an empty field
  /// after «التالي». A filled but invalid number is explained by the
  /// checklist instead.
  String? get _crError {
    if (_controller.identityType != 'company') return null;
    if (_crTaken) return CrIndexService.takenMessage;
    if (_crAvailabilityError != null) return _crAvailabilityError;
    if (!_showValidationErrors) return null;
    if (_controller.crNumber.isNotEmpty) return null;
    return CommercialRegistrationValidator.requiredMessage;
  }

  /// Red border: empty after «التالي», or filled but invalid once the
  /// field was left (or «التالي» was tapped).
  bool get _crHasError {
    if (_controller.identityType != 'company') return false;
    if (_crTaken || _crAvailabilityError != null) return true;
    if (_controller.crNumber.isEmpty) return _showValidationErrors;
    return (_showValidationErrors || _crTouched) &&
        !_controller.isCrNumberValid;
  }

  /// Choosing (or changing) the identity type shows a new set of
  /// fields. Like Step 1, a field only shows its error once it was left
  /// or after «التالي» is tapped -- so the new fields start clean instead
  /// of appearing already red from the earlier tap.
  void _selectIdentityType(String? type) {
    if (type == _controller.identityType) return;
    _crDebounce?.cancel();
    ++_crCheckGeneration;
    setState(() {
      _crTaken = false;
      _crChecking = false;
      _crAvailabilityError = null;
      _lastCheckedCr = null;
      _controller.identityType = type;
      if (type == 'normalPerson') _controller.selectedField = null;
      _showValidationErrors = false;
      _companyNameTouched = false;
      _backgroundTouched = false;
      _crTouched = false;
      _experienceError = null;
      _errorMessage = null;
    });
  }

  InputDecoration _errorFieldBorders(bool hasError, InputDecoration base) {
    if (!hasError) return base;

    final red = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.error),
    );

    return base.copyWith(
      enabledBorder: red,
      focusedBorder: red,
      errorBorder: red,
      focusedErrorBorder: red,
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

  Future<void> _onContinue() async {
    final needsExperience = _controller.identityType == 'expert';

    if (needsExperience) _commitExperience();

    final error = _controller.validateSelections();

    if (error != null || (needsExperience && _experienceError != null)) {
      setState(() => _showValidationErrors = true);
      return;
    }

    if (_controller.identityType == 'company') {
      _crDebounce?.cancel();
      final number = _controller.crNumber;
      // Always recheck on Next; the live check is UX, not a uniqueness guarantee.
      if (!await _checkCrAvailability(number)) return;
      if (!mounted) return;
    }

    _controller.collectInto(widget.data);

        // الخبير: المستند يروح مع البيانات، والخطوة 3 تحفظه بعد التحقق من الجوال
    if (_controller.identityType == 'expert') {
      final documentBase64 = _controller.convertDocumentToBase64();
      if (documentBase64 == null) {
        setState(() => _errorMessage = 'تعذر معالجة المستند، حاول مرة أخرى');
        return;
      }
      widget.data.verificationDocumentBase64 = documentBase64;
    } else if (_controller.identityType == 'company') {
      // الشركة: رقم السجل التجاري فقط (collectInto)، بدون صورة
      widget.data.verificationDocumentBase64 = null;
    }

    // كل مقدمي الخدمة يتحققون من جوالهم بـ OTP في الخطوة 3
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProviderRegistrationStep3View(data: widget.data),
      ),
    );
  }

  /// The hint shown under the identity tiles for the chosen type (the
  /// same texts the old cards showed).
  static const Map<String, String> _identityHints = {
    'company': 'يلزم إدخال رقم السجل التجاري',
    'normalPerson': 'تحقق برسالة نصية على رقم الجوال',
    'expert': 'يلزم إرفاق الشهادة أو المؤهل',
  };

  /// One identity tile (icon + name). Same select callback and the same
  /// red border when no type was chosen.
  Widget _buildIdentityCard({
    required String type,
    required String title,
    required IconData icon,
  }) {
    final isSelected = _controller.identityType == type;
    final color = isSelected ? AppColors.primaryBlue : AppColors.textBrown;

    return Semantics(
      button: true,
      selected: isSelected,
      label: title,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => _selectIdentityType(type),
        child: Container(
          constraints: const BoxConstraints(minHeight: 92),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.backgroundBlue : AppColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? AppColors.primaryBlue
                  : (_typeError != null ? AppColors.error : AppColors.lightGrey),
              width: isSelected || _typeError != null ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 28, color: color),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                style: AppTextStyles.labelBold.copyWith(color: color),
              ),
            ],
          ),
        ),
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
    // Only an Expert uploads a document now; a Company enters its CR
    // number instead (right under the company name).
    final needsDocument = _controller.identityType == 'expert';

    final isNormalPerson = _controller.identityType == 'normalPerson';

    return Scaffold(
      backgroundColor: RegistrationHeader.sheetColor,
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RegistrationHeader(
                title: 'الهوية والخبرة',
                beeAsset: RegistrationHeader.providerBee,
                stepText: '2 من 3 — الهوية والخبرة',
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

              const RequiredFieldLabel('نوع الهوية'),
              const SizedBox(height: 12),

              // One row of three tiles (RTL: فرد on the right).
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _buildIdentityCard(
                      type: 'normalPerson',
                      title: 'فرد',
                      icon: Icons.person_outline,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildIdentityCard(
                      type: 'company',
                      title: 'شركة',
                      icon: Icons.apartment_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildIdentityCard(
                      type: 'expert',
                      title: 'خبير',
                      icon: Icons.workspace_premium_outlined,
                    ),
                  ),
                ],
              ),

              if (_controller.identityType != null) ...[
                const SizedBox(height: 8),
                Text(
                  _identityHints[_controller.identityType] ?? '',
                  style: AppTextStyles.caption,
                ),
              ],

              _errorText(_typeError),

              const SizedBox(height: 20),

              if (_controller.identityType != null) ...[
                if (!isNormalPerson) ...[
                  const RequiredFieldLabel('مجال الخبرة'),
                  const SizedBox(height: 8),

                  Text('اختر مجالًا واحدًا', style: AppTextStyles.caption),
                  const SizedBox(height: 8),

                  if (_isLoadingExpertiseFields)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else if (_controller.fieldsLoadError != null)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _controller.fieldsLoadError!,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.error,
                          ),
                        ),
                        TextButton(
                          onPressed: _loadExpertiseFields,
                          child: const Text('إعادة المحاولة'),
                        ),
                      ],
                    )
                  else ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children:
                          (_showAllExpertiseFields
                                  ? _controller.expertiseFields
                                  : _controller.expertiseFields
                                        .take(6)
                                        .toList())
                              .map((field) {
                                final selected =
                                    _controller.selectedField == field.id;

                                return ChoiceChip(
                                  label: Text(field.nameAr),
                                  selected: selected,
                                  color: WidgetStateProperty.resolveWith<Color?>((states) {
                                  return states.contains(WidgetState.selected)
                                  ? AppColors.successLight
                                 : AppColors.white;
                                  }),
                                  selectedColor: AppColors.successLight,
                                  checkmarkColor: AppColors.success,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  side: BorderSide(
                                    color: selected
                                        ? AppColors.success
                                        : (_fieldError != null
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
                                  onSelected: (isSelected) {
                                    setState(() {
                                      _controller.selectedField = isSelected
                                          ? field.id
                                          : null;
                                    });
                                  },
                                );
                              })
                              .toList(),
                    ),
                    if (_controller.expertiseFields.length > 4)
                      Center(
                        child: TextButton(
                          onPressed: () {
                            setState(() {
                              _showAllExpertiseFields =
                                  !_showAllExpertiseFields;
                            });
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _showAllExpertiseFields
                                    ? 'عرض أقل'
                                    : 'عرض المزيد',
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                _showAllExpertiseFields
                                    ? Icons.expand_less
                                    : Icons.expand_more,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],

                  _errorText(_fieldError),

                  const SizedBox(height: 16),
                ],

                if (_controller.identityType == 'company') ...[
                  const RequiredFieldLabel('اسم الشركة'),
                  const SizedBox(height: 8),

                  TextField(
                    controller: _controller.companyNameController,
                    focusNode: _companyNameFocus,
                    onChanged: (_) => setState(() {}),
                    decoration: _errorFieldBorders(
                      _companyNameError != null,
                      const InputDecoration(
                        hintText: 'مثال: شركة دؤوب للاستشارات',
                      ),
                    ),
                  ),

                  _errorText(_companyNameError),

                  const SizedBox(height: 4),

                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(
                      '${_controller.companyNameCharsLeft}',
                      style: AppTextStyles.caption.copyWith(
                        color: _controller.isCompanyNameTooLong
                            ? AppColors.error
                            : AppColors.grey,
                      ),
                    ),
                  ),

                  // Commercial Registration number, right under the
                  // company name (live checklist hidden while empty).
                  const SizedBox(height: 16),
                  const RequiredFieldLabel('رقم السجل التجاري'),
                  const SizedBox(height: 8),

                  TextField(
                    controller: _controller.crNumberController,
                    focusNode: _crFocus,
                    keyboardType: TextInputType.number,
                    // Digits read left to right, like the phone number.
                    textDirection: TextDirection.ltr,
                    inputFormatters: [
                      _ArabicDigitsFormatter(),
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(
                        CommercialRegistrationValidator.length,
                      ),
                    ],
                    onChanged: _onCrChanged,
                    decoration: _errorFieldBorders(
                      _crHasError,
                      // The Arabic hint stays right-to-left so it reads
                      // correctly; typed digits are left-to-right.
                      const InputDecoration(
                        hintText: 'مثال: 7123456789',
                        hintTextDirection: TextDirection.rtl,
                      ),
                    ),
                  ),

                  _errorText(_crError),
                  if (_crChecking && _controller.isCrNumberValid)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        children: [
                          const SizedBox(
                            width: 14, height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: 8),
                          Text('جارٍ التحقق من رقم السجل التجاري...',
                              style: AppTextStyles.bodySmall),
                        ],
                      ),
                    ),

                  CrNumberValidationIndicator(
                    value: _controller.crNumber,
                    showErrors: _showValidationErrors || _crTouched,
                  ),
                ] else if (_controller.identityType == 'expert') ...[
                  const RequiredFieldLabel('سنوات الخبرة'),                  const SizedBox(height: 8),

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
                          onPressed: _controller.experienceYears > 0
                              ? () => _setExperience(
                                  _controller.experienceYears - 1,
                                )
                              : null,
                        ),

                        SizedBox(
                          width: 56,
                          child: TextField(
                            controller: _experienceController,
                            focusNode: _experienceFocus,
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
                                  color: _experienceError != null
                                      ? AppColors.error
                                      : AppColors.lightGrey,
                                  width: 1.5,
                                ),
                              ),
                              focusedBorder: UnderlineInputBorder(
                                borderSide: BorderSide(
                                  color: _experienceError != null
                                      ? AppColors.error
                                      : AppColors.success,
                                  width: 2,
                                ),
                              ),
                            ),
                            onChanged: (_) => _commitExperience(),
                            onSubmitted: (_) => _commitExperience(),
                          ),
                        ),

                        IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed:
                              _controller.experienceYears <
                                  ProviderRegistrationStep2Controller
                                      .maxExperienceYears
                              ? () => _setExperience(
                                  _controller.experienceYears + 1,
                                )
                              : null,
                        ),

                        const SizedBox(width: 8),
                        Text('سنة', style: AppTextStyles.body),
                      ],
                    ),
                  ),

                                    if (_experienceError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, right: 4),
                      child: Text(
                        _experienceError!,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: TipBox(
                        'اضغط على الرقم للكتابة • الحد الأقصى 50 سنة',
                        icon: Icons.touch_app_outlined,
                      ),
                    ),
                ],

                if (!isNormalPerson) ...[
                  const SizedBox(height: 16),

                  RequiredFieldLabel(
                    _controller.identityType == 'company'
                        ? 'نبذة عن الشركة'
                        : 'الخلفية المهنية',
                  ),
                  const SizedBox(height: 6),

                  TextField(
                    controller: _controller.backgroundController,
                    focusNode: _backgroundFocus,
                    maxLines: 3,
                    onChanged: (_) => setState(() {}),
                    decoration: _errorFieldBorders(
                      _backgroundError != null,
                      InputDecoration(
                        hintText: _controller.identityType == 'company'
                            ? 'مجال عمل الشركة وأبرز خدماتها...'
                            : 'نبذة قصيرة عن مسارك المهني وأهم المشاريع...',
                      ),
                    ),
                  ),

                  _errorText(_backgroundError),

                  const SizedBox(height: 4),

                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(
                      '${_controller.backgroundCharsLeft}',
                      style: AppTextStyles.caption.copyWith(
                        color: _controller.isBackgroundTooLong
                            ? AppColors.error
                            : AppColors.grey,
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              ],

              // Verification section -- Expert: document upload.
              if (needsDocument) ...[
                const RequiredFieldLabel('مستند التحقق'),                const SizedBox(height: 8),

                InkWell(
                  onTap: () async {
                    await _controller.pickDocument();
                    setState(() {});
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _documentError != null
                            ? AppColors.error
                            : AppColors.lightGrey,
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          _controller.selectedDocument != null &&
                                  _controller.documentError == null
                              ? Icons.check_circle_outline
                              : Icons.upload_outlined,
                          color:
                              _controller.selectedDocument != null &&
                                  _controller.documentError == null
                              ? AppColors.success
                              : AppColors.grey,
                          size: 28,
                        ),

                        const SizedBox(height: 8),

                        Text(
                          _controller.selectedDocument != null &&
                                  _controller.documentError == null
                              ? 'تم اختيار الملف'
                              : (_controller.identityType == 'company'
                                    ? 'رفع السجل التجاري'
                                    :'رفع الشهادة أو المؤهل'),
                          style: AppTextStyles.bodySmall,
                        ),

                        Text(
                          'صورة JPG أو PNG · حتى 700 كيلوبايت',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                  ),
                ),

                _errorText(_documentError),

                const SizedBox(height: 12),
              ],

                            AgreementCard(
                title: 'اتفاقية الاستخدام',
                description:
                    'يرجى قراءة اتفاقية استخدام دؤوب قبل إنشاء الحساب.',
                linkText: 'اتفاقية استخدام دؤوب',
                agreed: _controller.agreedToTerms,
                opened: _agreementOpened,
                onOpen: _openAgreement,
                onChanged: (value) =>
                    setState(() => _controller.agreedToTerms = value),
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

              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.error,
                  ),
                ),
              ],

              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                               child: ElevatedButton(
                  onPressed: _crChecking ? null : _onContinue,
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