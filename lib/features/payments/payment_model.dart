import 'package:cloud_firestore/cloud_firestore.dart';

/// The life of one payment. One value, in this order:
///   initiated -> paid -> released   (work approved, money in the wallet)
///   initiated -> failed             (card failed, nobody accepted)
///   paid      -> refunded           (deadline missed, money back to the Provider)
class PaymentStatus {
  PaymentStatus._();

  static const String initiated = 'initiated';

  /// Charged by Moyasar and held by Daoob until the work is approved.
  static const String paid = 'paid';
  static const String failed = 'failed';

  /// Work approved: the amount was added to the Seeker's wallet.
  static const String released = 'released';
  static const String refunded = 'refunded';
}

/// One payment, stored in `payments/{applicationId}`.
///
/// The document id is the application id: one application has one
/// payment, and the approval transaction can read it directly. A retry
/// after a failed card replaces the same document with a new [givenId]
/// and a higher [attempts].
class PaymentModel {
  final String id;
  final String opportunityId;
  final String applicationId;
  final String payerId;
  final String payeeId;

  /// In halalas (800 SAR = 80000), as Moyasar expects.
  final int amount;
  final String status;

  /// Sent to Moyasar so the same payment is never charged twice.
  final String givenId;
  final String moyasarPaymentId;
  final int attempts;
  final String failureReason;
  final DateTime? createdAt;
  final DateTime? paidAt;
  final DateTime? releasedAt;
  final DateTime? refundedAt;
  final String refundReason;

  const PaymentModel({
    required this.id,
    required this.opportunityId,
    required this.applicationId,
    required this.payerId,
    required this.payeeId,
    required this.amount,
    required this.status,
    required this.givenId,
    this.moyasarPaymentId = '',
    this.attempts = 1,
    this.failureReason = '',
    this.createdAt,
    this.paidAt,
    this.releasedAt,
    this.refundedAt,
    this.refundReason = '',
  });

  factory PaymentModel.fromMap(Map<String, dynamic> map, String id) {
    DateTime? readDate(String key) =>
        map[key] is Timestamp ? (map[key] as Timestamp).toDate() : null;

    return PaymentModel(
      id: id,
      opportunityId: map['opportunityId'] ?? '',
      applicationId: map['applicationId'] ?? id,
      payerId: map['payerId'] ?? '',
      payeeId: map['payeeId'] ?? '',
      amount: (map['amount'] ?? 0) is int
          ? map['amount'] as int
          : (map['amount'] as num).toInt(),
      status: map['status'] ?? PaymentStatus.initiated,
      givenId: map['givenId'] ?? '',
      moyasarPaymentId: map['moyasarPaymentId'] ?? '',
      attempts: map['attempts'] is int ? map['attempts'] as int : 1,
      failureReason: map['failureReason'] is String
          ? map['failureReason'] as String
          : '',
      createdAt: readDate('createdAt'),
      paidAt: readDate('paidAt'),
      releasedAt: readDate('releasedAt'),
      refundedAt: readDate('refundedAt'),
      refundReason: map['refundReason'] is String
          ? map['refundReason'] as String
          : '',
    );
  }

  /// The data of a brand-new payment (status 'initiated'). Written by the
  /// Provider before the card form opens, so a started payment is always
  /// on record, even if the app closes during 3D Secure.
  static Map<String, dynamic> newRecord({
    required String opportunityId,
    required String applicationId,
    required String payerId,
    required String payeeId,
    required int amount,
    required String givenId,
    int attempts = 1,
  }) {
    return {
      'opportunityId': opportunityId,
      'applicationId': applicationId,
      'payerId': payerId,
      'payeeId': payeeId,
      'amount': amount,
      'status': PaymentStatus.initiated,
      'givenId': givenId,
      'attempts': attempts,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  /// The amount in riyals, for screens.
  double get amountInSar => amount / 100;

  /// Charged and waiting for the work to be approved.
  bool get isHeld => status == PaymentStatus.paid;

  bool get isRefundable => status == PaymentStatus.paid;
}