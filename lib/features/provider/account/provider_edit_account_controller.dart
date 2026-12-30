import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/validators/field_validators.dart';
import '../../../services/auth_service.dart';
import '../../../services/expertise_field_service.dart';
import '../../../services/phone_index_service.dart';
import '../../../services/provider_service.dart';
import '../models/provider_model.dart';
import '../../../services/opportunity_service.dart';

/// Controller for a Provider editing their own account. Same approach as
/// SeekerEditAccountController: validation comes from the shared
/// FieldValidators, a phone change needs a fresh OTP (Authentica), and
/// saving builds a new model that keeps everything that wasn't edited.
/// Password change lives on its own screen.
///
/// What each identity type can edit:
/// - company:      name, phone, company name, field of expertise, company bio
/// - expert:       name, phone, field of expertise, experience, background
/// - normalPerson: name, phone only
/// Email and identity type are never editable.
class ProviderEditAccountController {
  final AuthService _authService = AuthService();
  final ProviderService _providerService = ProviderService();
  final ExpertiseFieldService _fieldService = ExpertiseFieldService();
  final OpportunityService _opportunityService = OpportunityService();
  // Same limits as the registration screen.
  static const int maxBackgroundLength = 300;
  static const int maxExperienceYears = 50;

  int resendCooldownSeconds = 0;
  Timer? _cooldownTimer;
  String? _pendingPhoneE164;

  Future<ProviderModel?> loadProvider() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    return await _providerService.getProvider(user.uid);
  }

  Future<List<ExpertiseField>> loadExpertiseFields() {
    return _fieldService.getActiveFields();
  }

  // ---- Validation (shared rules, plus the Provider-only ones) ----

  String? validateFirstName(String? value) =>
      FieldValidators.validateFirstName(value);

  String? validateLastName(String? value) =>
      FieldValidators.validateLastName(value);

  String? validatePhone(String? value) => FieldValidators.validatePhone(value);

  String? validateCompanyName(String? value) =>
      FieldValidators.validateCompanyName(value);

  String? validateBackground(String? value, {required bool isCompany}) {
    final base = FieldValidators.validateBackground(
      value,
      isCompany: isCompany,
    );
    if (base != null) return base;

    if ((value ?? '').trim().length > maxBackgroundLength) {
      final label = isCompany ? 'النبذة' : 'الخلفية المهنية';
      return '$label يجب ألا تتجاوز $maxBackgroundLength حرف';
    }
    return null;
  }

  String? validateExperience(String? value) {
    final years = int.tryParse((value ?? '').trim());
    if (years == null) return 'أدخل عدد سنوات الخبرة';
    if (years > maxExperienceYears) {
      return 'الحد الأقصى $maxExperienceYears سنة';
    }
    return null;
  }

  String? validateField(String? selectedFieldId) {
    if (selectedFieldId == null) return 'الرجاء اختيار مجال الخبرة';
    return null;
  }

  // ---- Phone change (same Authentica flow as the Seeker edit screen) ----

  /// [nineDigitLocal] is the phone field's raw text (no leading 0).
  String _toInternationalFormat(String nineDigitLocal) => '+966$nineDigitLocal';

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

  // ---- Save ----

  /// Saves the edited profile. Only the fields that belong to the
  /// Provider's identity type are changed; everything else (email, date
  /// of birth, identity type, verification, rating, document) is copied
  /// from [original]. [fieldId] is the Firestore id of the chosen
  /// expertise field (ids are stored, names are only for display).
  Future<void> saveProfile({
    required ProviderModel original,
    required String firstName,
    required String lastName,
    required String newPhoneNineDigits,
    String? companyName,
    int? experience,
    String? professionalBackground,
    String? fieldId,
    String? crNumber,
  }) async {
    final isCompany = original.identityType == 'company';
    final isExpert = original.identityType == 'expert';
    final isNormal = original.identityType == 'normalPerson';

    final updated = ProviderModel(
      uid: original.uid,
      firstName: firstName.trim(),
      lastName: lastName.trim(),
      email: original.email,
      phone: '0$newPhoneNineDigits',
      dateOfBirth: original.dateOfBirth,
      identityType: original.identityType,
      experience: isExpert
          ? (experience ?? original.experience)
          : original.experience,
      professionalBackground: isNormal
          ? original.professionalBackground
          : (professionalBackground ?? original.professionalBackground).trim(),
      fieldsOfExpertise: (isNormal || fieldId == null)
          ? original.fieldsOfExpertise
          : [fieldId],
      companyName: isCompany
          ? (companyName ?? original.companyName).trim()
          : original.companyName,
      verificationDocumentBase64: original.verificationDocumentBase64,
      commercialRegistrationNumber: isCompany
          ? (crNumber ?? original.commercialRegistrationNumber)
          : original.commercialRegistrationNumber,
      // A changed CR number goes back to the Admin: the soft lock on
      // «إنشاء فرصة» applies again until it is approved.
      verificationStatus:
          (isCompany &&
              crNumber != null &&
              crNumber.trim() != (original.commercialRegistrationNumber ?? ''))
          ? 'pending'
          : original.verificationStatus,
      rating: original.rating,
      avatarAsset: original.avatarAsset,
    );
    await _providerService.updateProvider(updated);
  }

  /// True while the Provider has an opportunity that is open for applications
  /// (published and its deadline has not passed) or being worked on
  /// (inProgress). Used to refuse a CR number change. Returns null when the
  /// check could not be done (for example no connection).
  Future<bool?> hasActiveOpportunities() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    try {
      final opportunities = await _opportunityService.getProviderOpportunities(
        user.uid,
      );
      final now = DateTime.now();
      return opportunities.any(
        (o) =>
            o.status == 'inProgress' ||
            (o.status == 'published' && o.deadline.isAfter(now)),
      );
    } catch (_) {
      return null;
    }
  }

  void dispose() {
    _cooldownTimer?.cancel();
  }
}
