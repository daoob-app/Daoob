import 'package:cloud_firestore/cloud_firestore.dart';

/// The Seeker's wallet, stored in `wallets/{uid}`.
///
/// Payment gateways only collect money; paying out to people is a
/// licensed product. So the wallet is numbers, not money: the amount of
/// an approved work is added here, and the Seeker asks for it to be
/// transferred to their bank account (a withdrawal).
///
/// For this version the transfer is shown, not performed: the request
/// takes the amount out of the balance and the Seeker is told when it
/// arrives (see WalletService.transferWorkingDays). No Admin step.
///
///   balance           -- available, in halalas
///   lastWithdrawalId  -- the latest transfer request
class WalletModel {
  final String uid;

  /// In halalas (800 SAR = 80000).
  final int balance;
  final DateTime? updatedAt;

  const WalletModel({required this.uid, this.balance = 0, this.updatedAt});

  /// A Seeker who was never paid has no wallet document yet: zero.
  factory WalletModel.empty(String uid) => WalletModel(uid: uid);

  factory WalletModel.fromMap(Map<String, dynamic> map, String uid) {
    final value = map['balance'];
    return WalletModel(
      uid: uid,
      balance: value is num ? value.toInt() : 0,
      updatedAt: map['updatedAt'] is Timestamp
          ? (map['updatedAt'] as Timestamp).toDate()
          : null,
    );
  }

  double get balanceInSar => balance / 100;

  /// Money still owed to the Seeker (blocks deleting the account).
  bool get holdsMoney => balance > 0;
}

/// One line of the wallet history, stored in
/// `wallets/{uid}/transactions/{id}`:
///   credit      -- an approved work (id = the payment id)
///   withdrawal  -- a transfer to the bank account (id = the withdrawal
///                  id), with the day it is expected to arrive
class WalletTransaction {
  static const String typeCredit = 'credit';
  static const String typeWithdrawal = 'withdrawal';

  final String id;
  final String paymentId;

  /// In halalas.
  final int amount;
  final String type;
  final DateTime? createdAt;

  /// Withdrawals only: when the transfer is expected in the bank.
  final DateTime? expectedBy;

  const WalletTransaction({
    required this.id,
    required this.paymentId,
    required this.amount,
    required this.type,
    this.createdAt,
    this.expectedBy,
  });

  factory WalletTransaction.fromMap(Map<String, dynamic> map, String id) {
    final value = map['amount'];
    DateTime? readTime(String key) =>
        map[key] is Timestamp ? (map[key] as Timestamp).toDate() : null;

    return WalletTransaction(
      id: id,
      paymentId: map['paymentId'] is String ? map['paymentId'] as String : id,
      amount: value is num ? value.toInt() : 0,
      type: map['type'] is String ? map['type'] as String : typeCredit,
      createdAt: readTime('createdAt'),
      expectedBy: readTime('expectedBy'),
    );
  }

  double get amountInSar => amount / 100;

  bool get isCredit => type == typeCredit;
  bool get isWithdrawal => type == typeWithdrawal;
}

/// Where the Seeker's money is transferred: `payoutAccounts/{uid}`.
/// Asked for on the first withdrawal only (not at sign-up), saved as the
/// default, and editable. Visible to the owner and Admins only.
class PayoutAccount {
  const PayoutAccount({
    required this.iban,
    required this.accountName,
    required this.bankName,
    required this.city,
    required this.mobile,
    this.updatedAt,
  });

  static const String collection = 'payoutAccounts';

  /// «SA» + 22 digits, no spaces.
  final String iban;

  /// The name exactly as the bank has it (needed by the transfer).
  final String accountName;
  final String bankName;

  /// One of SaudiCities.all.
  final String city;

  /// 05XXXXXXXX (needed by the transfer).
  final String mobile;
  final DateTime? updatedAt;

  factory PayoutAccount.fromMap(Map<String, dynamic> map) {
    String read(String key) => map[key] is String ? map[key] as String : '';
    return PayoutAccount(
      iban: read('iban'),
      accountName: read('accountName'),
      bankName: read('bankName'),
      city: read('city'),
      mobile: read('mobile'),
      updatedAt: map['updatedAt'] is Timestamp
          ? (map['updatedAt'] as Timestamp).toDate()
          : null,
    );
  }

  Map<String, dynamic> toMap() => {
    'iban': iban,
    'accountName': accountName,
    'bankName': bankName,
    'city': city,
    'mobile': mobile,
    'updatedAt': FieldValue.serverTimestamp(),
  };

  /// «SA03 8000 0000 6080 1016 7519» -- easier to check by eye.
  String get ibanGrouped {
    final buffer = StringBuffer();
    for (var i = 0; i < iban.length; i++) {
      if (i > 0 && i % 4 == 0) buffer.write(' ');
      buffer.write(iban[i]);
    }
    return buffer.toString();
  }

  /// «•••• 7519», for lists.
  String get ibanMasked =>
      iban.length < 4 ? iban : '•••• ${iban.substring(iban.length - 4)}';
}
