import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/config/moyasar_config.dart';
import '../features/payments/payment_helpers.dart';
import '../features/payments/payment_model.dart';
import '../features/seeker/models/seeker_application_model.dart';
import '../features/work/work_rules.dart';
import 'notification_service.dart';

/// Everything the app does with a payment: the record in Firestore and
/// the calls to Moyasar that need the secret key.
///
/// DEMO NOTE: the secret key is read from Firestore (config/moyasar).
/// A real product keeps every call below that uses it on a server
/// (for example a Cloud Function). They are all in this one class, so
/// that change would touch only this file.
class PaymentService {
  static const Duration _timeout = Duration(seconds: 15);

  /// Why a held payment went back to the Provider (stored in refundReason).
  static const String refundReasonMissedDeadline = 'missedDeadline';
  static const String refundReasonNotAccepted = 'notAccepted';

  /// Moyasar can void a card payment (no fee, the money never leaves the
  /// card) only for about two hours; after that it must be refunded.
  static const Duration _voidWindow = Duration(minutes: 100);

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Read once per app run, then kept.
  String? _secretKey;

  CollectionReference<Map<String, dynamic>> get _payments =>
      _firestore.collection('payments');

  // ---------------------------------------------------------------
  // Starting a payment
  // ---------------------------------------------------------------

  /// Saves the payment record BEFORE the card form opens, so a started
  /// payment is always on record, even if the app closes during 3D Secure.
  ///
  /// - No record yet: creates it ('initiated') with a new givenId.
  /// - Still 'initiated': returns it as it is. The same givenId is safe
  ///   to reuse, Moyasar will not charge twice.
  /// - 'failed': a new attempt, with a new givenId and attempts + 1.
  /// - Already paid / released / refunded: refused.
  ///
  /// The returned model carries the givenId and the amount in halalas
  /// that the card form must be given.
  Future<PaymentModel> startPayment({
    required String opportunityId,
    required String applicationId,
    required String payeeId,
    required double amountSar,
  }) {
    return _guard(() async {
      final uid = _requireUid();

      final amount = PaymentHelpers.toHalalas(amountSar);
      if (amount <= 0) {
        throw const PaymentException(PaymentMessages.invalidAmount);
      }

      final ref = _payments.doc(applicationId);
      final data = await _readOrNull(ref);

      if (data == null) {
        await ref
            .set(
              PaymentModel.newRecord(
                opportunityId: opportunityId,
                applicationId: applicationId,
                payerId: uid,
                payeeId: payeeId,
                amount: amount,
                givenId: PaymentHelpers.newGivenId(),
              ),
            )
            .timeout(_timeout);
        return _readPayment(ref);
      }

      final existing = PaymentModel.fromMap(data, applicationId);

      if (existing.payerId != uid) {
        throw const PaymentException(PaymentMessages.notYourPayment);
      }

      switch (existing.status) {
        case PaymentStatus.initiated:
          return existing;

        case PaymentStatus.failed:
          await ref
              .update({
                'status': PaymentStatus.initiated,
                'givenId': PaymentHelpers.newGivenId(),
                'attempts': existing.attempts + 1,
                'failureReason': '',
                'moyasarPaymentId': '',
              })
              .timeout(_timeout);
          return _readPayment(ref);

        default:
          throw const PaymentException(PaymentMessages.alreadyPaid);
      }
    });
  }

  /// Gets the payment of [applicationId] ready before the card form
  /// opens, and settles any earlier attempt first:
  ///   - none yet: a new record ('initiated');
  ///   - 'initiated': asks Moyasar about it by its givenId (the payment
  ///     id Moyasar gives it). Never reached Moyasar -> the same record
  ///     is used again. Paid (e.g. the app closed during 3D Secure) ->
  ///     confirmed, nothing to pay. Failed or 3D Secure abandoned ->
  ///     recorded as failed, and a new attempt starts;
  ///   - 'failed': a new attempt;
  ///   - 'paid': returned as it is -- the acceptance just has to finish.
  ///
  /// Returns the record: 'paid' means skip the card form.
  Future<PaymentModel> prepareCheckout({
    required String opportunityId,
    required String applicationId,
    required String payeeId,
    required double amountSar,
  }) {
    return _guard(() async {
      final uid = _requireUid();
      final existing = await getPayment(applicationId);

      Future<PaymentModel> fresh() => startPayment(
        opportunityId: opportunityId,
        applicationId: applicationId,
        payeeId: payeeId,
        amountSar: amountSar,
      );

      if (existing == null) return fresh();
      if (existing.payerId != uid) {
        throw const PaymentException(PaymentMessages.notYourPayment);
      }

      switch (existing.status) {
        case PaymentStatus.paid:
          return existing;
        case PaymentStatus.failed:
          return fresh();
        case PaymentStatus.initiated:
          final remote = await _tryFetchMoyasarPayment(existing.givenId);
          if (remote == null) return existing;
          if (remote['status'] == 'paid') {
            return confirmPayment(
              applicationId: applicationId,
              moyasarPaymentId: existing.givenId,
            );
          }
          await markFailed(
            applicationId: applicationId,
            reason: _sourceMessage(remote).isEmpty
                ? 'abandoned'
                : _sourceMessage(remote),
          );
          return fresh();
        default:
          throw const PaymentException(PaymentMessages.alreadyPaid);
      }
    });
  }

  /// After the card form reported a network error or a timeout, the
  /// payment may still have gone through. Asks Moyasar by the givenId:
  /// returns the confirmed record if it was paid, null if nothing was
  /// charged (the same givenId can safely be used again).
  Future<PaymentModel?> reconcileUnknownResult(String applicationId) {
    return _guard(() async {
      final payment = await getPayment(applicationId);
      if (payment == null) return null;
      if (payment.status == PaymentStatus.paid) return payment;
      if (payment.status != PaymentStatus.initiated) return null;

      final remote = await _tryFetchMoyasarPayment(payment.givenId);
      if (remote == null) return null;
      if (remote['status'] == 'paid') {
        return confirmPayment(
          applicationId: applicationId,
          moyasarPaymentId: payment.givenId,
        );
      }
      if (remote['status'] == 'failed') {
        await markFailed(
          applicationId: applicationId,
          reason: _sourceMessage(remote),
        );
        throw PaymentException(
          PaymentHelpers.messageForFailure(_sourceMessage(remote)),
        );
      }
      return null;
    });
  }

  /// Payments this Provider made that never became an acceptance: the
  /// application was cancelled or decided meanwhile, or the acceptance
  /// was not finished within [WorkRules.orphanPaymentGrace]. They go back
  /// to the card. Best effort, called when the opportunities load.
  Future<void> settleOrphanPayments() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    try {
      final snapshot = await _payments
          .where('payerId', isEqualTo: uid)
          .get()
          .timeout(_timeout);
      for (final doc in snapshot.docs) {
        final payment = PaymentModel.fromMap(doc.data(), doc.id);
        if (payment.status != PaymentStatus.paid) continue;

        Object? status;
        try {
          final application = await _firestore
              .collection('applications')
              .doc(payment.applicationId)
              .get()
              .timeout(_timeout);
          status = application.data()?['status'];
        } catch (_) {
          continue; // Unknown for now: tried again next time.
        }
        if (status == 'accepted') continue;

        final waitedLongEnough =
            payment.paidAt != null &&
            DateTime.now().difference(payment.paidAt!) >
                WorkRules.orphanPaymentGrace;
        if (status == 'pending' && !waitedLongEnough) continue;

        try {
          await refundPayment(
            applicationId: payment.applicationId,
            reason: refundReasonNotAccepted,
          );
        } catch (_) {
          // Tried again next time.
        }
      }
    } catch (_) {
      // Tried again next time.
    }
  }

  /// Records a failure that happened before Moyasar produced a payment
  /// (for example a card-form error). The Provider can try again.
  /// A cancelled form needs no call: the record simply stays 'initiated'.
  Future<void> markFailed({
    required String applicationId,
    required String reason,
  }) {
    return _guard(() async {
      final uid = _requireUid();
      final ref = _payments.doc(applicationId);
      final payment = await _readPayment(ref);

      if (payment.payerId != uid) {
        throw const PaymentException(PaymentMessages.notYourPayment);
      }
      if (payment.status != PaymentStatus.initiated) return;

      await ref
          .update({'status': PaymentStatus.failed, 'failureReason': reason})
          .timeout(_timeout);
    });
  }

  // ---------------------------------------------------------------
  // Verifying with Moyasar
  // ---------------------------------------------------------------

  /// Called after the card form returned a result (and 3D Secure ended).
  /// Asks Moyasar for the payment itself and only then trusts it:
  /// status 'paid', the same amount, in SAR. Then the record becomes
  /// 'paid' (held by Daoob until the work is approved).
  ///
  /// If Moyasar says the payment failed, the record becomes 'failed' and
  /// a PaymentException with the Arabic reason is thrown. Nobody must be
  /// accepted in that case.
  Future<PaymentModel> confirmPayment({
    required String applicationId,
    required String moyasarPaymentId,
  }) {
    return _guard(() async {
      final uid = _requireUid();
      final ref = _payments.doc(applicationId);
      final payment = await _readPayment(ref);

      if (payment.payerId != uid) {
        throw const PaymentException(PaymentMessages.notYourPayment);
      }
      // Confirming twice is harmless.
      if (payment.status == PaymentStatus.paid) return payment;
      if (payment.status != PaymentStatus.initiated) {
        throw const PaymentException(PaymentMessages.alreadyPaid);
      }

      final remote = await _fetchMoyasarPayment(moyasarPaymentId);
      final remoteStatus = remote['status'];

      if (remoteStatus == 'paid') {
        final sameAmount = remote['amount'] == payment.amount;
        final sameCurrency = remote['currency'] == MoyasarConfig.currency;
        if (!sameAmount || !sameCurrency) {
          // Never accept money that does not match the record.
          throw const PaymentException(PaymentMessages.paymentFailed);
        }

        await ref
            .update({
              'status': PaymentStatus.paid,
              'moyasarPaymentId': moyasarPaymentId,
              'paidAt': FieldValue.serverTimestamp(),
            })
            .timeout(_timeout);
        await _notify(NotificationService.typePaymentSucceeded, payment);
        return _readPayment(ref);
      }

      if (remoteStatus == 'failed') {
        final source = remote['source'];
        final reason = source is Map && source['message'] is String
            ? source['message'] as String
            : '';

        await ref
            .update({
              'status': PaymentStatus.failed,
              'moyasarPaymentId': moyasarPaymentId,
              'failureReason': reason,
            })
            .timeout(_timeout);
        await _notify(NotificationService.typePaymentFailed, payment);

        throw PaymentException(PaymentHelpers.messageForFailure(reason));
      }

      // Anything else (for example 'initiated': 3D Secure not finished).
      throw const PaymentException(PaymentMessages.authenticationFailed);
    });
  }

// Refund and release
  // ---------------------------------------------------------------

  /// Gives a held payment back to the Provider's card: after a missed
  /// deadline, or when the payment never became an acceptance.
  ///
  /// Allowed only when the same conditions the Firestore rules check
  /// hold: the payment is still held ('paid'), and the application is
  /// either not accepted (cancelled, decided, missing) or its work
  /// failed. Never after a delivery was approved.
  ///
  /// Within about two hours of the charge it is voided (no fee, the
  /// money never leaves the card); after that it is refunded (up to 14
  /// days to reach the card, depending on the bank).
  ///
  /// Safe to call again: if Moyasar already gave the money back (for
  /// example the app closed before the record was updated), it skips the
  /// call and only fixes the record.
  Future<PaymentModel> refundPayment({
    required String applicationId,
    required String reason,
  }) {
    return _guard(() async {
      final uid = _requireUid();
      final ref = _payments.doc(applicationId);
      final payment = await _readPayment(ref);

      if (payment.payerId != uid) {
        throw const PaymentException(PaymentMessages.notYourPayment);
      }
      if (payment.status != PaymentStatus.paid) {
        throw const PaymentException(PaymentMessages.refundNotAllowed);
      }

      final applicationSnapshot = await _firestore
          .collection('applications')
          .doc(applicationId)
          .get()
          .timeout(_timeout);
      final applicationData = applicationSnapshot.data();

      var allowed = applicationData == null ||
          applicationData['status'] != 'accepted';
      if (!allowed) {
        final application = SeekerApplicationModel.fromMap(
          applicationData,
          applicationId,
        );
        // Only the stored stage: the rules check the same field, so
        // WorkService.settle writes the failure before this runs.
        allowed = application.storedStage == WorkStage.failed;
      }
      if (!allowed) {
        throw const PaymentException(PaymentMessages.refundNotAllowed);
      }

      final moyasarId = payment.moyasarPaymentId.isNotEmpty
          ? payment.moyasarPaymentId
          : payment.givenId;
      final remote = await _fetchMoyasarPayment(moyasarId);
      final remoteStatus = remote['status'];

      if (remoteStatus != 'refunded' && remoteStatus != 'voided') {
        if (remoteStatus != 'paid') {
          throw const PaymentException(PaymentMessages.refundFailed);
        }
        final paidAt = payment.paidAt;
        final canVoid = paidAt != null &&
            DateTime.now().difference(paidAt) < _voidWindow;
        final voided = canVoid && await _postMoyasarVoid(moyasarId);
        if (!voided) await _postMoyasarRefund(moyasarId);
      }

      await ref
          .update({
            'status': PaymentStatus.refunded,
            'refundedAt': FieldValue.serverTimestamp(),
            'refundReason': reason,
          })
          .timeout(_timeout);
      await _notify(NotificationService.typePaymentRefunded, payment);

      return _readPayment(ref);
    });
  }

  /// Writes the release of a held payment inside the approval
  /// transaction: the payment becomes 'released', the Seeker's wallet
  /// grows by its amount, and one line is added to the wallet history.
  ///
  /// The wallet balance uses increment, so the Provider's phone never
  /// has to read the Seeker's wallet.
  static void writeRelease({
    required Transaction transaction,
    required FirebaseFirestore firestore,
    required PaymentModel payment,
  }) {
    final paymentRef = firestore.collection('payments').doc(payment.id);
    final walletRef = firestore.collection('wallets').doc(payment.payeeId);
    final lineRef = walletRef.collection('transactions').doc(payment.id);

    transaction.update(paymentRef, {
      'status': PaymentStatus.released,
      'releasedAt': FieldValue.serverTimestamp(),
    });

    transaction.set(walletRef, {
      'balance': FieldValue.increment(payment.amount),
      'updatedAt': FieldValue.serverTimestamp(),
      'lastPaymentId': payment.id,
    }, SetOptions(merge: true));

    transaction.set(
      firestore.collection(NotificationService.collection).doc(),
      NotificationService.paymentEvent(
        userId: payment.payeeId,
        paymentId: payment.id,
        type: NotificationService.typePaymentReceived,
        amount: payment.amount,
      ),
    );

    transaction.set(lineRef, {
      'paymentId': payment.id,
      'amount': payment.amount,
      'type': 'credit',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// POST /v1/payments/{id}/void. True if Moyasar voided it; false if
  /// it can't be voided any more (then it is refunded instead).
  Future<bool> _postMoyasarVoid(String id) async {
    try {
      final headers = await _authHeaders();
      headers['Content-Type'] = 'application/json';
      final response = await http
          .post(
            Uri.parse('${MoyasarConfig.apiBase}/payments/$id/void'),
            headers: headers,
            body: jsonEncode(<String, dynamic>{}),
          )
          .timeout(_timeout);
      if (response.statusCode != 200) return false;
      final body = jsonDecode(response.body);
      return body is Map<String, dynamic> && body['status'] == 'voided';
    } on PaymentException {
      rethrow;
    } catch (_) {
      return false;
    }
  }

  /// POST /v1/payments/{id}/refund: a full refund (no amount sent).
  Future<void> _postMoyasarRefund(String id) async {
    final headers = await _authHeaders();
    headers['Content-Type'] = 'application/json';

    final response = await http
        .post(
          Uri.parse('${MoyasarConfig.apiBase}/payments/$id/refund'),
          headers: headers,
          body: jsonEncode(<String, dynamic>{}),
        )
        .timeout(_timeout);

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const PaymentException(PaymentMessages.paymentSettingsMissing);
    }
    if (response.statusCode != 200) {
      throw const PaymentException(PaymentMessages.refundFailed);
    }

    final body = jsonDecode(response.body);
    if (body is! Map<String, dynamic> || body['status'] != 'refunded') {
      throw const PaymentException(PaymentMessages.refundFailed);
    }
  }

  // ---------------------------------------------------------------
  // Reading

  /// The payment of one application, or null if none was started.
  Future<PaymentModel?> getPayment(String applicationId) {
    return _guard(() async {
      final data = await _readOrNull(_payments.doc(applicationId));
      return data == null ? null : PaymentModel.fromMap(data, applicationId);
    });
  }

  /// A payment document's data, or null when it doesn't exist. Rules
  /// written before the read of a missing payment was allowed refuse it
  /// with permission-denied; for the payer that can only mean "not
  /// created yet", so it is read as null (the create is checked anyway).
  Future<Map<String, dynamic>?> _readOrNull(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    try {
      final snapshot = await ref.get().timeout(_timeout);
      return snapshot.data();
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return null;
      rethrow;
    }
  }

  /// The payments the signed-in Provider made, newest first, live.
  Stream<List<PaymentModel>> watchPaymentsAsPayer() =>
      _watch('payerId', _requireUid());

  /// The payments made to the signed-in Seeker, newest first, live.
  Stream<List<PaymentModel>> watchPaymentsAsPayee() =>
      _watch('payeeId', _requireUid());

  /// Filtered by one field only and sorted here on the device, so no
  /// composite index is needed in Firestore.
  Stream<List<PaymentModel>> _watch(String field, String uid) {
    return _payments.where(field, isEqualTo: uid).snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => PaymentModel.fromMap(doc.data(), doc.id))
          .toList();
      list.sort((a, b) {
        final aTime = a.createdAt ?? DateTime.now();
        final bTime = b.createdAt ?? DateTime.now();
        return bTime.compareTo(aTime);
      });
      return list;
    });
  }

  // ---------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------

  Future<PaymentModel> _readPayment(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    final snapshot = await ref.get().timeout(_timeout);
    final data = snapshot.data();
    if (data == null) {
      throw const PaymentException(PaymentMessages.paymentNotFound);
    }
    return PaymentModel.fromMap(data, snapshot.id);
  }

  /// The secret key, from Firestore (demo only). Read once, then kept.
  Future<String> _readSecretKey() async {
    final cached = _secretKey;
    if (cached != null) return cached;

    final snapshot = await _firestore
        .collection('config')
        .doc('moyasar')
        .get()
        .timeout(_timeout);

    final value = snapshot.data()?['secretKey'];
    if (value is! String || value.trim().isEmpty) {
      debugPrint(
        '[Moyasar] config/moyasar has no "secretKey" field (sk_test_...).',
      );
      throw const PaymentException(PaymentMessages.paymentSettingsMissing);
    }

    // Keys copied from a dashboard in Arabic often carry invisible
    // direction marks or spaces; a Moyasar key is only letters, digits
    // and underscores, so anything else is dropped.
    final cleaned = value.replaceAll(RegExp(r'[^A-Za-z0-9_]'), '');
    if (cleaned.length != value.length) {
      debugPrint(
        '[Moyasar] secretKey had ${value.length - cleaned.length} hidden or '
        'extra character(s); they were removed.',
      );
    }
    final publishable = MoyasarConfig.publishableKey;
    debugPrint(
      '[Moyasar] secretKey: ${cleaned.length > 8 ? cleaned.substring(0, 8) : cleaned}'
      '…${cleaned.length > 4 ? cleaned.substring(cleaned.length - 4) : ''} '
      '(${cleaned.length} chars). Publishable key mode: '
      '${publishable.startsWith('pk_test_') ? 'test' : 'live'}.',
    );
    if (!cleaned.startsWith('sk_')) {
      debugPrint(
        '[Moyasar] secretKey must start with sk_test_ (it starts with '
        '"${cleaned.length >= 3 ? cleaned.substring(0, 3) : cleaned}").',
      );
    } else if (cleaned.startsWith('sk_live_') !=
        publishable.startsWith('pk_live_')) {
      debugPrint(
        '[Moyasar] the secret key and the publishable key are not the same '
        'mode (test / live).',
      );
    }

    _secretKey = cleaned;
    return _secretKey!;
  }

  /// Moyasar uses Basic authentication: the secret key is the username
  /// and the password stays empty.
  Future<Map<String, String>> _authHeaders() async {
    final key = await _readSecretKey();
    final token = base64Encode(utf8.encode('$key:'));
    return {'Authorization': 'Basic $token'};
  }

  /// Like [_fetchMoyasarPayment], but null when Moyasar has no payment
  /// with this id (the card form never reached it).
  Future<Map<String, dynamic>?> _tryFetchMoyasarPayment(String id) async {
    if (id.isEmpty) return null;
    try {
      return await _fetchMoyasarPayment(id);
    } on PaymentException catch (e) {
      if (e.message == PaymentMessages.paymentNotFound) return null;
      rethrow;
    }
  }

  /// The failure text Moyasar put on a card payment, or ''.
  static String _sourceMessage(Map<String, dynamic> remote) {
    final source = remote['source'];
    return source is Map && source['message'] is String
        ? source['message'] as String
        : '';
  }

  /// GET /v1/payments/{id}: the payment as Moyasar itself knows it.
  Future<Map<String, dynamic>> _fetchMoyasarPayment(String id) async {
    final response = await http
        .get(
          Uri.parse('${MoyasarConfig.apiBase}/payments/$id'),
          headers: await _authHeaders(),
        )
        .timeout(_timeout);

    if (response.statusCode == 401 || response.statusCode == 403) {
      debugPrint(
        '[Moyasar] GET /payments/$id -> ${response.statusCode}: '
        'the secret key in config/moyasar was refused.',
      );
      throw const PaymentException(PaymentMessages.paymentKeyRejected);
    }
    if (response.statusCode == 404) {
      throw const PaymentException(PaymentMessages.paymentNotFound);
    }
    if (response.statusCode != 200) {
      throw const PaymentException(PaymentMessages.paymentFailed);
    }

    final body = jsonDecode(response.body);
    if (body is! Map<String, dynamic>) {
      throw const PaymentException(PaymentMessages.paymentFailed);
    }
    return body;
  }

  /// Writes one notification to the Provider about this payment.
  /// Best effort: a notification that cannot be written must never
  /// fail the payment itself.
  Future<void> _notify(String type, PaymentModel payment) async {
    try {
      await _firestore
          .collection(NotificationService.collection)
          .add(
            NotificationService.paymentEvent(
              userId: payment.payerId,
              paymentId: payment.id,
              type: type,
              amount: payment.amount,
            ),
          )
          .timeout(_timeout);
    } catch (_) {
      // The payment itself succeeded or failed already.
    }
  }

  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const PaymentException(PaymentMessages.sessionExpired);
    }
    return uid;
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PaymentException {
      rethrow;
    } on FirebaseException catch (e) {
      throw PaymentException(_messageForFirebaseCode(e.code));
    } on TimeoutException {
      throw const PaymentException(PaymentMessages.slowConnection);
    } on http.ClientException {
      throw const PaymentException(PaymentMessages.noConnection);
    } catch (_) {
      throw const PaymentException(PaymentMessages.unexpectedError);
    }
  }

  /// Firebase error codes never reach a screen.
  static String _messageForFirebaseCode(String code) {
    switch (code) {
      case 'permission-denied':
        return PaymentMessages.noPermission;
      case 'unauthenticated':
        return PaymentMessages.sessionExpired;
      case 'unavailable':
      case 'deadline-exceeded':
        return PaymentMessages.noConnection;
      default:
        return PaymentMessages.unexpectedError;
    }
  }
}