import 'package:cloud_firestore/cloud_firestore.dart';

import '../features/payments/payment_helpers.dart';

/// One in-app notification, stored in `notifications/{id}`:
///   userId      -- who it is for
///   type        -- e.g. 'verificationApproved' / 'verificationRejected'
///   title, body -- the Arabic text shown to the user
///   read        -- false until the user opens the notifications page
///   popupShown  -- false until it was shown once as a pop-up message
///   createdAt   -- server time
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.read,
    required this.popupShown,
    required this.createdAt,
  });

  final String id;
  final String type;
  final String title;
  final String body;
  final bool read;
  final bool popupShown;
  final DateTime? createdAt;

  /// Good news (approval) or not (rejection) -- picks the icon/colour.
  bool get isPositive => NotificationService.positiveTypes.contains(type);
  String get typeLabel {
  switch (type) {
    case NotificationService.typePaymentSucceeded:
    case NotificationService.typePaymentReceived:
    case NotificationService.typePaymentFailed:
    case NotificationService.typePaymentRefunded:
      return 'المدفوعات';

    case NotificationService.typeNewMessage:
      return 'الرسائل';

    case NotificationService.typeNewApplication:
    case NotificationService.typeApplicationAccepted:
      return 'الطلبات';

    case NotificationService.typeWorkSubmitted:
    case NotificationService.typeRevisionRequested:
    case NotificationService.typeDeadlineExtended:
    case NotificationService.typeWorkApproved:
    case NotificationService.typeWorkAutoApproved:
    case NotificationService.typeWorkFailed:
    case NotificationService.typeWorkNotDelivered:
      return 'حالة العمل';

    case NotificationService.typeDisputeOpened:
    case NotificationService.typeDisputeUpheld:
    case NotificationService.typeDisputeRejected:
    case NotificationService.typeDisputeRejectedProvider:
      return 'الاعتراضات';

    case NotificationService.typeVerificationApproved:
    case NotificationService.typeVerificationRejected:
      return 'توثيق الحساب';

    default:
      return 'إشعار';
  }
}

  factory AppNotification.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return AppNotification(
      id: doc.id,
      type: data['type'] as String? ?? '',
      title: data['title'] as String? ?? '',
      body: data['body'] as String? ?? '',
      read: data['read'] as bool? ?? false,
      popupShown: data['popupShown'] as bool? ?? false,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// In-app notifications (no push): written by the app itself into
/// Firestore, shown on the «الإشعارات» page and as a pop-up message
/// while the app is open.
class NotificationService {
  static const String collection = 'notifications';

  static const String typeVerificationApproved = 'verificationApproved';
  static const String typeVerificationRejected = 'verificationRejected';

  static const String typePaymentSucceeded = 'paymentSucceeded';
  static const String typePaymentFailed = 'paymentFailed';
  static const String typePaymentReceived = 'paymentReceived';
  static const String typePaymentRefunded = 'paymentRefunded';

  // The work flow (written by the Seeker's or the Provider's phone, about
  // one application; the rules check both are on it).
  static const String typeApplicationAccepted = 'applicationAccepted';
  static const String typeWorkSubmitted = 'workSubmitted';
  static const String typeRevisionRequested = 'revisionRequested';
  static const String typeDeadlineExtended = 'deadlineExtended';
  static const String typeWorkApproved = 'workApproved';
  static const String typeWorkAutoApproved = 'workAutoApproved';
  static const String typeWorkFailed = 'workFailed';
  static const String typeWorkNotDelivered = 'workNotDelivered';
  static const String typeNewApplication = 'newApplication';
  static const String typeNewMessage = 'newMessage';

  // A Seeker's dispute of a revision request: opened (to the Provider)
  // and decided by an Admin (to both). A rejection is bad news for the
  // Seeker (they must finish the revision) but good news for the
  // Provider, so each side gets its own type and colour.
  static const String typeDisputeOpened = 'disputeOpened';
  static const String typeDisputeUpheld = 'disputeUpheld';
  static const String typeDisputeRejected = 'disputeRejected';
  static const String typeDisputeRejectedProvider = 'disputeRejectedProvider';

  static const Set<String> workTypes = {
    typeApplicationAccepted,
    typeWorkSubmitted,
    typeRevisionRequested,
    typeDeadlineExtended,
    typeWorkApproved,
    typeWorkAutoApproved,
    typeWorkFailed,
    typeWorkNotDelivered,
    typeNewApplication,
    typeDisputeOpened,
    typeDisputeUpheld,
    typeDisputeRejected,
    typeDisputeRejectedProvider,
  };

  /// Types shown with the "good news" icon and colour.
  static const Set<String> positiveTypes = {
    typeVerificationApproved,
    typePaymentSucceeded,
    typePaymentReceived,
    typePaymentRefunded,
    typeApplicationAccepted,
    typeWorkSubmitted,
    typeDeadlineExtended,
    typeWorkApproved,
    typeWorkAutoApproved,
    typeNewApplication,
    typeNewMessage,
    // Disputes: green unless the Seeker must act (rejected, red like a
    // revision request). Opened is information for the Provider, and an
    // accepted dispute approves the work (like an automatic approval).
    typeDisputeOpened,
    typeDisputeUpheld,
    typeDisputeRejectedProvider,
  };

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _notifications =>
      _firestore.collection(collection);

/// Creates the common notification fields.
/// The reference field identifies the related record.
static Map<String, dynamic> buildNotificationData({
  required String userId,
  required String type,
  required String title,
  required String body,
  String? paymentId,
  String? applicationId,
  String? chatId,
}) {
  final references = [
    paymentId,
    applicationId,
    chatId,
  ].where((id) => id != null).length;

  if (references != 1) {
    throw ArgumentError(
      'A notification must have exactly one reference.',
    );
  }

  return {
    'userId': userId,
    'type': type,
    'title': title,
    'body': body,
    'read': false,
    'popupShown': false,
    'createdAt': FieldValue.serverTimestamp(),
    'paymentId': ?paymentId,
    'applicationId': ?applicationId,
    'chatId': ?chatId,
  };
}

/// Saves a notification using the common notification structure.
Future<void> createNotification({
  required String userId,
  required String type,
  required String title,
  required String body,
  String? paymentId,
  String? applicationId,
  String? chatId,
}) async {
  final data = buildNotificationData(
    userId: userId,
    type: type,
    title: title,
    body: body,
    paymentId: paymentId,
    applicationId: applicationId,
    chatId: chatId,
  );

  await _notifications.add(data);
}

  /// The data of a verification-decision notification for [providerId].
  /// Returned (not written) so the Admin's decision and the notification
  /// can be saved in the same transaction: both happen, or neither.
  static Map<String, dynamic> verificationDecision({
    required String providerId,
    required bool approved,
  }) {
    return {
      'userId': providerId,
      'type': approved ? typeVerificationApproved : typeVerificationRejected,
      'title': approved ? 'تم توثيق حسابك' : 'لم يتم توثيق حسابك',
      'body': approved
          ? 'راجع فريق دؤوب مستندك وتم قبوله، يمكنك الآن إنشاء الفرص.'
          : 'راجع فريق دؤوب مستندك ولم يتم قبوله. للاستفسار تواصل مع الدعم.',
      'read': false,
      'popupShown': false,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  /// The data of a payment notification for [userId]. Returned (not
  /// written) so it can be saved inside a transaction too.
  static Map<String, dynamic> paymentEvent({
    required String userId,
    required String paymentId,
    required String type,
    required int amount,
  }) {
    final sar = PaymentHelpers.formatSar(amount);

    final (String title, String body) = switch (type) {
      typePaymentSucceeded => (
        'تم الدفع بنجاح',
        'تم دفع مبلغ $sar ريال، وسيُحفظ لدى دؤوب حتى اعتماد العمل.',
      ),
      typePaymentFailed => (
        'تعذر إتمام الدفع',
        'لم يُقبل أي متقدم، يمكنك المحاولة مرة أخرى.',
      ),
      typePaymentReceived => (
        'وصلتك دفعة جديدة',
        'أُضيف مبلغ $sar ريال إلى محفظتك بعد اعتماد العمل.',
      ),
      typePaymentRefunded => (
        'تم إرجاع المبلغ',
        'أُرجع مبلغ $sar ريال إلى وسيلة الدفع الأصلية.',
      ),
      _ => ('إشعار دفع', 'تم تحديث حالة الدفع.'),
    };

    return buildNotificationData(
  userId: userId,
  type: type,
  title: title,
  body: body,
  paymentId: paymentId,
);
  }

  /// The data of a work-flow notification for [userId] about the
  /// application [applicationId]. Returned (not written) so it is saved
  /// in the same transaction as the change it reports.
  static Map<String, dynamic> workEvent({
    required String userId,
    required String applicationId,
    required String type,
    required String title,
    required String body,
  }) {
  return buildNotificationData(
  userId: userId,
  type: type,
  title: title,
  body: body,
  applicationId: applicationId,
);
  }

  /// The data of a new-chat-message notification for [userId].
  static Map<String, dynamic> chatEvent({
  required String userId,
  required String chatId,
  required String senderName,
}) {
  return buildNotificationData(
    userId: userId,
    type: typeNewMessage,
    title: 'رسالة جديدة',
    body: 'وصلتك رسالة جديدة من $senderName.',
    chatId: chatId,
  );
}

  /// A new, empty notification document (its id), for a transaction.
  DocumentReference<Map<String, dynamic>> newRef() => _notifications.doc();

  /// The user's notifications, newest first, live.
  ///
  /// Only filtered by userId and sorted here on the device, so no
  /// composite index is needed in Firestore.
  Stream<List<AppNotification>> watch(String userId) {
    return _notifications.where('userId', isEqualTo: userId).snapshots().map((
      snapshot,
    ) {
      final list = snapshot.docs.map(AppNotification.fromDoc).toList();
      list.sort((a, b) {
        // A just-written notification has no server time yet: newest.
        final aTime = a.createdAt ?? DateTime.now();
        final bTime = b.createdAt ?? DateTime.now();
        return bTime.compareTo(aTime);
      });
      return list;
    });
  }

  /// Live number of unread notifications for a user.
Stream<int> watchUnreadCount(String userId) {
  return watch(userId)
      .map((items) => items.where((n) => !n.read).length)
      .distinct();
}

  /// Marks every unread notification in [items] as read.
  Future<void> markAllRead(List<AppNotification> items) async {
    final unread = items.where((n) => !n.read).toList();
    if (unread.isEmpty) return;
    final batch = _firestore.batch();
    for (final n in unread) {
      batch.update(_notifications.doc(n.id), {'read': true});
    }
    try {
      await batch.commit();
    } catch (_) {
      // Not worth an error message: they stay unread and are retried
      // next time the page opens.
    }
  }

  /// Remembers that [id] was already shown as a pop-up, so it isn't
  /// shown again every time the app opens.
  Future<void> markPopupShown(String id) async {
    try {
      await _notifications.doc(id).update({'popupShown': true});
    } catch (_) {
      // Worst case it pops up once more.
    }
  }
}
