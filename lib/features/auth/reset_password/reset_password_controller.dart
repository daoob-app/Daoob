import 'dart:async';

import '../../../services/auth_service.dart';

class ResetPasswordController {
  final AuthService _authService = AuthService();

  int resendCooldownSeconds = 0;
  Timer? _cooldownTimer;

  Future<bool> resetPassword({
    required String email,
    required void Function() onTick,
  }) async {
    if (email.isEmpty || resendCooldownSeconds > 0) return false;

    try {
      await _authService.resetPassword(email);
      _startCooldown(onTick);
      return true;
    } catch (e) {
      return false;
    }
  }

  void _startCooldown(void Function() onTick) {
    resendCooldownSeconds = 60;
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      resendCooldownSeconds--;
      if (resendCooldownSeconds <= 0) timer.cancel();
      onTick();
    });
  }

  void dispose() {
    _cooldownTimer?.cancel();
  }
}
