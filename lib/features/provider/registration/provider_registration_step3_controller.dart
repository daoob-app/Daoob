import 'dart:async';

import '../../../core/validators/commercial_registration_validator.dart';
import '../../../services/auth_service.dart';
import '../../../services/provider_service.dart';
import '../../../services/cr_index_service.dart';
import '../models/provider_model.dart';
import '../models/provider_registration_model.dart';

/// Controller for Step 3 of Provider registration (all identity types):
/// OTP phone verification via Authentica.
///
/// Mirrors SeekerRegistrationStep3Controller -- same flow, same shared
/// AuthService -- but saves a ProviderModel instead. Normal Person is
/// saved as 'approved' (the phone OTP is their identity check); Company
/// and Expert are saved as 'pending' with their verification document,
/// and wait for the Admin's review.
class ProviderRegistrationStep3Controller {
  final AuthService _authService = AuthService();
  final ProviderService _providerService = ProviderService();

  bool codeWasSent = false;
  int resendCooldownSeconds = 0;
  Timer? _cooldownTimer;
  String? _verifiedPhoneNumber;

  String _toInternationalFormat(String localNumber) {
    final digitsOnly = localNumber.replaceAll(RegExp(r'\D'), '');
    return '+966${digitsOnly.substring(1)}';
  }

  Future<void> sendOtp({
    required ProviderRegistrationModel data,
    required void Function(String error) onError,
    required void Function(String message) onCooldown,
    required void Function() onCodeSent,
    required void Function() onTick,
  }) async {
    final phoneNumber = _toInternationalFormat(data.phone);

    // A code was sent less than 60s ago in this signup (e.g. the user went
    // back from Step 3 and returned).
    final remaining = _remainingCooldown(data);
    if (remaining > 0) {
      _startResendCooldown(onTick, remaining);
      if (data.otpSentToPhone == phoneNumber) {
        // Same number: the code already sent is still valid.
        _verifiedPhoneNumber = phoneNumber;
        codeWasSent = true;
        onCodeSent();
      } else {
        onCooldown('يمكنك طلب رمز للرقم الجديد بعد انتهاء العداد');
      }
      return;
    }

    final error = await _authService.sendOtpViaAuthentica(phoneNumber);

    if (error != null) {
      onError(error);
      return;
    }

    _verifiedPhoneNumber = phoneNumber;
    codeWasSent = true;
    data.otpSentToPhone = phoneNumber;
    data.otpSentAt = DateTime.now();
    _startResendCooldown(onTick, _cooldownSeconds);
    onCodeSent();
  }

  static const int _cooldownSeconds = 60;

  /// Seconds left before a new code may be requested, based on when the
  /// last code was sent in this signup (0 if none, or if it's over).
  int _remainingCooldown(ProviderRegistrationModel data) {
    final sentAt = data.otpSentAt;
    if (sentAt == null) return 0;
    final passed = DateTime.now().difference(sentAt).inSeconds;
    return passed >= _cooldownSeconds ? 0 : _cooldownSeconds - passed;
  }

  void _startResendCooldown(void Function() onTick, int seconds) {
    resendCooldownSeconds = seconds;
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      resendCooldownSeconds--;
      if (resendCooldownSeconds <= 0) timer.cancel();
      onTick();
    });
  }

  Future<String?> confirmOtpAndCreateAccount({
    required String smsCode,
    required ProviderRegistrationModel data,
  }) async {
    if (_verifiedPhoneNumber == null) {
      return 'حدث خطأ، الرجاء إعادة إرسال الرمز';
    }

    // Last check before anything is created: a Company must carry a
    // valid CR number (same rule as Step 2's checklist).
    if (data.identityType == 'company' &&
        !CommercialRegistrationValidator.isValid(
          data.commercialRegistrationNumber ?? '',
        )) {
      return 'رقم السجل التجاري غير صالح، الرجاء الرجوع وتصحيحه';
    }

    if (data.identityType == 'company') {
      try {
        if (await CrIndexService().isTaken(
          data.commercialRegistrationNumber ?? '',
        )) {
          return CrIndexService.takenMessage;
        }
      } catch (_) {
        return 'تعذر التحقق من رقم السجل التجاري، تحقق من الاتصال وأعد المحاولة';
      }
    }

    final verifyError = await _authService.verifyOtpViaAuthentica(
      phoneNumber: _verifiedPhoneNumber!,
      code: smsCode,
    );
    if (verifyError != null) return verifyError;

    try {
      final user = await _authService.createAccount(data.email, data.password);
      if (user == null) return 'تعذر إنشاء الحساب، حاول مرة أخرى';

      final provider = ProviderModel(
        uid: user.uid,
        firstName: data.firstName,
        lastName: data.lastName,
        email: data.email,
        phone: data.phone,
        dateOfBirth: data.dateOfBirth!,
        identityType: data.identityType,
        experience: data.experience,
        professionalBackground: data.professionalBackground,
        fieldsOfExpertise: data.fieldsOfExpertise,
        companyName: data.companyName,
        verificationDocumentBase64: data.verificationDocumentBase64,
        commercialRegistrationNumber: data.identityType == 'company'
            ? data.commercialRegistrationNumber
            : null,
        verificationStatus: data.identityType == 'normalPerson'
            ? 'approved'
            : 'pending',
      );
      await _providerService.saveProvider(provider);
      return null;
    } on CrNumberTakenException {
      return CrIndexService.takenMessage;
    } catch (_) {
      return 'حدث خطأ غير متوقع، حاول مرة أخرى';
    }
  }

  void dispose() {
    _cooldownTimer?.cancel();
  }
}
