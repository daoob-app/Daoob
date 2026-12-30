import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import '../../../services/auth_service.dart';
import '../../../services/seeker_service.dart';
import '../models/seeker_model.dart';
import '../models/seeker_registration_model.dart';

/// Controller for Step 3 of Seeker registration: OTP phone verification
/// via Authentica (replaces Firebase's own phone auth).
///
/// Flow: Authentica sends and checks the code (it only confirms the
/// phone number is real). Once verified, the actual Firebase account
/// is created with email/password (same method Company/Expert use),
/// then the full SeekerModel is saved.
class SeekerRegistrationStep3Controller {
  final AuthService _authService = AuthService();
  final SeekerService _seekerService = SeekerService();

  bool codeWasSent = false;
  int resendCooldownSeconds = 0;
  Timer? _cooldownTimer;
  String? _verifiedPhoneNumber;

  String _toInternationalFormat(String localNumber) {
    final digitsOnly = localNumber.replaceAll(RegExp(r'\D'), '');
    return '+966${digitsOnly.substring(1)}';
  }

  Future<void> sendOtp({
    required SeekerRegistrationModel data,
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
  int _remainingCooldown(SeekerRegistrationModel data) {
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
    required SeekerRegistrationModel data,
  }) async {
    if (_verifiedPhoneNumber == null) {
      return 'حدث خطأ، الرجاء إعادة إرسال الرمز';
    }

    final verifyError = await _authService.verifyOtpViaAuthentica(
      phoneNumber: _verifiedPhoneNumber!,
      code: smsCode,
    );
    if (verifyError != null) return verifyError;

    try {
      final user = await _authService.createAccount(data.email, data.password);
      if (user == null) return 'تعذر إنشاء الحساب، حاول مرة أخرى';

      final seeker = SeekerModel(
        uid: user.uid,
        firstName: data.firstName,
        lastName: data.lastName,
        email: data.email,
        phone: data.phone,
        dateOfBirth: data.dateOfBirth!,
        skills: data.skills,
        availableDays: data.availableDays,
        timePeriod: data.timePeriod,
        weeklyHours: data.weeklyHours,
      );
      await _seekerService.saveSeeker(seeker);
      return null;
    } on FirebaseAuthException catch (e) {
      return AuthService.messageForError(e);
    } catch (_) {
      return 'حدث خطأ غير متوقع، حاول مرة أخرى';
    }
  }

  void dispose() {
    _cooldownTimer?.cancel();
  }
}
