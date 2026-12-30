import 'package:uuid/uuid.dart';

/// Thrown with a ready-to-show Arabic message, so controllers never need
/// to know about Moyasar or Firebase error types.
class PaymentException implements Exception {
  const PaymentException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Every sentence the payment feature can show. They live here, in one
/// block, so the wording is written by us and reviewed in one place --
/// an error string from Moyasar must never reach a screen.
class PaymentMessages {
  PaymentMessages._();

  // -- Why a card payment did not go through --
  static const String cardDeclined =
      'تم رفض البطاقة، يرجى استخدام بطاقة أخرى';
  static const String insufficientFunds = 'الرصيد في البطاقة غير كافٍ';
  static const String authenticationFailed =
      'لم يكتمل التحقق من البنك، يرجى المحاولة مرة أخرى';
  static const String invalidCardDetails =
      'بيانات البطاقة غير صحيحة، يرجى مراجعتها';
  static const String paymentCanceled =
      'تم إلغاء عملية الدفع ولم يتم قبول أي متقدم';
  static const String paymentFailed =
      'تعذر إتمام الدفع، يرجى المحاولة مرة أخرى';

  // -- Failures that can happen in any call --
  static const String noConnection =
      'تعذر الاتصال بالخادم، يرجى التحقق من الاتصال بالإنترنت';
  static const String slowConnection =
      'استغرق الاتصال وقتًا طويلًا، يرجى المحاولة مرة أخرى';
  static const String unexpectedError =
      'حدث خطأ غير متوقع، يرجى المحاولة مرة أخرى';
  static const String noPermission = 'لا توجد صلاحية لتنفيذ هذا الإجراء';
  static const String sessionExpired =
      'انتهت الجلسة، يرجى تسجيل الدخول مرة أخرى';
  static const String paymentSettingsMissing =
      'إعدادات الدفع غير متوفرة حاليًا، يرجى التواصل مع الدعم';

  /// Moyasar refused the secret key (401/403): it is wrong, revoked, or
  /// from another Moyasar account than the publishable key.
  static const String paymentKeyRejected =
      'رفض ميسر مفتاح الدفع، يرجى التواصل مع الدعم';

  // -- Why a payment action was refused --
  static const String paymentNotFound = 'لم يتم العثور على عملية الدفع';
  static const String alreadyPaid = 'تم دفع قيمة هذه الفرصة مسبقًا';
  static const String notYourPayment =
      'لا يمكن تنفيذ هذا الإجراء على عملية دفع تخص حسابًا آخر';
  static const String invalidAmount = 'مبلغ الفرصة غير صالح للدفع';

  // -- Refunds --
  static const String refundFailed =
      'تعذر إرجاع المبلغ، يرجى المحاولة لاحقًا';
  static const String refundNotAllowed =
      'لا يمكن استرجاع المبلغ بعد اعتماد العمل';
  static const String refundDone = 'تم إرجاع المبلغ إلى وسيلة الدفع الأصلية';
}

/// Small helpers shared by every part of the payment feature.
class PaymentHelpers {
  PaymentHelpers._();

  /// Riyals to halalas, as Moyasar expects (800 SAR -> 80000).
  /// Rounded, because 19.99 * 100 is 1998.9999... in a double.
  static int toHalalas(double sar) => (sar * 100).round();

  /// Halalas to a readable riyal amount: 80000 -> 800, 1999 -> 19.99.
  static String formatSar(int halalas) {
    if (halalas % 100 == 0) return '${halalas ~/ 100}';
    return (halalas / 100).toStringAsFixed(2);
  }

  /// A new unique id (UUID v4) for one payment attempt. Moyasar refuses
  /// to use the same id for a different payment, so every retry after a
  /// failed card gets a new one.
  static String newGivenId() => const Uuid().v4();

  /// The Arabic message for an error thrown by the Moyasar card form.
  /// Matched by the error's type name so this file does not depend on
  /// the package's classes. Checked against the real errors in step 9.
  static String messageForSdkError(Object error) {
    final name = error.runtimeType.toString().toLowerCase();

    if (name.contains('canceled') || name.contains('cancelled')) {
      return PaymentMessages.paymentCanceled;
    }
    if (name.contains('validation')) {
      return PaymentMessages.invalidCardDetails;
    }
    if (name.contains('network')) {
      return PaymentMessages.noConnection;
    }
    if (name.contains('timeout')) {
      return PaymentMessages.slowConnection;
    }
    return PaymentMessages.paymentFailed;
  }

  /// The Arabic message for a payment Moyasar answered with 'failed',
  /// from the reason text it sends back. Unknown reasons get the
  /// general message.
  static String messageForFailure(String? reason) {
    final text = (reason ?? '').toLowerCase();

    if (text.contains('insufficient')) {
      return PaymentMessages.insufficientFunds;
    }
    if (text.contains('declin')) {
      return PaymentMessages.cardDeclined;
    }
    if (text.contains('3d') ||
        text.contains('authentic') ||
        text.contains('secure')) {
      return PaymentMessages.authenticationFailed;
    }
    if (text.contains('expired') ||
        text.contains('cvc') ||
        text.contains('cvv') ||
        text.contains('invalid')) {
      return PaymentMessages.invalidCardDetails;
    }
    return PaymentMessages.paymentFailed;
  }
}