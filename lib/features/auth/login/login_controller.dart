import 'package:firebase_auth/firebase_auth.dart';

import '../../../services/auth_service.dart';
import '../../../services/phone_index_service.dart';

/// Controller for the Login screen.
class LoginController {
  final AuthService _authService = AuthService();

  /// Attempts login. Returns null on success, or the real Arabic error
  /// message on failure (not a single hardcoded message regardless of
  /// what actually went wrong).
  Future<String?> login(String email, String password) async {
    try {
      await _authService.login(email.trim(), password);

      final role = await _authService.getUserRole();

      if (role == null) {
        return 'تعذر العثور على نوع الحساب';
      }

      // Accounts made before the phone index existed get listed on
      // their next login. Not awaited: login doesn't wait for it.
      PhoneIndexService().ensureForCurrentUser();

      return role;
    } on FirebaseAuthException catch (e) {
      return 'ERROR:${AuthService.messageForError(e)}';
    } catch (_) {
      return 'ERROR:حدث خطأ غير متوقع، حاولي مرة أخرى';
    }
  }
}
