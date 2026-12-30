import '../widgets/phone_validation_indicator.dart';
import '../widgets/password_strength_indicator.dart';

/// Shared field-validation rules, used by registration (Seeker + Provider)
/// and, later, by account editing -- so the rules and their Arabic
/// messages live in exactly one place instead of being copy-pasted
/// across controllers.
class FieldValidators {
  FieldValidators._();

  /// Generic "required, and not just spaces" check, reused by any field
  /// that only needs that (names, company name, background).
  static String? validateRequiredText(
    String? value, {
    required String emptyMessage,
    required String spacesOnlyMessage,
  }) {
    if (value == null || value.isEmpty) return emptyMessage;
    if (value.trim().isEmpty) return spacesOnlyMessage;
    return null;
  }

  /// Shortest and longest first or last name accepted (characters,
  /// after trimming).
  static const int minNameLength = 2;
  static const int maxNameLength = 30;

  /// Arabic letters and Latin letters, with spaces between words.
  /// No digits (Arabic-Indic digits included) and no symbols.
  static final RegExp _lettersAndSpaces = RegExp(r'^[\u0621-\u064Aa-zA-Z ]+$');

  /// Shared rules for first and last names: required, not only spaces,
  /// letters only, and not longer than [maxNameLength].
  static String? validateName(String? value, {required String label}) {
    if (value == null || value.isEmpty) return '$label مطلوب';
    final trimmed = value.trim();
    if (trimmed.isEmpty) return '$label لا يمكن أن يحتوي على مسافات فقط';
    if (!_lettersAndSpaces.hasMatch(trimmed)) {
      return '$label يجب أن يحتوي على أحرف فقط';
    }
    if (trimmed.length < minNameLength) {
      return '$label يجب أن يتكون من حرفين على الأقل';
    }
    if (trimmed.length > maxNameLength) {
      return '$label يجب ألا يتجاوز $maxNameLength حرفًا';
    }
    return null;
  }

  static String? validateFirstName(String? value) =>
      validateName(value, label: 'الاسم الأول');

  static String? validateLastName(String? value) =>
      validateName(value, label: 'اسم العائلة');

  static String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'البريد الإلكتروني مطلوب';
    }

    final email = value.trim().toLowerCase();
    final emailRegex = RegExp(r'^[\w\.\-]+@([\w\-]+\.)+[\w\-]{2,}$');

    if (!emailRegex.hasMatch(email)) {
      return 'البريد الإلكتروني لا يحقق جميع الشروط ';
    }

    const validDomains = {
      'gmail.com',
      'outlook.com',
      'hotmail.com',
      'live.com',
      'yahoo.com',
      'icloud.com',
      'me.com',
      'msn.com',
      'proton.me',
      'protonmail.com',
      'aol.com',
      'daoob.com',
    };

    final domain = email.split('@').last;

    if (!validDomains.contains(domain)) {
      return 'الرجاء ادخال نطاق صحيح للبريد الإلكتروني';
    }

    return null;
  }

  static String? validatePhone(String? value) {
    if (value == null || value.trim().isEmpty) return 'رقم الجوال مطلوب';
    if (!PhoneValidationIndicator(phone: value.trim()).isValid) {
      return 'رقم الجوال لا يحقق جميع الشروط  ';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'كلمة المرور مطلوبة';
    final strength = PasswordStrengthIndicator(password: value);
    if (!strength.isValid) {
      return 'كلمة المرور لا تحقق جميع الشروط  ';
    }
    return null;
  }

  static String? validateConfirmPassword(String? value, String original) {
    if (value == null || value.isEmpty) {
      return 'تأكيد كلمة المرور مطلوبة';
    }
    if (value != original) {
      return 'كلمتا المرور غير متطابقتين';
    }
    return null;
  }

  /// Just a "not empty" check -- used for the CURRENT password field
  /// when re-authenticating (e.g. before changing the password), where
  /// the real correctness check happens against Firebase, not here.
  static String? validateCurrentPassword(String? value) {
    if (value == null || value.isEmpty) return 'كلمة المرور الحالية مطلوبة';
    return null;
  }

  static String? validateDateOfBirth(DateTime? value) {
    if (value == null) return 'تاريخ الميلاد مطلوب';
    return null;
  }
    // ---- Seeker skills & availability (registration step 2 + edit) ----

  /// Same limit as the weekly-hours stepper in registration.
  static const int maxWeeklyHours = 40;

  static String? validateSkills(Iterable<String> selectedSkills) {
    if (selectedSkills.isEmpty) return 'الرجاء اختيار مهارة واحدة على الأقل';
    return null;
  }

  static String? validateAvailableDays(Iterable<String> selectedDays) {
    if (selectedDays.isEmpty) return 'الرجاء اختيار يوم واحد على الأقل';
    return null;
  }

  static String? validateTimePeriod(String? selectedPeriod) {
    if (selectedPeriod == null) return 'الرجاء اختيار الفترة المفضلة';
    return null;
  }

  /// [value] is the raw text of the hours field.
  static String? validateWeeklyHours(String? value) {
    final hours = int.tryParse((value ?? '').trim());
    if (hours == null) return 'أدخل عدد الساعات';
    if (hours < 1) return 'الحد الأدنى ساعة واحدة';
    if (hours > maxWeeklyHours) return 'الحد الأقصى $maxWeeklyHours ساعة';
    return null;
  }

  /// Used by registration step 2 and the Provider's edit screen, each
  /// with a counter under the field (same as the background counter).
  static const int maxCompanyNameLength = 50;

  static const String companyNameTooLongMessage =
      'اسم الشركة يجب ألا يتجاوز $maxCompanyNameLength حرفًا';

  static String? validateCompanyName(String? value) {
    final base = validateRequiredText(
      value,
      emptyMessage: 'الرجاء إدخال اسم الشركة',
      spacesOnlyMessage: 'اسم الشركة لا يمكن أن يحتوي على مسافات فقط',
    );
    if (base != null) return base;
    if ((value ?? '').trim().length > maxCompanyNameLength) {
      return companyNameTooLongMessage;
    }
    return null;
  }

  static String? validateBackground(String? value, {required bool isCompany}) {
    final label = isCompany ? 'نبذة عن الشركة' : 'الخلفية المهنية';
    return validateRequiredText(
      value,
      emptyMessage: 'الرجاء إدخال $label',
      spacesOnlyMessage: '$label لا يمكن أن يحتوي على مسافات فقط',
    );
  }
}