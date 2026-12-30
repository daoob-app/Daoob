/// Saudi IBAN checks for the bank account form.
///
/// A Saudi IBAN (the only kind a payout to a Saudi bank account takes) is
/// 24 characters:
///   SA | 2 check digits | 2-digit bank code | 18-digit account number
/// and passes the international mod-97 check, which catches a single
/// mistyped or swapped digit.
///
/// [checks] gives each rule separately, so the form can show a live
/// checklist while the IBAN is typed.
class IbanValidator {
  IbanValidator._();

  static const int length = 24;

  /// Bank codes (characters 5-6) of the banks licensed by SAMA to hold
  /// customer accounts. Codes not here (e.g. 01, the central bank itself)
  /// are refused.
  static const Map<String, String> banks = {
    '05': 'مصرف الإنماء',
    '10': 'البنك الأهلي السعودي',
    '15': 'بنك البلاد',
    '20': 'بنك الرياض',
    '30': 'البنك العربي الوطني',
    '45': 'البنك السعودي الأول',
    '50': 'البنك السعودي الأول (الأول سابقًا)',
    '55': 'البنك السعودي الفرنسي',
    '60': 'بنك الجزيرة',
    '65': 'البنك السعودي للاستثمار',
    '71': 'بنك البحرين الوطني',
    '75': 'بنك الكويت الوطني',
    '76': 'بنك مسقط',
    '80': 'مصرف الراجحي',
    '81': 'دويتشه بنك',
    '82': 'البنك الأهلي الباكستاني',
    '83': 'بنك الدولة الهندي',
    '84': 'بنك زراعات التركي',
    '86': 'جي بي مورغان',
    '87': 'البنك الصناعي والتجاري الصيني',
    '90': 'بنك الخليج الدولي',
    '95': 'بنك الإمارات دبي الوطني',
    '98': 'بي إن بي باريبا',
  };

  /// Upper case, no spaces or dashes, Arabic-Indic digits turned into
  /// Latin ones (people paste IBANs from banking apps in either).
  static String normalize(String input) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      final char = String.fromCharCode(rune);
      final a = arabic.indexOf(char);
      final p = persian.indexOf(char);
      if (a >= 0) {
        buffer.write(a);
      } else if (p >= 0) {
        buffer.write(p);
      } else if (RegExp(r'[A-Za-z0-9]').hasMatch(char)) {
        buffer.write(char.toUpperCase());
      }
    }
    return buffer.toString();
  }

  /// The 22 digits typed after the fixed «SA» box: Arabic digits
  /// turned into Latin ones, a pasted «SA» dropped, nothing else kept.
  static String digitsAfterSa(String input) {
    var value = normalize(input);
    if (value.startsWith('SA')) value = value.substring(2);
    return value.replaceAll(RegExp(r'[^0-9]'), '');
  }

  /// The full IBAN from the digits typed after «SA».
  static String fromDigits(String digits) => 'SA${digitsAfterSa(digits)}';

  /// The checklist under the field. «SA» is fixed and the field takes
  /// digits only, so only the length and the bank are shown; the
  /// check digits are checked on save (an error under the field).
  static List<IbanCheck> checks(String input) {
    final iban = normalize(input);
    final rightLength = iban.length == length;
    final knownBank =
        iban.length >= 6 && banks.containsKey(iban.substring(4, 6));

    return [
      IbanCheck('$length خانة', rightLength),
      IbanCheck(
        knownBank
            ? 'رمز البنك صحيح: ${banks[iban.substring(4, 6)]}'
            : 'رمز البنك صحيح',
        knownBank,
      ),
    ];
  }

  /// The Arabic reason [input] is not a valid Saudi IBAN, or null.
  static String? validate(String input) {
    final iban = normalize(input);
    if (iban.isEmpty) return 'رقم الآيبان مطلوب';
    if (!iban.startsWith('SA')) return 'الآيبان السعودي يبدأ بـ SA';
    if (!RegExp(r'^[0-9]*$').hasMatch(iban.substring(2))) {
      return 'بعد SA أرقام فقط';
    }
    if (iban.length != length) {
      return 'الآيبان السعودي $length خانة (SA ثم 22 رقمًا)';
    }
    if (!banks.containsKey(iban.substring(4, 6))) {
      return 'رمز البنك في الآيبان غير معروف، تأكد من الخانتين 5 و6';
    }
    if (!_mod97(iban)) {
      return 'رقم الآيبان غير صحيح، تأكد من نسخه كاملًا';
    }
    return null;
  }

  /// The bank's Arabic name, or '' while unknown.
  static String bankName(String input) {
    final iban = normalize(input);
    if (iban.length < 6) return '';
    return banks[iban.substring(4, 6)] ?? '';
  }

  static bool _mod97(String iban) {
    final rearranged = iban.substring(4) + iban.substring(0, 4);
    var remainder = 0;
    for (final unit in rearranged.codeUnits) {
      // Letters count as two digits: A = 10 ... Z = 35.
      final value = unit >= 65 ? unit - 55 : unit - 48;
      if (value >= 10) {
        remainder = (remainder * 100 + value) % 97;
      } else {
        remainder = (remainder * 10 + value) % 97;
      }
    }
    return remainder == 1;
  }
}

/// One rule of the IBAN checklist.
class IbanCheck {
  const IbanCheck(this.label, this.passed);

  final String label;
  final bool passed;
}
