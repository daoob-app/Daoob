import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/validators/field_validators.dart';
import '../../../services/auth_service.dart';
import '../../../services/phone_index_service.dart';
import '../../../services/seeker_service.dart';
import '../models/seeker_model.dart';
import '../../../services/skill_service.dart';

/// Controller for a Seeker editing their own first/last name and phone.
/// Phone changes require a fresh OTP -- same Authentica flow used by
/// registration Step 3. Password change lives in its own controller
/// (SeekerChangePasswordController), reached from its own screen.
class SeekerEditAccountController {
  final AuthService _authService = AuthService();
  final SeekerService _seekerService = SeekerService();

  int resendCooldownSeconds = 0;
  Timer? _cooldownTimer;
  String? _pendingPhoneE164;

  // ---- Skills & availability ----

  final SkillService _skillService = SkillService();

  /// The active skills a Seeker can pick from (same Firestore list as
  /// registration).
  List<SeekerSkill> availableSkills = [];

  Future<void> loadSkills() async {
    availableSkills = await _skillService.getActiveSkills();
  }

  /// The saved skills as ids of the active list. Accepts ids and the
  /// Arabic names older accounts stored, so saving the form also moves
  /// an old account over to ids. A skill that was removed can't be shown
  /// as a chip, so it is dropped.
  List<String> activeSkillsOf(Iterable<String> saved) {
    final activeIds = availableSkills.map((s) => s.id).toSet();
    final idByName = {
      for (final skill in availableSkills) skill.nameAr.trim(): skill.id,
    };
    final seen = <String>{};
    return saved
        .map((value) => activeIds.contains(value) ? value : idByName[value.trim()])
        .whereType<String>()
        .where(seen.add)
        .toList();
  }

  // Same options as registration step 2. Copied for now; they can move
  // to one shared place when registration is switched to the shared rules.
  static const List<String> weekDays = [
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
  ];

  static const List<String> timePeriods = ['صباحًا', 'بعد الظهر', 'مساءً'];

  // Same hour ranges as the registration view's placeholders.
  // Hours in Western digits (0-9), wrapped in a left-to-right isolate
  // (\u2066 ... \u2069) so "8:00 - 12:00" keeps its order inside the
  // Arabic chip label. Display only -- the stored value is the period
  // name (صباحًا / بعد الظهر / مساءً), which is unchanged.
  static const Map<String, String> timePeriodHours = {
    'صباحًا': '\u20668:00 - 12:00\u2069',
    'بعد الظهر': '\u206612:00 - 5:00\u2069',
    'مساءً': '\u20665:00 - 9:00\u2069',
  };

  Future<SeekerModel?> loadSeeker() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    return await _seekerService.getSeeker(user.uid);
  }

  String? validateFirstName(String? value) =>
      FieldValidators.validateFirstName(value);

  String? validateLastName(String? value) =>
      FieldValidators.validateLastName(value);

  String? validatePhone(String? value) => FieldValidators.validatePhone(value);

  String? validateSkills(Iterable<String> selected) =>
      FieldValidators.validateSkills(selected);

  String? validateAvailableDays(Iterable<String> days) =>
      FieldValidators.validateAvailableDays(days);

  String? validateTimePeriod(String? period) =>
      FieldValidators.validateTimePeriod(period);

  String? validateWeeklyHours(String? value) =>
      FieldValidators.validateWeeklyHours(value);

  /// [nineDigitLocal] is the phone field's raw text (no leading 0 --
  /// same 9-digit display convention used by registration).
  String _toInternationalFormat(String nineDigitLocal) => '+966$nineDigitLocal';

  /// Sends an OTP to the NEW phone number. Mirrors
  /// SeekerRegistrationStep3Controller.sendOtp exactly, just targeting
  /// the edited number instead of the one collected at signup.
    Future<void> sendPhoneChangeOtp({
    required String newPhoneNineDigits,
    required void Function(String error) onError,
    required void Function(String message) onCooldown,
    required void Function() onCodeSent,
    required void Function() onTick,
  }) async {
    final phoneE164 = _toInternationalFormat(newPhoneNineDigits);

    if (resendCooldownSeconds > 0) {
      if (phoneE164 == _pendingPhoneE164) {
        // نفس الرقم: الرمز المرسل للحين صالح، نرجّعها للورقة
        onCodeSent();
      } else {
        onCooldown('يمكنك طلب رمز لرقم جديد بعد $resendCooldownSeconds ثانية');
      }
      return;
    }

    // One number = one account: no code is sent to a number another
    // account already uses (this account's own number is fine).
    final taken = await PhoneIndexService().isTaken(
      newPhoneNineDigits,
      exceptUid: FirebaseAuth.instance.currentUser?.uid,
    );
    if (taken) {
      onError(PhoneIndexService.takenMessage);
      return;
    }

    final error = await _authService.sendOtpViaAuthentica(phoneE164);
    if (error != null) {
      onError(error);
      return;
    }

    _pendingPhoneE164 = phoneE164;
    _startResendCooldown(onTick);
    onCodeSent();
  }

  void _startResendCooldown(void Function() onTick) {
    resendCooldownSeconds = 60;
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      resendCooldownSeconds--;
      if (resendCooldownSeconds <= 0) timer.cancel();
      onTick();
    });
  }

  Future<String?> verifyPhoneChangeOtp(String smsCode) async {
    if (_pendingPhoneE164 == null) {
      return 'حدث خطأ، الرجاء إعادة إرسال الرمز';
    }
    return await _authService.verifyOtpViaAuthentica(
      phoneNumber: _pendingPhoneE164!,
      code: smsCode,
    );
  }


  /// Saves the (possibly) updated name, phone, skills and availability.
  /// [newPhoneNineDigits] should already be OTP-verified by the caller
  /// if it's different from the original phone.
  Future<void> saveProfile({
    required SeekerModel original,
    required String firstName,
    required String lastName,
    required String newPhoneNineDigits,
    required List<String> skills,
    required List<String> availableDays,
    required String timePeriod,
    required int weeklyHours,
  }) async {
    final updated = SeekerModel(
      uid: original.uid,
      firstName: firstName.trim(),
      lastName: lastName.trim(),
      email: original.email,
      phone: '0$newPhoneNineDigits',
      dateOfBirth: original.dateOfBirth,
      skills: activeSkillsOf(skills),
      availableDays: availableDays,
      timePeriod: timePeriod,
      weeklyHours: weeklyHours,
      portfolio: original.portfolio,
      rating: original.rating,
      avatarAsset: original.avatarAsset,
    );
    await _seekerService.updateSeeker(updated);
  }

  void dispose() {
    _cooldownTimer?.cancel();
  }
}