import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/widgets/char_counter.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/discard_changes_sheet.dart';
import '../../../core/widgets/honeycomb_app_bar.dart';
import '../../../core/widgets/phone_validation_indicator.dart';
import '../../../core/widgets/required_field_label.dart';
import '../../../core/widgets/tip_box.dart';
import '../../../services/expertise_field_service.dart';
import '../../seeker/account/seeker_change_password_view.dart';
import '../models/provider_model.dart';
import 'provider_edit_account_controller.dart';
import 'provider_background_view.dart';
import 'provider_expertise_field_view.dart';
import '../../../core/validators/field_validators.dart';
import '../../../core/validators/commercial_registration_validator.dart';
import '../../../core/widgets/cr_number_validation_indicator.dart';
import 'cr_change_confirm_sheet.dart';

/// Edit screen for a Provider's own account. Same structure as
/// SeekerEditAccountView: errors are checked when a field loses focus,
/// the back arrow warns about unsaved changes, and changing the phone
/// needs a fresh OTP. Which fields appear depends on the identity type
/// (see ProviderEditAccountController). Password change reuses the
/// existing change-password screen: it only calls AuthService, so
/// nothing in it is Seeker-specific.
class ProviderEditAccountView extends StatefulWidget {
  const ProviderEditAccountView({super.key});

  @override
  State<ProviderEditAccountView> createState() =>
      _ProviderEditAccountViewState();
}

class _ProviderEditAccountViewState extends State<ProviderEditAccountView> {
  final _controller = ProviderEditAccountController();

  ProviderModel? _original;
  bool _isLoading = true;
  bool _isSaving = false;
  final _cooldownNotifier = ValueNotifier<int>(0);
  final _firstNameController = TextEditingController();
  final _firstNameFocus = FocusNode();
  String? _firstNameError;

  final _lastNameController = TextEditingController();
  final _lastNameFocus = FocusNode();
  String? _lastNameError;

  final _phoneController = TextEditingController();
  final _phoneFocus = FocusNode();
  String? _phoneError;

  final _companyController = TextEditingController();
  final _companyFocus = FocusNode();
  String? _companyError;

  final _experienceController = TextEditingController();
  final _experienceFocus = FocusNode();

  final _crController = TextEditingController();
  final _crFocus = FocusNode();
  String? _crError;
  bool _crTouched = false;
  String? _experienceError;

  final _backgroundController = TextEditingController();
  String? _backgroundError;

  List<ExpertiseField> _fields = [];
  String? _selectedFieldId;
  String? _fieldError;

  bool get _isCompany => _original?.identityType == 'company';
  bool get _isExpert => _original?.identityType == 'expert';
  bool get _isNormal => _original?.identityType == 'normalPerson';

  @override
  void initState() {
    super.initState();
    _loadProvider();

    _firstNameFocus.addListener(() {
      if (!_firstNameFocus.hasFocus) {
        setState(
          () => _firstNameError = _controller.validateFirstName(
            _firstNameController.text,
          ),
        );
      }
    });
    _lastNameFocus.addListener(() {
      if (!_lastNameFocus.hasFocus) {
        setState(
          () => _lastNameError = _controller.validateLastName(
            _lastNameController.text,
          ),
        );
      }
    });
    _phoneFocus.addListener(() {
      if (!_phoneFocus.hasFocus) {
        setState(
          () => _phoneError = _controller.validatePhone(_phoneController.text),
        );
      }
    });
    _companyFocus.addListener(() {
      if (!_companyFocus.hasFocus) {
        setState(
          () => _companyError = _controller.validateCompanyName(
            _companyController.text,
          ),
        );
      }
    });
    _crFocus.addListener(() {
      if (!_crFocus.hasFocus && mounted) {
        setState(() {
          _crTouched = true;
          _crError = CommercialRegistrationValidator.validate(
            _crController.text,
          );
        });
      }
    });
    _experienceFocus.addListener(() {
      if (!_experienceFocus.hasFocus) {
        setState(
          () => _experienceError = _controller.validateExperience(
            _experienceController.text,
          ),
        );
      }
    });
  }

  Future<void> _loadProvider() async {
    final provider = await _controller.loadProvider();

    List<ExpertiseField> fields = [];
    try {
      fields = await _controller.loadExpertiseFields();
    } catch (_) {
      // The list stays empty; the field row simply shows nothing.
    }

    if (!mounted) return;

    if (provider != null) {
      _firstNameController.text = provider.firstName;
      _lastNameController.text = provider.lastName;
      // Stored as "0XXXXXXXXX" -- the field only holds the 9 digits after
      // the leading 0, same display convention as registration.
      _phoneController.text = provider.phone.startsWith('0')
          ? provider.phone.substring(1)
          : provider.phone;
      _companyController.text = provider.companyName;
      _experienceController.text = '${provider.experience}';
      _crController.text = provider.commercialRegistrationNumber ?? '';
      _backgroundController.text = provider.professionalBackground;
      _selectedFieldId = provider.fieldsOfExpertise.isEmpty
          ? null
          : provider.fieldsOfExpertise.first;
    }

    setState(() {
      _original = provider;
      _fields = fields;
      _isLoading = false;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _firstNameController.dispose();
    _firstNameFocus.dispose();
    _lastNameController.dispose();
    _lastNameFocus.dispose();
    _phoneController.dispose();
    _phoneFocus.dispose();
    _companyController.dispose();
    _companyFocus.dispose();
    _experienceController.dispose();
    _experienceFocus.dispose();
    _crController.dispose();
    _crFocus.dispose();
    _backgroundController.dispose();
    _cooldownNotifier.dispose();
    super.dispose();
  }

  String get _originalPhoneNineDigits {
    final phone = _original!.phone;
    return phone.startsWith('0') ? phone.substring(1) : phone;
  }

  String? get _originalFieldId {
    final list = _original!.fieldsOfExpertise;
    return list.isEmpty ? null : list.first;
  }

  int get _companyCharsLeft =>
      FieldValidators.maxCompanyNameLength -
      _companyController.text.trim().length;

  bool get _hasUnsavedChanges {
    if (_original == null) return false;
    final o = _original!;

    if (_firstNameController.text.trim() != o.firstName ||
        _lastNameController.text.trim() != o.lastName ||
        _phoneController.text.trim() != _originalPhoneNineDigits) {
      return true;
    }
    if (_isCompany && _companyController.text.trim() != o.companyName) {
      return true;
    }
    if (_isCompany &&
        _crController.text.trim() != (o.commercialRegistrationNumber ?? '')) {
      return true;
    }
    if (_isExpert && _experienceController.text.trim() != '${o.experience}') {
      return true;
    }
    if (!_isNormal) {
      if (_backgroundController.text.trim() != o.professionalBackground) {
        return true;
      }
      if (_selectedFieldId != _originalFieldId) return true;
    }
    return false;
  }

  void _handleBack() {
    if (!_hasUnsavedChanges) {
      Navigator.pop(context);
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => DiscardChangesSheet(
        onDiscard: () {
          Navigator.pop(context); // closes the sheet
          Navigator.pop(context); // closes the edit screen
        },
      ),
    );
  }

  void _onCooldownTick() {
    if (!mounted) return;
    setState(() {});
    _cooldownNotifier.value = _controller.resendCooldownSeconds;
  }

  Future<void> _onSaveProfile() async {
    setState(() {
      _firstNameError = _controller.validateFirstName(
        _firstNameController.text,
      );
      _lastNameError = _controller.validateLastName(_lastNameController.text);
      _phoneError = _controller.validatePhone(_phoneController.text);
      _companyError = _isCompany
          ? _controller.validateCompanyName(_companyController.text)
          : null;
      _crError = _isCompany
          ? CommercialRegistrationValidator.validate(_crController.text)
          : null;
      _experienceError = _isExpert
          ? _controller.validateExperience(_experienceController.text)
          : null;
      _backgroundError = _isNormal
          ? null
          : _controller.validateBackground(
              _backgroundController.text,
              isCompany: _isCompany,
            );
      _fieldError = _isNormal
          ? null
          : _controller.validateField(_selectedFieldId);
    });

    if (_firstNameError != null ||
        _lastNameError != null ||
        _phoneError != null ||
        _companyError != null ||
        _crError != null ||
        _experienceError != null ||
        _backgroundError != null ||
        _fieldError != null) {
      return;
    }

    final crChanged =
        _isCompany &&
        _crController.text.trim() !=
            (_original?.commercialRegistrationNumber ?? '');

    if (crChanged) {
      // Refuse the change while the company has a published (open) or
      // in-progress opportunity.
      setState(() => _isSaving = true);
      final hasActive = await _controller.hasActiveOpportunities();
      if (!mounted) return;
      setState(() => _isSaving = false);

      if (hasActive == null) {
        AppMessageDialog.error(
          context,
          title: 'تعذر التحقق من فرصك',
          message: 'تحقق من اتصالك بالإنترنت ثم حاول مرة أخرى.',
        );
        return;
      }

      if (hasActive) {
        AppMessageDialog.error(
          context,
          title: 'تعذر تعديل رقم السجل التجاري',
          message: 'لديك فرص منشورة أو قيد التنفيذ. يمكنك تعديل رقم السجل بعد أن تنتهي.',
        );
        return;
      }
    }

    if (crChanged) {
      final confirmed = await showModalBottomSheet<bool>(
        context: context,
        backgroundColor: AppColors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => const CrChangeConfirmSheet(),
      );
      if (confirmed != true || !mounted) return;
    }

    final phoneChanged =
        _phoneController.text.trim() != _originalPhoneNineDigits;

    if (!phoneChanged) {
      await _saveProfileNow(newPhoneNineDigits: _phoneController.text.trim());
      return;
    }

    setState(() => _isSaving = true);

    await _controller.sendPhoneChangeOtp(
      newPhoneNineDigits: _phoneController.text.trim(),
      onError: (error) {
        if (!mounted) return;
        setState(() => _isSaving = false);
        AppMessageDialog.error(
          context,
          title: 'تعذر إرسال رمز التحقق',
          message: error,
        );
      },
      onCooldown: (message) {
        if (!mounted) return;
        setState(() => _isSaving = false);
        AppMessageDialog.error(
          context,
          title: 'انتظر قليلًا',
          message: message,
        );
      },
      onCodeSent: () {
        if (!mounted) return;
        setState(() => _isSaving = false);
        _showOtpSheet();
      },
      onTick: _onCooldownTick,
    );
  }

  Future<void> _saveProfileNow({required String newPhoneNineDigits}) async {
    setState(() => _isSaving = true);

    try {
      await _controller.saveProfile(
        original: _original!,
        firstName: _firstNameController.text,
        lastName: _lastNameController.text,
        newPhoneNineDigits: newPhoneNineDigits,
        companyName: _companyController.text,
        experience: int.tryParse(_experienceController.text.trim()),
        crNumber: _isCompany ? _crController.text.trim() : null,
        professionalBackground: _backgroundController.text,
        fieldId: _selectedFieldId,
      );

      if (!mounted) return;

      setState(() => _isSaving = false);

      AppMessageDialog.success(context, title: 'تم حفظ التغييرات بنجاح');
      Navigator.of(context).pop(); // يرجع للإعدادات
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      AppMessageDialog.error(
        context,
        title: 'تعذر حفظ التغييرات',
        message: 'حاول مرة أخرى.',
      );
    }
  }

  void _showOtpSheet() {
    final codeController = TextEditingController();
    bool isConfirming = false;
    String? otpError;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            Future<void> confirm() async {
              if (codeController.text.trim().length != 4) {
                setSheetState(
                  () => otpError = 'الرجاء إدخال رمز مكوّن من 4 أرقام',
                );
                return;
              }

              setSheetState(() {
                isConfirming = true;
                otpError = null;
              });

              final error = await _controller.verifyPhoneChangeOtp(
  codeController.text.trim(),
);

if (!sheetContext.mounted) return;

if (error != null) {
                setSheetState(() {
                  isConfirming = false;
                  otpError = error;
                });
                return;
              }

              Navigator.pop(sheetContext);
              await _saveProfileNow(
                newPhoneNineDigits: _phoneController.text.trim(),
              );
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                20,
                24,
                MediaQuery.of(sheetContext).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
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
                  Text(
                    'تأكيد رقم الجوال الجديد',
                    style: AppTextStyles.titleBold,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'أدخل الرمز المكوّن من 4 أرقام المُرسل إلى رقمك الجديد.',
                    style: AppTextStyles.bodySmall,
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: codeController,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    maxLength: 4,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: AppTextStyles.subheading,
                    decoration: InputDecoration(
                      counterText: '',
                      errorText: otpError,
                      hintText: '••••',
                    ),
                  ),
                  const SizedBox(height: 12),
                  ValueListenableBuilder<int>(
                    valueListenable: _cooldownNotifier,
                    builder: (_, _, _) => TextButton(
                      onPressed: _controller.resendCooldownSeconds > 0
                          ? null
                          : () => _controller.sendPhoneChangeOtp(
                              newPhoneNineDigits: _phoneController.text.trim(),
                              onError: (error) =>
                                  setSheetState(() => otpError = error),
                              onCooldown: (message) =>
                                  setSheetState(() => otpError = message),
                              onCodeSent: () => setSheetState(() {}),
                              onTick: _onCooldownTick,
                            ),
                      child: Text(
                        _controller.resendCooldownSeconds > 0
                            ? 'إعادة الإرسال بعد ${_controller.resendCooldownSeconds} ثانية'
                            : 'إعادة إرسال الرمز',
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isConfirming ? null : confirm,
                      child: isConfirming
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: AppColors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text('تأكيد'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openBackgroundPage() async {
    final text = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => ProviderBackgroundView(
          isCompany: _isCompany,
          initialText: _backgroundController.text,
          validate: (value) =>
              _controller.validateBackground(value, isCompany: _isCompany),
          maxLength: ProviderEditAccountController.maxBackgroundLength,
        ),
      ),
    );

    if (text != null && mounted) {
      setState(() {
        _backgroundController.text = text;
        _backgroundError = null;
      });
    }
  }

  void _setExperience(int value) {
    final max = ProviderEditAccountController.maxExperienceYears;
    final clamped = value.clamp(0, max).toInt();

    setState(() {
      _experienceController.text = '$clamped';
      _experienceError = null;
    });
  }

  /// Same minus / number / plus control as registration, same messages.
  Widget _experienceStepper() {
    final years = int.tryParse(_experienceController.text.trim()) ?? 0;
    final max = ProviderEditAccountController.maxExperienceYears;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F9FF),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: years > 0 ? () => _setExperience(years - 1) : null,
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
                  onChanged: (v) => setState(
                    () => _experienceError = _controller.validateExperience(v),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_outline),
                onPressed: years < max ? () => _setExperience(years + 1) : null,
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
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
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
    );
  }

  /// The name of the selected field of expertise, for the row's summary.
  String? get _selectedFieldName {
    for (final field in _fields) {
      if (field.id == _selectedFieldId) return field.nameAr;
    }
    return null;
  }

  Future<void> _openFieldPage() async {
    final id = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => ProviderExpertiseFieldView(
          fields: _fields,
          selectedId: _selectedFieldId,
        ),
      ),
    );

    if (id != null && mounted) {
      setState(() {
        _selectedFieldId = id.isEmpty ? null : id;
        _fieldError = null;
      });
    }
  }

  /// A white card that holds rows which open their own pages.
  Widget _listCard({required List<Widget> rows}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(children: rows),
    );
  }

  /// One row: a blue icon, the title, a short summary under it and an
  /// arrow. A red line under it shows a validation error.
  Widget _linkRow({
    required IconData icon,
    required String title,
    String? summary,
    required VoidCallback onTap,
    String? error,
    bool divider = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.backgroundBlue,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: AppColors.primaryBlue, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.subheading.copyWith(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (summary != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          summary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.grey,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.grey),
              ],
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              error,
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
            ),
          ),
        if (divider) const Divider(height: 1, indent: 16, endIndent: 16),
      ],
    );
  }

  /// A white card with the honey bar and a title, like the account and
  /// settings pages.
  Widget _sectionCard({required String title, required Widget child}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(22),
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
          Row(
            children: [
              Container(
                width: 6,
                height: 20,
                decoration: BoxDecoration(
                  color: AppColors.honey,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: AppTextStyles.subheading.copyWith(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  /// The save button in a white bar at the bottom, like the other screens.
  Widget _buildSaveBar() {
    return Container(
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
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: _isSaving ? null : _onSaveProfile,
          child: _isSaving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: AppColors.white,
                    strokeWidth: 2,
                  ),
                )
              : const Text('حفظ التغييرات'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F9FF),
        appBar: HoneycombAppBar(title: 'تعديل المعلومات', onBack: _handleBack),
        bottomNavigationBar: (_isLoading || _original == null)
            ? null
            : _buildSaveBar(),
        body: SafeArea(
          top: false,
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _original == null
              ? Center(
                  child: Text(
                    'تعذر تحميل بيانات الحساب',
                    style: AppTextStyles.body,
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 8),

                      _sectionCard(
                        title: 'المعلومات الشخصية',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const RequiredFieldLabel('الاسم الأول'),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _firstNameController,
                              focusNode: _firstNameFocus,
                              onChanged: (_) =>
                                  setState(() => _firstNameError = null),
                              decoration: InputDecoration(
                                hintText: 'مثال: سارة',
                                errorText: _firstNameError,
                              ),
                            ),
                            CharCounter(
                              controller: _firstNameController,
                              max: FieldValidators.maxNameLength,
                            ),
                            const SizedBox(height: 16),

                            const RequiredFieldLabel('اسم العائلة'),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _lastNameController,
                              focusNode: _lastNameFocus,
                              onChanged: (_) =>
                                  setState(() => _lastNameError = null),
                              decoration: InputDecoration(
                                hintText: 'مثال: الجبرين',
                                errorText: _lastNameError,
                              ),
                            ),
                            CharCounter(
                              controller: _lastNameController,
                              max: FieldValidators.maxNameLength,
                            ),
                            const SizedBox(height: 16),

                            const RequiredFieldLabel('رقم الجوال'),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _phoneController,
                              focusNode: _phoneFocus,
                              keyboardType: TextInputType.phone,
                              textDirection: TextDirection.ltr,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(9),
                              ],
                              onChanged: (_) =>
                                  setState(() => _phoneError = null),
                              decoration: InputDecoration(
                                hintText: '5X XXX XXXX',
                                errorText: _phoneError,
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
                                        Text(
                                          '+966',
                                          style: AppTextStyles.labelBold,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                suffixIconConstraints: const BoxConstraints(
                                  minWidth: 0,
                                ),
                              ),
                            ),
                            if (_phoneError == null)
                              PhoneValidationIndicator(
                                phone: _phoneController.text,
                              ),
                          ],
                        ),
                      ),

                      if (_isCompany) ...[
                        _sectionCard(
                          title: 'الشركة',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const RequiredFieldLabel('اسم الشركة'),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _companyController,
                                focusNode: _companyFocus,
                                onChanged: (_) =>
                                    setState(() => _companyError = null),
                                decoration: InputDecoration(
                                  hintText: 'مثال: شركة دؤوب للاستشارات',
                                  // Too long shows while typing; the other
                                  // errors on leaving the field or saving.
                                  errorText:
                                      _companyError ??
                                      (_companyCharsLeft < 0
                                          ? FieldValidators
                                                .companyNameTooLongMessage
                                          : null),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: Text(
                                  '$_companyCharsLeft',
                                  style: AppTextStyles.caption.copyWith(
                                    color: _companyCharsLeft < 0
                                        ? AppColors.error
                                        : AppColors.grey,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              const RequiredFieldLabel('رقم السجل التجاري'),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _crController,
                                focusNode: _crFocus,
                                keyboardType: TextInputType.number,
                                textDirection: TextDirection.ltr,
                                inputFormatters: [
                                  _ArabicDigitsFormatter(),
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(
                                    CommercialRegistrationValidator.length,
                                  ),
                                ],
                                onChanged: (_) =>
                                    setState(() => _crError = null),
                                decoration: InputDecoration(
                                  hintText: 'مثال: 7123456789',
                                  hintTextDirection: TextDirection.rtl,
                                  errorText: _crError,
                                ),
                              ),
                              CrNumberValidationIndicator(
                                value: _crController.text.trim(),
                                showErrors: _crTouched || _crError != null,
                              ),
                            ],
                          ),
                        ),
                      ],

                      if (_isExpert) ...[
                        _sectionCard(
                          title: 'الخبرة',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const RequiredFieldLabel('سنوات الخبرة'),
                              const SizedBox(height: 6),
                              _experienceStepper(),
                            ],
                          ),
                        ),
                      ],

                      if (!_isNormal)
                        _listCard(
                          rows: [
                            _linkRow(
                              icon: Icons.auto_awesome_outlined,
                              title: 'مجال الخبرة',
                              summary: _selectedFieldName ?? 'اختر مجال خبرتك',
                              error: _fieldError,
                              onTap: _openFieldPage,
                              divider: true,
                            ),
                            _linkRow(
                              icon: Icons.description_outlined,
                              title: _isCompany
                                  ? 'نبذة عن الشركة'
                                  : 'الخلفية المهنية',
                              summary: _backgroundController.text.trim().isEmpty
                                  ? (_isCompany
                                        ? 'أضف نبذة عن الشركة'
                                        : 'أضف خلفيتك المهنية')
                                  : _backgroundController.text.trim(),
                              error: _backgroundError,
                              onTap: _openBackgroundPage,
                            ),
                          ],
                        ),

                      _listCard(
                        rows: [
                          _linkRow(
                            icon: Icons.lock_outline,
                            title: 'تغيير كلمة المرور',
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const SeekerChangePasswordView(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

/// Turns Arabic-Indic digits (٠١٢...) into 0-9, same as the registration
/// screen's experience field.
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
