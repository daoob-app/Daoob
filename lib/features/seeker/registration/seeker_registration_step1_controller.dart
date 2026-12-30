import 'package:flutter/material.dart';

import '../models/seeker_registration_model.dart';

import '../../../core/validators/field_validators.dart';

/// Controller for Step 1 (Basic Info) of Seeker registration.
/// Owns the form's text controllers, validation, and date-of-birth picking.
///
/// Note: agreeing to the Daoob User Agreement is collected in Step 3
/// (right before the account is actually created), not here.
class SeekerRegistrationStep1Controller {
  final formKey = GlobalKey<FormState>();

  final firstNameController = TextEditingController();
  final lastNameController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  DateTime? dateOfBirth;
  bool dobError = false;
  bool obscurePassword = true;
  bool obscureConfirmPassword = true;

  /// Restricts date-of-birth selection to ages 18+, matching the Seeker
  /// eligibility requirement.
  Future<void> pickDateOfBirth(BuildContext context) async {
    final now = DateTime.now();
    final eighteenYearsAgo = DateTime(now.year - 18, now.month, now.day);

    final picked = await showDatePicker(
      context: context,
      initialDate: eighteenYearsAgo,
      firstDate: DateTime(now.year - 100),
      lastDate: eighteenYearsAgo,
      helpText: 'تاريخ الميلاد',
      cancelText: 'إلغاء',
      confirmText: 'تأكيد',
    );

    if (picked != null) {
      dateOfBirth = picked;
      dobError = false;
    }
  }

  String? validateFirstName(String? value) =>
      FieldValidators.validateFirstName(value);

  String? validateLastName(String? value) =>
      FieldValidators.validateLastName(value);

  String? validateEmail(String? value) => FieldValidators.validateEmail(value);

  String? validatePhone(String? value) => FieldValidators.validatePhone(value);

    String? validatePassword(String? value) =>
    FieldValidators.validatePassword(value);

    String? validateConfirmPassword(String? value) =>
    FieldValidators.validateConfirmPassword(value, passwordController.text);

  /// Validates everything (including date of birth, which has no
  /// TextFormField), and if valid, writes the collected values into
  /// [data]. Returns an error message to show, or null if it's safe to
  /// move to Step 2.
  bool validateAndCollect(SeekerRegistrationModel data) {
    final formOk = formKey.currentState!.validate();
    dobError = dateOfBirth == null;
    if (!formOk || dobError) return false;

    data.firstName = firstNameController.text.trim();
    data.lastName = lastNameController.text.trim();
    data.email = emailController.text.trim().toLowerCase();
    // The field holds 9 digits (the +966 prefix is display only), so the
    // leading 0 is added back before saving, keeping the stored format
    // identical to existing accounts.
    data.phone = '0${phoneController.text.trim()}';
    data.dateOfBirth = dateOfBirth;
    data.password = passwordController.text;

    return true;
  }

  void dispose() {
    firstNameController.dispose();
    lastNameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
  }
}
