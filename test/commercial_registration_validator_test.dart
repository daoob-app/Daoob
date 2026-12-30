import 'package:flutter_test/flutter_test.dart';

import 'package:daoob_app/core/validators/commercial_registration_validator.dart';

void main() {
  group('CommercialRegistrationValidator.isValid', () {
    test('accepts 10 digits starting with 1, 2 or 7', () {
      expect(CommercialRegistrationValidator.isValid('1010101010'), isTrue);
      expect(CommercialRegistrationValidator.isValid('2050123456'), isTrue);
      expect(CommercialRegistrationValidator.isValid('7123456789'), isTrue);
    });

    test('rejects other first digits, including 3', () {
      for (final first in ['0', '3', '4', '5', '6', '8', '9']) {
        expect(
          CommercialRegistrationValidator.isValid('${first}123456789'),
          isFalse,
          reason: 'starts with $first',
        );
      }
    });

    test('rejects the wrong length', () {
      expect(CommercialRegistrationValidator.isValid(''), isFalse);
      expect(CommercialRegistrationValidator.isValid('712345678'), isFalse);
      expect(CommercialRegistrationValidator.isValid('71234567890'), isFalse);
    });

    test('rejects spaces, letters and symbols', () {
      expect(CommercialRegistrationValidator.isValid('712345678 '), isFalse);
      expect(CommercialRegistrationValidator.isValid('712 3456789'), isFalse);
      expect(CommercialRegistrationValidator.isValid('712345678a'), isFalse);
      expect(CommercialRegistrationValidator.isValid('7123-56789'), isFalse);
      expect(CommercialRegistrationValidator.isValid('+712345678'), isFalse);
    });
  });

  group('checklist rules', () {
    test('hasTenDigits is independent of the first digit', () {
      expect(CommercialRegistrationValidator.hasTenDigits('3123456789'), isTrue);
      expect(CommercialRegistrationValidator.hasTenDigits('71234'), isFalse);
    });

    test('startsWithAllowedDigit is independent of the length', () {
      expect(
        CommercialRegistrationValidator.startsWithAllowedDigit('7'),
        isTrue,
      );
      expect(
        CommercialRegistrationValidator.startsWithAllowedDigit('3123456789'),
        isFalse,
      );
      expect(
        CommercialRegistrationValidator.startsWithAllowedDigit(''),
        isFalse,
      );
    });

    test('both checklist rules together equal isValid', () {
      for (final value in [
        '',
        '7',
        '71234',
        '7123456789',
        '3123456789',
        '2000000000',
        '712345678a',
      ]) {
        expect(
          CommercialRegistrationValidator.hasTenDigits(value) &&
              CommercialRegistrationValidator.startsWithAllowedDigit(value),
          CommercialRegistrationValidator.isValid(value),
          reason: value,
        );
      }
    });
  });

  group('validate', () {
    test('empty gives the required message', () {
      expect(
        CommercialRegistrationValidator.validate(''),
        CommercialRegistrationValidator.requiredMessage,
      );
    });

    test('invalid gives the invalid message', () {
      expect(
        CommercialRegistrationValidator.validate('3123456789'),
        CommercialRegistrationValidator.invalidMessage,
      );
    });

    test('valid gives null', () {
      expect(CommercialRegistrationValidator.validate('7123456789'), isNull);
    });
  });
}
