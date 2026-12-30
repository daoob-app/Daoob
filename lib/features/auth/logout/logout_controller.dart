import '../../../services/auth_service.dart';

class LogoutController {
  final AuthService _authService = AuthService();

  Future<void> logout() async {
    await _authService.logout();
  }
}
