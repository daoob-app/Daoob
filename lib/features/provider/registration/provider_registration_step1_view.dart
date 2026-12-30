import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/registration_header.dart';
import '../../../core/widgets/tip_box.dart';
import '../models/provider_registration_model.dart';
import 'provider_registration_step1_controller.dart';
import 'provider_registration_step2_view.dart';
import '../../../core/widgets/password_strength_indicator.dart';
import '../../../core/widgets/email_validation_indicator.dart';
import '../../../core/widgets/phone_validation_indicator.dart';
import '../../../core/widgets/required_field_label.dart';
import '../../../core/widgets/password_visibility_toggle.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

import '../../../services/auth_service.dart';
import '../../../services/phone_index_service.dart';
import '../../../core/widgets/char_counter.dart';
import '../../../core/validators/field_validators.dart';

/// Provider Registration -- Step 1: Basic Info.
/// Identical fields to Seeker Step 1; identity type and expertise
/// details are collected in Step 2 instead.
class ProviderRegistrationStep1View extends StatefulWidget {
  const ProviderRegistrationStep1View({super.key});

  @override
  State<ProviderRegistrationStep1View> createState() =>
      _ProviderRegistrationStep1ViewState();
}

class _ProviderRegistrationStep1ViewState
    extends State<ProviderRegistrationStep1View> {
  late final ProviderRegistrationStep1Controller _controller;
  final _data = ProviderRegistrationModel();
  final _authService = AuthService();
  final _phoneIndex = PhoneIndexService();
  final _emailFocus = FocusNode();
  String? _emailTakenMessage;
  bool _checkingEmail = false;
  String? _emailFormatError;
  final _firstNameFocus = FocusNode();
  String? _firstNameError;
  final _lastNameFocus = FocusNode();
  String? _lastNameError;
  final _phoneFocus = FocusNode();
  String? _phoneError;
  bool _phoneTaken = false;
  bool _checkingPhone = false;
  final _passwordFocus = FocusNode();
  String? _passwordError;
  final _confirmPasswordFocus = FocusNode();
  String? _confirmPasswordError;

  /// True once «التالي» was tapped. From then on every field re-checks
  /// itself as it is typed in, so an error disappears as soon as the
  /// field is filled correctly (instead of staying until the next tap).
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _controller = ProviderRegistrationStep1Controller();
    _emailFocus.addListener(() {
      if (!_emailFocus.hasFocus) _checkEmailAvailability();
    });
    _firstNameFocus.addListener(() {
      if (!_firstNameFocus.hasFocus) {
        setState(
          () => _firstNameError = _controller.validateFirstName(
            _controller.firstNameController.text,
          ),
        );
      }
    });
    _lastNameFocus.addListener(() {
      if (!_lastNameFocus.hasFocus) {
        setState(
          () => _lastNameError = _controller.validateLastName(
            _controller.lastNameController.text,
          ),
        );
      }
    });
    _phoneFocus.addListener(() {
      if (!_phoneFocus.hasFocus) _checkPhone();
    });
    _passwordFocus.addListener(() {
      if (!_passwordFocus.hasFocus) {
        setState(
          () => _passwordError = _controller.validatePassword(
            _controller.passwordController.text,
          ),
        );
      }
    });
    _confirmPasswordFocus.addListener(() {
      if (!_confirmPasswordFocus.hasFocus) {
        setState(
          () => _confirmPasswordError = _controller.validateConfirmPassword(
            _controller.confirmPasswordController.text,
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _emailFocus.dispose();
    _firstNameFocus.dispose();
    _lastNameFocus.dispose();
    _phoneFocus.dispose();
    _passwordFocus.dispose();
    _confirmPasswordFocus.dispose();
    super.dispose();
  }

  Future<void> _checkEmailAvailability() async {
    final formatError = _controller.validateEmail(
      _controller.emailController.text,
    );
    if (formatError != null) {
      setState(() {
        _emailFormatError = formatError;
        _emailTakenMessage = null;
      });
      return;
    }
    setState(() {
      _emailFormatError = null;
      _checkingEmail = true;
    });
    final taken = await _authService.isEmailRegistered(
      _controller.emailController.text,
    );
    if (!mounted) return;
    setState(() {
      _checkingEmail = false;
      _emailTakenMessage = taken ? 'هذا البريد الإلكتروني مسجل مسبقًا.' : null;
    });
  }

  String _formatDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}/$month/$day';
  }

  /// Whether another account already uses the number (same idea as the
  /// email check). Runs as soon as the 9th digit is typed, and again on
  /// leaving the field.
  ///
  /// [whileTyping]: an unfinished number isn't shown as an error yet --
  /// that waits until the user leaves the field.
  Future<void> _checkPhone({bool whileTyping = false}) async {
    final phone = _controller.phoneController.text;
    final formatError = _controller.validatePhone(phone);
    if (formatError != null) {
      if (!whileTyping) {
        setState(() {
          _phoneError = formatError;
          _phoneTaken = false;
        });
      }
      return;
    }

    setState(() {
      _phoneError = null;
      _checkingPhone = true;
    });
    final taken = await _phoneIndex.isTaken(phone);
    // The number was changed while checking: that check is out of date.
    if (!mounted || _controller.phoneController.text != phone) return;
    setState(() {
      _checkingPhone = false;
      _phoneTaken = taken;
    });
  }

  Future<void> _onContinue() async {
    if (_emailTakenMessage != null || _phoneTaken) return;
    final isValid = _controller.validateAndCollect(_data);
    setState(() => _submitted = true);
    if (!isValid) return;

    // Checked again here: "متابعة" may be tapped straight from the
    // phone field, before the check on leaving it has finished.
    final taken = await _phoneIndex.isTaken(
      _controller.phoneController.text,
    );
    if (!mounted) return;
    if (taken) {
      setState(() => _phoneTaken = true);
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProviderRegistrationStep2View(data: _data),
      ),
    );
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
                title: 'مقدم خدمة',
                beeAsset: RegistrationHeader.providerBee,
                stepText: '1 من 3 — المعلومات الأساسية',
                currentStep: 1,
                onBack: () => Navigator.pop(context),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Form(
            key: _controller.formKey,
            autovalidateMode: _submitted
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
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

                const RequiredFieldLabel('الاسم الأول'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _controller.firstNameController,
                  focusNode: _firstNameFocus,
                  validator: _controller.validateFirstName,
                  onChanged: (_) {
                    if (_firstNameError != null) {
                      setState(() => _firstNameError = null);
                    }
                  },
                  decoration: InputDecoration(
                    hintText: 'مثال: يسرى',
                    errorText: _firstNameError,
                  ),
                ),
                CharCounter(
                  controller: _controller.firstNameController,
                  max: FieldValidators.maxNameLength,
                ),
                const SizedBox(height: 16),

                const RequiredFieldLabel('اسم العائلة'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _controller.lastNameController,
                  focusNode: _lastNameFocus,
                  validator: _controller.validateLastName,
                  onChanged: (_) {
                    if (_lastNameError != null) {
                      setState(() => _lastNameError = null);
                    }
                  },
                  decoration: InputDecoration(
                    hintText: 'مثال: ال هلال',
                    errorText: _lastNameError,
                  ),
                ),
                CharCounter(
                  controller: _controller.lastNameController,
                  max: FieldValidators.maxNameLength,
                ),
                const SizedBox(height: 16),

                const RequiredFieldLabel('البريد الإلكتروني'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _controller.emailController,
                  focusNode: _emailFocus,
                  keyboardType: TextInputType.emailAddress,
                  textDirection: TextDirection.ltr,
                  validator: _controller.validateEmail,
                  onChanged: (_) => setState(() {
                    _emailTakenMessage = null;
                    _emailFormatError = null;
                  }),
                  decoration: InputDecoration(
                    hintText: 'name@email.com',
                    errorText:
                        _emailFormatError ??
                        (_emailTakenMessage != null ? '' : null),
                  ),
                ),
                if (_checkingEmail)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else if (_emailTakenMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: RichText(
                      text: TextSpan(
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.error,
                        ),
                        children: [
                          TextSpan(text: '$_emailTakenMessage '),
                          TextSpan(
                            text: 'سجّل الدخول',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.error,
                              decoration: TextDecoration.underline,
                              fontWeight: FontWeight.bold,
                            ),
                            recognizer: TapGestureRecognizer()
                              ..onTap = () =>
                                  Navigator.pushNamed(context, '/login'),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (_emailFormatError == null)
                  EmailValidationIndicator(
                    email: _controller.emailController.text,
                  ),
                const SizedBox(height: 16),

                const RequiredFieldLabel('رقم الجوال'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _controller.phoneController,
                  focusNode: _phoneFocus,
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(9),
                  ],
                  validator: _controller.validatePhone,
                  onChanged: (value) {
                    setState(() {
                      _phoneError = null;
                      _phoneTaken = false;
                      _checkingPhone = false;
                    });
                    // A Saudi number is complete at 9 digits: check it
                    // straight away, without waiting to leave the field.
                    if (value.length == 9) _checkPhone(whileTyping: true);
                  },
                  decoration: InputDecoration(
                    hintText: '5X XXX XXXX',
                    errorText: _phoneError ?? (_phoneTaken ? '' : null),
                    suffixIcon: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.backgroundBlue,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Image.asset(
                              'assets/images/flags/sa_flag.png',
                              width: 22,
                              height: 16,
                              fit: BoxFit.contain,
                            ),
                            const SizedBox(width: 8),
                            Text('+966', style: AppTextStyles.labelBold),
                          ],
                        ),
                      ),
                    ),
                    suffixIconConstraints: const BoxConstraints(minWidth: 0),
                  ),
                ),
                if (_checkingPhone)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else if (_phoneTaken)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: RichText(
                      text: TextSpan(
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.error,
                        ),
                        children: [
                          const TextSpan(text: 'رقم الجوال هذا مسجل مسبقًا. '),
                          TextSpan(
                            text: 'سجّل الدخول',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.error,
                              decoration: TextDecoration.underline,
                              fontWeight: FontWeight.bold,
                            ),
                            recognizer: TapGestureRecognizer()
                              ..onTap = () =>
                                  Navigator.pushNamed(context, '/login'),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (_phoneError == null)
                  PhoneValidationIndicator(
                    phone: _controller.phoneController.text,
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TipBox(
                    'سنرسل رمز تحقق (OTP) لهذا الرقم في الخطوة الأخيرة.',
                    icon: Icons.sms_outlined,
                  ),
                ),
                const SizedBox(height: 16),

                const RequiredFieldLabel('تاريخ الميلاد'),
                const SizedBox(height: 6),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () async {
                    await _controller.pickDateOfBirth(context);
                    setState(() {
                      _controller.dobError = _controller.dateOfBirth == null;
                    });
                  },
                  child: InputDecorator(
                    decoration: InputDecoration(
                      errorText: _controller.dobError
                          ? 'تاريخ الميلاد مطلوب'
                          : null,
                    ),
                    child: Text(
                      _controller.dateOfBirth == null
                          ? 'اختر تاريخ الميلاد'
                          : _formatDate(_controller.dateOfBirth!),
                      style: _controller.dateOfBirth == null
                          ? AppTextStyles.caption
                          : AppTextStyles.body,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                Row(
                  children: [
                    const RequiredFieldLabel('كلمة المرور'),
                    const Spacer(),
                    // One toggle for BOTH password fields: showing one
                    // while hiding the other confuses more than it helps.
                                       PasswordVisibilityToggle(
                      obscured: _controller.obscurePassword,
                      onPressed: () => setState(
                        () => _controller.obscurePassword =
                            !_controller.obscurePassword,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _controller.passwordController,
                  focusNode: _passwordFocus,
                  obscureText: _controller.obscurePassword,
                  validator: _controller.validatePassword,
                  onChanged: (_) => setState(() => _passwordError = null),
                  decoration: InputDecoration(
                    hintText: '••••••••',
                    errorText: _passwordError,
                  ),
                ),
                if (_passwordError == null)
                  PasswordStrengthIndicator(
                    password: _controller.passwordController.text,
                  ),
                const SizedBox(height: 16),

                const RequiredFieldLabel('تأكيد كلمة المرور'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _controller.confirmPasswordController,
                  focusNode: _confirmPasswordFocus,
                  obscureText: _controller.obscurePassword,
                  validator: _controller.validateConfirmPassword,
                  onChanged: (_) {
                    if (_confirmPasswordError != null) {
                      setState(() => _confirmPasswordError = null);
                    }
                  },
                  decoration: InputDecoration(
                    hintText: '••••••••',
                    errorText: _confirmPasswordError,
                  ),
                ),
                const SizedBox(height: 8),

                const SizedBox(height: 28),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _onContinue,
                    child: const Text('التالي: الهوية والخبرة'),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}