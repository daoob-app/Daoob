import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/validators/iban_validator.dart';
import '../core/validators/saudi_cities.dart';
import '../features/payments/payment_helpers.dart';
import '../features/payments/wallet_model.dart';

/// The Arabic sentences of the wallet, in one place.
class WalletMessages {
  WalletMessages._();

  static String belowMinimum(int leftHalalas) =>
      'الحد الأدنى للتحويل ${PaymentHelpers.formatSar(WalletService.minimumWithdrawal)} '
      'ريال. يتبقّى ${PaymentHelpers.formatSar(leftHalalas)} ريال للوصول إليه.';
  static const String amountTooHigh = 'المبلغ أكبر من رصيدك المتاح';
  static const String amountInvalid = 'أدخل مبلغًا صحيحًا';
  static const String accountMissing = 'أضف بيانات حسابك البنكي أولًا';

  static const String nameRequired = 'اكتب اسم صاحب الحساب';
  static const String nameEnglishOnly =
      'اكتب الاسم بالأحرف الإنجليزية كما هو في البنك';
  static const String bothNamesRequired = 'الاسم الأول والأخير مطلوبان';
  static const String cityRequired = 'اختر المدينة من القائمة';
  static const String mobileInvalid = 'رقم الجوال يبدأ بـ 05 ويتكون من 10 أرقام';

  static const String transferSentTitle = 'تم إرسال طلب التحويل';
  static String transferSentBody(DateTime expectedBy) =>
      'ستصلك الحوالة إلى حسابك البنكي خلال ${WalletService.transferWorkingDays} '
      'أيام عمل، بحلول ${WalletService.formatDay(expectedBy)}.';
  static const String accountSaved = 'تم حفظ بيانات الحساب البنكي';

  static const String noConnection =
      'تعذر الاتصال بالخادم، يرجى التحقق من الاتصال بالإنترنت';
  static const String slowConnection = 'الاتصال بطيء، يرجى المحاولة مرة أخرى';
  static const String noPermission = 'لا توجد صلاحية لتنفيذ هذا الإجراء';
  static const String sessionExpired =
      'انتهت الجلسة، يرجى تسجيل الدخول مرة أخرى';
  static const String unexpected = 'حدث خطأ غير متوقع، يرجى المحاولة مرة أخرى';
}

class WalletException implements Exception {
  const WalletException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The Seeker's wallet: the balance and its history, the saved bank
/// account, and transfers to it.
///
/// In this version a transfer is shown, not performed (no Admin step):
/// the request takes the amount out of the balance in one transaction
/// with its record and its history line, and the Seeker is told it
/// arrives within [transferWorkingDays] working days.
class WalletService {
  WalletService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static const Duration _timeout = Duration(seconds: 15);

  /// The smallest transfer, in halalas (50 SAR). Also in the rules.
  static const int minimumWithdrawal = 5000;

  /// Working days a transfer takes to arrive (shown to the Seeker).
  static const int transferWorkingDays = 3;

  static const String _withdrawals = 'withdrawals';

  DocumentReference<Map<String, dynamic>> _walletRef(String uid) =>
      _firestore.collection('wallets').doc(uid);

  /// [transferWorkingDays] working days after [from]. Saudi working
  /// days: Sunday to Thursday (Friday and Saturday are skipped).
  static DateTime expectedArrival(DateTime from) {
    var day = DateTime(from.year, from.month, from.day);
    var left = transferWorkingDays;
    while (left > 0) {
      day = day.add(const Duration(days: 1));
      if (day.weekday != DateTime.friday && day.weekday != DateTime.saturday) {
        left--;
      }
    }
    return day;
  }

  /// «الأحد 8/11/2026».
  static String formatDay(DateTime day) {
    const names = [
      'الإثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    return '${names[day.weekday - 1]} ${day.day}/${day.month}/${day.year}';
  }

  /// The balance, live. Zero while no payment was ever released.
  Stream<WalletModel> watchMyWallet() {
    final uid = _requireUid();
    return _walletRef(uid).snapshots().map((snapshot) {
      final data = snapshot.data();
      return data == null
          ? WalletModel.empty(uid)
          : WalletModel.fromMap(data, uid);
    });
  }

  /// The history, newest first, live. Sorted here on the device, so no
  /// composite index is needed in Firestore.
  Stream<List<WalletTransaction>> watchMyTransactions() {
    final uid = _requireUid();
    return _walletRef(uid).collection('transactions').snapshots().map((
      snapshot,
    ) {
      final list = snapshot.docs
          .map((doc) => WalletTransaction.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) {
        final aTime = a.createdAt ?? DateTime.now();
        final bTime = b.createdAt ?? DateTime.now();
        return bTime.compareTo(aTime);
      });
      return list;
    });
  }

  /// The saved bank account, or null on the first withdrawal.
  Future<PayoutAccount?> getPayoutAccount() {
    return _guard(() async {
      final uid = _requireUid();
      final snapshot = await _firestore
          .collection(PayoutAccount.collection)
          .doc(uid)
          .get()
          .timeout(_timeout);
      final data = snapshot.data();
      return data == null ? null : PayoutAccount.fromMap(data);
    });
  }

  /// The mobile number on the account, to fill the form with.
  Future<String> getAccountMobile() async {
    try {
      final uid = _requireUid();
      final snapshot = await _firestore
          .collection('users')
          .doc(uid)
          .get()
          .timeout(_timeout);
      final phone = snapshot.data()?['phone'];
      return phone is String ? phone : '';
    } catch (_) {
      return '';
    }
  }

  // ---------------------------------------------------------------
  // The bank account form
  // ---------------------------------------------------------------

  /// The beneficiary's name, checked the way Moyasar checks the name on
  /// its own card form (moyasar 3.0.6, CardUtils.validateName): English
  /// letters, dots and spaces only, first and last name both present --
  /// the same shape as the name in Moyasar's payout example
  /// ("Faisal Alghurayri").
  static String? validateAccountName(String value) {
    final text = value.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (text.isEmpty) return WalletMessages.nameRequired;
    if (!RegExp(r'^[a-zA-Z. ]+$').hasMatch(text) || text.length > 70) {
      return WalletMessages.nameEnglishOnly;
    }
    if (text.split(' ').length < 2) return WalletMessages.bothNamesRequired;
    return null;
  }

  static String? validateCity(String value) =>
      SaudiCities.isValid(value) ? null : WalletMessages.cityRequired;

  static String? validateMobile(String value) {
    final phone = IbanValidator.normalize(value);
    return RegExp(r'^05[0-9]{8}$').hasMatch(phone)
        ? null
        : WalletMessages.mobileInvalid;
  }

  /// Field -> Arabic error (empty when everything is valid).
  static Map<String, String> validateAccount({
    required String iban,
    required String accountName,
    required String city,
    required String mobile,
  }) {
    final errors = <String, String>{};
    final ibanError = IbanValidator.validate(iban);
    if (ibanError != null) errors['iban'] = ibanError;
    final nameError = validateAccountName(accountName);
    if (nameError != null) errors['accountName'] = nameError;
    final cityError = validateCity(city);
    if (cityError != null) errors['city'] = cityError;
    final mobileError = validateMobile(mobile);
    if (mobileError != null) errors['mobile'] = mobileError;
    return errors;
  }

  /// Saves (or replaces) the default bank account.
  Future<PayoutAccount> savePayoutAccount({
    required String iban,
    required String accountName,
    required String city,
    required String mobile,
  }) {
    return _guard(() async {
      final uid = _requireUid();
      final errors = validateAccount(
        iban: iban,
        accountName: accountName,
        city: city,
        mobile: mobile,
      );
      if (errors.isNotEmpty) throw WalletException(errors.values.first);

      final normalized = IbanValidator.normalize(iban);
      final account = PayoutAccount(
        iban: normalized,
        accountName: accountName.trim().replaceAll(RegExp(r'\s+'), ' '),
        bankName: IbanValidator.bankName(normalized),
        city: city.trim(),
        mobile: IbanValidator.normalize(mobile),
      );
      await _firestore
          .collection(PayoutAccount.collection)
          .doc(uid)
          .set(account.toMap())
          .timeout(_timeout);
      return account;
    });
  }

  // ---------------------------------------------------------------
  // Transfers
  // ---------------------------------------------------------------

  /// Why [wallet] can't transfer [amount] now, or null.
  static String? withdrawalProblem(WalletModel wallet, int amount) {
    if (wallet.balance < minimumWithdrawal) {
      return WalletMessages.belowMinimum(minimumWithdrawal - wallet.balance);
    }
    if (amount <= 0) return WalletMessages.amountInvalid;
    if (amount < minimumWithdrawal) {
      return WalletMessages.belowMinimum(minimumWithdrawal - amount);
    }
    if (amount > wallet.balance) return WalletMessages.amountTooHigh;
    return null;
  }

  /// Transfers [amount] (halalas) to the saved account. One transaction:
  /// the record, the balance, and the line in the history. Returns the
  /// day the transfer is expected to arrive.
  Future<DateTime> requestWithdrawal({required int amount}) {
    return _guard(() async {
      final uid = _requireUid();
      final account = await getPayoutAccount();
      if (account == null) {
        throw const WalletException(WalletMessages.accountMissing);
      }

      final walletRef = _walletRef(uid);
      final withdrawalRef = _firestore.collection(_withdrawals).doc();
      final lineRef = walletRef.collection('transactions').doc(withdrawalRef.id);
      final expectedBy = expectedArrival(DateTime.now());

      await _firestore
          .runTransaction((transaction) async {
            final snapshot = await transaction.get(walletRef);
            final data = snapshot.data();
            final wallet = data == null
                ? WalletModel.empty(uid)
                : WalletModel.fromMap(data, uid);

            final problem = withdrawalProblem(wallet, amount);
            if (problem != null) throw WalletException(problem);

            transaction.set(withdrawalRef, {
              'seekerId': uid,
              'amount': amount,
              'iban': account.iban,
              'accountName': account.accountName,
              'bankName': account.bankName,
              'city': account.city,
              'mobile': account.mobile,
              'expectedBy': Timestamp.fromDate(expectedBy),
              'createdAt': FieldValue.serverTimestamp(),
            });

            transaction.update(walletRef, {
              'balance': wallet.balance - amount,
              'lastWithdrawalId': withdrawalRef.id,
              'updatedAt': FieldValue.serverTimestamp(),
            });

            transaction.set(lineRef, {
              'paymentId': '',
              'amount': amount,
              'type': WalletTransaction.typeWithdrawal,
              'expectedBy': Timestamp.fromDate(expectedBy),
              'createdAt': FieldValue.serverTimestamp(),
            });
          })
          .timeout(_timeout);

      return expectedBy;
    });
  }

  // ---------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------

  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const WalletException(WalletMessages.sessionExpired);
    }
    return uid;
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on WalletException {
      rethrow;
    } on FirebaseException catch (e) {
      switch (e.code) {
        case 'permission-denied':
          throw const WalletException(WalletMessages.noPermission);
        case 'unavailable':
        case 'network-request-failed':
          throw const WalletException(WalletMessages.noConnection);
        case 'deadline-exceeded':
          throw const WalletException(WalletMessages.slowConnection);
        case 'unauthenticated':
          throw const WalletException(WalletMessages.sessionExpired);
        default:
          throw const WalletException(WalletMessages.unexpected);
      }
    } on TimeoutException {
      throw const WalletException(WalletMessages.slowConnection);
    } catch (_) {
      throw const WalletException(WalletMessages.unexpected);
    }
  }
}
