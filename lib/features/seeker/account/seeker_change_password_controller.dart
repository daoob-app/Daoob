import '../../../core/validators/field_validators.dart';
import '../../../services/auth_service.dart';

/// Controller for the standalone "Change Password" screen, reached from
/// a tappable row on SeekerEditAccountView -- kept separate from
/// profile editing since it needs re-authentication, not just a
/// Firestore write.
class SeekerChangePasswordController {
  final AuthService _authService = AuthService();

  String? validateCurrentPassword(String? value) =>
      FieldValidators.validateCurrentPassword(value);

  String? validateNewPassword(String? value) =>
      FieldValidators.validatePassword(value);

  String? validateConfirmNewPassword(String? value, String original) =>
      FieldValidators.validateConfirmPassword(value, original);

  /// Re-authenticates with [currentPassword] then sets [newPassword].
  /// Returns null on success, or an Arabic error message on failure.
  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    return _authService.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }
}