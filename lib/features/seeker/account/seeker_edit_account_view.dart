import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/widgets/app_message_dialog.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/validators/field_validators.dart';
import '../../../core/widgets/discard_changes_sheet.dart';
import '../../../core/widgets/honeycomb_app_bar.dart';
import '../../../core/widgets/phone_validation_indicator.dart';
import '../../../core/widgets/required_field_label.dart';
import '../models/seeker_model.dart';
import 'seeker_availability_view.dart';
import 'seeker_change_password_view.dart';
import 'seeker_edit_account_controller.dart';
import 'seeker_skills_view.dart';
import '../../../core/widgets/char_counter.dart';

/// Edit screen for a Seeker's own account -- same layout as
/// ProviderEditAccountView: the personal info in a card, then rows that
/// open their own pages (المهارات, التوفر, تغيير كلمة المرور), and the
/// save button pinned at the bottom. Changing the phone requires a fresh
/// OTP, same Authentica flow as registration. Skills and availability
/// are only saved when «حفظ التغييرات» is pressed.
class SeekerEditAccountView extends StatefulWidget {
  const SeekerEditAccountView({super.key});

  @override
  State<SeekerEditAccountView> createState() => _SeekerEditAccountViewState();
}

class _SeekerEditAccountViewState extends State<SeekerEditAccountView> {
  final _controller = SeekerEditAccountController();

  SeekerModel? _original;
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

  // ---- Skills & availability (edited on their own pages) ----
  bool _isLoadingSkills = true;
  String? _skillsLoadError;

  final Set<String> _selectedSkills = {};
  final Set<String> _selectedDays = {};
  String? _selectedTimePeriod;
  int _weeklyHours = 5;

  String? _skillsError;
  String? _availabilityError;

  @override
  void initState() {
    super.initState();
    _loadSeeker();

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
  }

  Future<void> _loadSeeker() async {
    final seeker = await _controller.loadSeeker();
    if (!mounted) return;

    if (seeker != null) {
      _firstNameController.text = seeker.firstName;
      _lastNameController.text = seeker.lastName;
      // Stored as "0XXXXXXXXX" -- the field only holds the 9 digits
      // after the leading 0, same display convention as registration.
      _phoneController.text = seeker.phone.startsWith('0')
          ? seeker.phone.substring(1)
          : seeker.phone;

      _selectedDays.addAll(seeker.availableDays);
      _selectedTimePeriod = seeker.timePeriod.isEmpty
          ? null
          : seeker.timePeriod;
      // Older accounts may have 0 hours saved; the stepper starts at 1.
      _weeklyHours = seeker.weeklyHours
          .clamp(1, FieldValidators.maxWeeklyHours)
          .toInt();
    }

    setState(() {
      _original = seeker;
      _isLoading = false;
    });

    if (seeker != null) _loadSkills();
  }

  Future<void> _loadSkills() async {
    setState(() {
      _isLoadingSkills = true;
      _skillsLoadError = null;
    });

    try {
      await _controller.loadSkills();
      if (!mounted) return;

      setState(() {
        // Saved skills that no longer exist are dropped here, so they
        // don't show up as selected.
        _selectedSkills
          ..clear()
          ..addAll(_controller.activeSkillsOf(_original!.skills));
        _isLoadingSkills = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingSkills = false;
        _skillsLoadError = 'تعذر تحميل المهارات. حاول مرة أخرى.';
      });
    }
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
    _cooldownNotifier.dispose();
    super.dispose();
  }

  String get _originalPhoneNineDigits {
    final phone = _original!.phone;
    return phone.startsWith('0') ? phone.substring(1) : phone;
  }

  int get _originalHours =>
      _original!.weeklyHours.clamp(1, FieldValidators.maxWeeklyHours).toInt();

  bool _sameItems(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);

  bool get _hasUnsavedChanges {
    if (_original == null) return false;
    final o = _original!;

    final originalSkills = _controller.activeSkillsOf(o.skills).toSet();
    final originalPeriod = o.timePeriod.isEmpty ? null : o.timePeriod;

    return _firstNameController.text.trim() != o.firstName ||
        _lastNameController.text.trim() != o.lastName ||
        _phoneController.text.trim() != _originalPhoneNineDigits ||
        !_sameItems(_selectedSkills, originalSkills) ||
        !_sameItems(_selectedDays, o.availableDays.toSet()) ||
        _selectedTimePeriod != originalPeriod ||
        _weeklyHours != _originalHours;
  }

  /// Saving is blocked until the skills list has loaded. Otherwise a
  /// failed load would look like "no skills" and wipe the Seeker's skills.
  bool get _canSave =>
      !_isSaving &&
      !_isLoadingSkills &&
      _skillsLoadError == null &&
      _controller.availableSkills.isNotEmpty;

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
      _skillsError = _controller.validateSkills(_selectedSkills);
      _availabilityError =
          _controller.validateAvailableDays(_selectedDays) ??
          _controller.validateTimePeriod(_selectedTimePeriod) ??
          _controller.validateWeeklyHours('$_weeklyHours');
    });

    if (_firstNameError != null ||
        _lastNameError != null ||
        _phoneError != null ||
        _skillsError != null ||
        _availabilityError != null) {
      return;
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
        skills: _selectedSkills.toList(),
        availableDays: SeekerEditAccountController.weekDays
            .where(_selectedDays.contains)
            .toList(),
        timePeriod: _selectedTimePeriod!,
        weeklyHours: _weeklyHours,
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

              if (error != null) {
                setSheetState(() {
                  isConfirming = false;
                  otpError = error;
                });
                return;
              }

              if (!sheetContext.mounted) return;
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
  // ---- Skills & availability rows (each opens its own page) ----

  /// «كتابة القصائد المخصصة +2» -- the first chosen skill and how many
  /// more, like the design.
  String get _skillsSummary {
    if (_isLoadingSkills) return 'جارٍ التحميل...';
    if (_skillsLoadError != null) return _skillsLoadError!;
    final names = _controller.availableSkills
        .where((s) => _selectedSkills.contains(s.id))
        .map((s) => s.nameAr)
        .toList();
    if (names.isEmpty) return 'اختر مهاراتك';
    return names.length == 1
        ? names.first
        : '${names.first} +${names.length - 1}';
  }

  /// «الأحد، الثلاثاء • مساءً • 10 ساعات».
  String get _availabilitySummary {
    final days = SeekerEditAccountController.weekDays
        .where(_selectedDays.contains)
        .join('، ');
    final parts = [
      if (days.isNotEmpty) days,
      ?_selectedTimePeriod,
      '$_weeklyHours ${_weeklyHours <= 10 && _weeklyHours >= 3 ? 'ساعات' : 'ساعة'}',
    ];
    return parts.join(' • ');
  }

  Future<void> _openSkillsPage() async {
    // The list hasn't loaded (or failed): try again instead of opening
    // an empty page.
    if (_isLoadingSkills) return;
    if (_skillsLoadError != null || _controller.availableSkills.isEmpty) {
      _loadSkills();
      return;
    }

    final selected = await Navigator.push<Set<String>>(
      context,
      MaterialPageRoute(
        builder: (_) => SeekerSkillsView(
          skills: _controller.availableSkills,
          selectedIds: _selectedSkills,
        ),
      ),
    );

    if (selected != null && mounted) {
      setState(() {
        _selectedSkills
          ..clear()
          ..addAll(selected);
        _skillsError = null;
      });
    }
  }

  Future<void> _openAvailabilityPage() async {
    final result = await Navigator.push<SeekerAvailability>(
      context,
      MaterialPageRoute(
        builder: (_) => SeekerAvailabilityView(
          initial: SeekerAvailability(
            days: _selectedDays,
            timePeriod: _selectedTimePeriod,
            weeklyHours: _weeklyHours,
          ),
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _selectedDays
          ..clear()
          ..addAll(result.days);
        _selectedTimePeriod = result.timePeriod;
        _weeklyHours = result.weeklyHours;
        _availabilityError = null;
      });
    }
  }

  /// A white card that holds rows which open their own pages -- same as
  /// the Provider's edit screen.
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

  /// A white card with the honey bar and a title.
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

  /// The save button in a white bar at the bottom.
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
          onPressed: _canSave ? _onSaveProfile : null,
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

                      _listCard(
                        rows: [
                          _linkRow(
                            icon: Icons.auto_awesome_outlined,
                            title: 'المهارات',
                            summary: _skillsSummary,
                            error: _skillsError,
                            onTap: _openSkillsPage,
                            divider: true,
                          ),
                          _linkRow(
                            icon: Icons.calendar_month_outlined,
                            title: 'التوفر',
                            summary: _availabilitySummary,
                            error: _availabilityError,
                            onTap: _openAvailabilityPage,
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
