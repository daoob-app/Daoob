/// Rules for a Company's Commercial Registration (CR) number, kept as
/// small pure functions so they can be unit-tested and shared: the
/// registration screen, its live checklist (CrNumberValidationIndicator),
/// the save step and the Admin review all use these same checks.
///
/// A valid CR number is exactly 10 digits and starts with 7:
/// ^7[0-9]{9}$. It is always handled as a String, never an int: a
/// leading digit must never be lost and no arithmetic is ever done on
/// it.
class CommercialRegistrationValidator {
  CommercialRegistrationValidator._();

  static const int length = 10;

  static const String firstDigit = '7';

  static final RegExp _pattern = RegExp(r'^7[0-9]{9}$');
  static final RegExp _tenDigits = RegExp(r'^[0-9]{10}$');

  static const String requiredMessage = 'الرجاء إدخال رقم السجل التجاري';
  static const String invalidMessage =
      'رقم السجل التجاري يجب أن يتكون من 10 أرقام ويبدأ بالرقم 7';

  /// Checklist line «يتكون من 10 أرقام»: exactly 10 digits, digits only.
  static bool hasTenDigits(String value) => _tenDigits.hasMatch(value);

  /// Checklist line «يبدأ بالرقم 7».
  static bool startsWithAllowedDigit(String value) =>
      value.isNotEmpty && value[0] == firstDigit;

  /// The full rule: ^7[0-9]{9}$.
  static bool isValid(String value) => _pattern.hasMatch(value);

  /// Null when valid, otherwise the Arabic message to show.
  static String? validate(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return requiredMessage;
    if (!isValid(trimmed)) return invalidMessage;
    return null;
  }
}
