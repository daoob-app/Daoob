import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../features/chat/models/chat_message_model.dart';
import '../features/chat/models/chat_model.dart';
import '../features/provider/models/opportunity_applicant_model.dart';
import '../features/seeker/models/seeker_application_model.dart';
import '../features/work/work_rules.dart';
import 'notification_service.dart';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'watermark_service.dart';
/// A chat action that could not be done, with an Arabic message that can
/// be shown to the user as it is.
class ChatException implements Exception {
  const ChatException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The Arabic messages ChatService can return, in one place.
class ChatMessages {
  ChatMessages._();

  static const String notSignedIn = 'يجب تسجيل الدخول لاستخدام المحادثة.';
  static const String opportunityGone = 'الفرصة غير موجودة.';
  static const String notParticipant = 'لا يمكنك الوصول إلى هذه المحادثة.';
  static const String seekerRequired = 'يجب تحديد الباحث لفتح المحادثة.';
  static const String noApplication = 'لا يوجد طلب لهذا الباحث على الفرصة.';
  static const String notAccepted = 'تُفتح المحادثة بعد قبول الطلب على الفرصة.';
  static const String chatGone = 'المحادثة غير موجودة.';
  static const String chatClosed =
      'هذه المحادثة مغلقة، ويمكن الرجوع إليها للقراءة فقط.';
  static const String chatWaitingReview =
      'المحادثة مغلقة حتى يراجع مقدم الفرصة التسليم، وتُفتح مجددًا إن طُلب تعديل.';
  static const String chatWaitingDispute =
      'المحادثة مغلقة أثناء مراجعة الإدارة للاعتراض، وتُفتح مجددًا إن رُفض الاعتراض.';
  static const String emptyMessage = 'لا يمكن إرسال رسالة فارغة.';
  static const String imageUnreadable =
    'تعذر قراءة الصورة، اختر صورة أخرى بصيغة JPG أو PNG.';
static const String imageTooLarge =
    'الصورة كبيرة جدًا حتى بعد الضغط، اختر صورة أصغر.';
static const String imageGone = 'تعذر تحميل الصورة.';
  static const String messageTooLong =
      'الرسالة طويلة جدًا، الحد الأقصى ${ChatMessage.maxLength} حرف.';
  static const String noPermission = 'ليست لديك صلاحية لهذا الإجراء.';
  static const String offline =
      'تعذر الاتصال بالخادم، تحقق من اتصالك بالإنترنت.';
  static const String slowConnection = 'الاتصال بطيء، يرجى المحاولة مرة أخرى.';
  static const String unexpected = 'حدث خطأ غير متوقع، يرجى المحاولة مرة أخرى.';
}

/// Chats between a Seeker and a Provider (Story #11, task #16):
/// creating or finding the one conversation for an opportunity, sending
/// text messages, and live streams of messages and of "my chats".
///
/// Firestore layout:
///   chats/{chatId}                     -- ChatModel
///   chats/{chatId}/messages/{auto id}  -- ChatMessage
///
/// Who takes part is never taken from the screen: it is read from the
/// opportunity (providerId) and the application
/// (`applications/{opportunityId}_{seekerId}`), and the sender of a
/// message is always the signed-in user. Security rules must enforce the
/// same (see the rules proposal handed over with this task).
///
/// Every call fails with a [ChatException] carrying an Arabic message.
class ChatService {
  ChatService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static const Duration _timeout = Duration(seconds: 15);

   static const int maxImageBytes = 400 * 1024;
  static const int maxImageSide = 1280;
  static final Map<String, Uint8List> _imageCache = {};

  /// How many of the latest messages [watchMessages] loads by default.
  static const int defaultMessageLimit = 200;

  CollectionReference<Map<String, dynamic>> get _chats =>
      _firestore.collection(ChatModel.collection);

  CollectionReference<Map<String, dynamic>> _messages(String chatId) =>
      _chats.doc(chatId).collection(ChatModel.messagesCollection);
  CollectionReference<Map<String, dynamic>> _images(String chatId) =>
      _chats.doc(chatId).collection(ChatModel.imagesCollection);
        CollectionReference<Map<String, dynamic>> _originals(String chatId) =>
      _chats.doc(chatId).collection(ChatModel.originalsCollection);
  /// The signed-in user's id, or null (e.g. to decide which bubbles are
  /// "mine").
  String? get currentUserId => _auth.currentUser?.uid;

  // ---------------------------------------------------------------
  // Opening a conversation
  // ---------------------------------------------------------------

  /// Returns the conversation between a Seeker and the Provider of
  /// [opportunityId], creating it the first time. Calling it again (from
  /// either side) returns the same conversation -- never a duplicate.
  ///
  /// - Seeker: call with [opportunityId] only (the Seeker is the user).
  /// - Provider: also pass the Seeker's id as [seekerId].
  ///
  /// The conversation opens once that Seeker's application is accepted.
  /// An existing conversation is always returned, so its history stays
  /// readable later on.
  Future<ChatModel> getOrCreateOpportunityChat({
    required String opportunityId,
    String? seekerId,
  }) {
    return _guard(() async {
      final uid = _requireUid();

      final opportunity = await _firestore
          .collection('opportunities')
          .doc(opportunityId)
          .get()
          .timeout(_timeout);
      final opportunityData = opportunity.data();
      if (opportunityData == null) {
        throw const ChatException(ChatMessages.opportunityGone);
      }

      final providerId = _readString(opportunityData, 'providerId');
      final isProvider = providerId.isNotEmpty && uid == providerId;

      // Seeker: always the signed-in user. Provider: the one passed in.
      final String chatSeekerId;
      if (isProvider) {
        final given = seekerId?.trim() ?? '';
        if (given.isEmpty) {
          throw const ChatException(ChatMessages.seekerRequired);
        }
        chatSeekerId = given;
      } else {
        if (seekerId != null && seekerId != uid) {
          throw const ChatException(ChatMessages.notParticipant);
        }
        chatSeekerId = uid;
      }
      if (providerId.isEmpty || chatSeekerId == providerId) {
        throw const ChatException(ChatMessages.notParticipant);
      }

      final chatId = ChatModel.opportunityChatId(
        opportunityId: opportunityId,
        seekerId: chatSeekerId,
      );
      final chatRef = _chats.doc(chatId);

      // Already there: hand it back (also after the work was approved,
      // so the history stays readable), closed if the work is approved.
      final existing = await chatRef.get().timeout(_timeout);
      if (existing.exists) {
        return syncClosedState(ChatModel.fromDoc(existing));
      }

      // A new conversation needs an accepted application.
      final application = await _firestore
          .collection('applications')
          .doc('${opportunityId}_$chatSeekerId')
          .get()
          .timeout(_timeout);
      final applicationData = application.data();
      if (applicationData == null) {
        throw const ChatException(ChatMessages.noApplication);
      }
      if (_readString(applicationData, 'status') !=
          OpportunityApplicantModel.statusAccepted) {
        throw const ChatException(ChatMessages.notAccepted);
      }

      // Names for the chats list, copied once (best effort: a missing
      // name never blocks opening the conversation).
      final names = await _readParticipantNames(
        seekerId: chatSeekerId,
        providerId: providerId,
      );

      final data = <String, dynamic>{
        'participantIds': [chatSeekerId, providerId],
        'seekerId': chatSeekerId,
        'providerId': providerId,
        'contextType': ChatModel.contextOpportunity,
        'contextId': opportunityId,
        'contextTitle': _readString(opportunityData, 'title'),
        'seekerName': names.seekerName,
        'providerName': names.providerName,
        'seekerAvatar': names.seekerAvatar,
        'providerAvatar': names.providerAvatar,
        'lastMessageText': '',
        'lastMessageSenderId': '',
        'lastMessageAt': null,
        'unreadCounts': {chatSeekerId: 0, providerId: 0},
        // Opened while a version waits for review, or after the work
        // ended: read-only from the start.
        'isClosed': closedReasonFor(applicationData).isNotEmpty,
        'closedReason': closedReasonFor(applicationData),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Created inside a transaction, so if both people open the chat at
      // the same moment only one document is written and both get it.
      return _firestore
          .runTransaction<ChatModel>((transaction) async {
            final snapshot = await transaction.get(chatRef);
            if (snapshot.exists) return ChatModel.fromDoc(snapshot);
            transaction.set(chatRef, data);
            final now = DateTime.now();
            return ChatModel.fromMap(chatId, {
              ...data,
              'createdAt': Timestamp.fromDate(now),
              'updatedAt': Timestamp.fromDate(now),
            });
          })
          .timeout(_timeout);
    });
  }

  // ---------------------------------------------------------------
  // Reading
  // ---------------------------------------------------------------

  /// One conversation, read once. Null if it doesn't exist.
  Future<ChatModel?> getChat(String chatId) {
    return _guard(() async {
      final uid = _requireUid();
      final snapshot = await _chats.doc(chatId).get().timeout(_timeout);
      if (!snapshot.exists) return null;
      final chat = ChatModel.fromDoc(snapshot);
      if (!chat.isParticipant(uid)) {
        throw const ChatException(ChatMessages.notParticipant);
      }
      return chat;
    });
  }

  /// One conversation, live (e.g. the conversation screen's header and
  /// its closed state). Emits null if it is deleted.
  Stream<ChatModel?> watchChat(String chatId) {
    final uid = currentUserId;
    if (uid == null) {
      return Stream.error(const ChatException(ChatMessages.notSignedIn));
    }
    return _mapErrors(
      _chats.doc(chatId).snapshots().map((snapshot) {
        if (!snapshot.exists) return null;
        final chat = ChatModel.fromDoc(snapshot);
        if (!chat.isParticipant(uid)) {
          throw const ChatException(ChatMessages.notParticipant);
        }
        return chat;
      }),
    );
  }

  /// The signed-in user's conversations, newest activity first, live.
  ///
  /// Filtered by participant only and sorted on the device, so no
  /// composite index is needed in Firestore.
  Stream<List<ChatModel>> watchMyChats() {
    final uid = currentUserId;
    if (uid == null) {
      return Stream.error(const ChatException(ChatMessages.notSignedIn));
    }
    return _mapErrors(
      _chats.where('participantIds', arrayContains: uid).snapshots().map((
        snapshot,
      ) {
        final chats = snapshot.docs.map(ChatModel.fromDoc).toList();
        chats.sort((a, b) => b.sortTime.compareTo(a.sortTime));
        return chats;
      }),
    );
  }

  /// The total of the signed-in user's unread messages over all their
  /// conversations, live (e.g. for a badge on the «الرسائل» tab).
  Stream<int> watchTotalUnread() {
    final uid = currentUserId;
    if (uid == null) return Stream.value(0);
    return watchMyChats().map(
      (chats) => chats.fold<int>(0, (total, chat) => total + chat.unreadFor(uid)),
    );
  }

  /// The messages of [chatId], oldest first, live -- the latest [limit]
  /// of them. A message sent from this device shows straight away
  /// ([ChatMessage.isPending] until the server confirms it).
  Stream<List<ChatMessage>> watchMessages(
    String chatId, {
    int limit = defaultMessageLimit,
  }) {
    if (currentUserId == null) {
      return Stream.error(const ChatException(ChatMessages.notSignedIn));
    }
    return _mapErrors(
      _messages(chatId)
          .orderBy('createdAt')
          .limitToLast(limit)
          .snapshots(includeMetadataChanges: true)
          .map((snapshot) => snapshot.docs.map(ChatMessage.fromDoc).toList()),
    );
  }

  // ---------------------------------------------------------------
  // Writing
  // ---------------------------------------------------------------

  /// Sends a text message from the signed-in user. The message, the
  /// chat's last-message preview and the other person's unread count are
  /// saved together (all or nothing).
  ///
  /// Needs a connection: offline it fails with an Arabic message instead
  /// of being queued, so the user knows to try again.
  Future<void> sendMessage({required String chatId, required String text}) {
  return _send(chatId: chatId, text: text);
}

    Future<void> sendImage({
    required String chatId,
    required Uint8List bytes,
    String caption = '',
    bool watermark = false,
  }) {
    return _send(
      chatId: chatId,
      text: caption,
      image: bytes,
      watermark: watermark,
    );
  }

Future<Uint8List?> loadImage({
  required String chatId,
  required String imageId,
  bool original = false,
}) async {
  final key = '$chatId/$imageId/${original ? 'o' : 'p'}';
  final cached = _imageCache[key];
  if (cached != null) return cached;
  try {
    Map<String, dynamic>? data;
    if (original) {
      try {
        final doc =
            await _originals(chatId).doc(imageId).get().timeout(_timeout);
        data = doc.data();
      } catch (_) {
        data = null; // old picture with no original: use the normal one
      }
    }
    if (data == null) {
      final doc = await _images(chatId).doc(imageId).get().timeout(_timeout);
      data = doc.data();
    }
    final value = data?['data'];
    if (value is! String || value.isEmpty) return null;
    final bytes = base64Decode(value);
    _imageCache[key] = bytes;
    return bytes;
  } catch (_) {
    return null;
  }
}

static Future<Uint8List> compressImage(Uint8List original) async {
  final result = await compute(_compressInBackground, original);
  if (result == null) throw const ChatException(ChatMessages.imageUnreadable);
  if (result.length > maxImageBytes) {
    throw const ChatException(ChatMessages.imageTooLarge);
  }
  return result;
}

Future<void> _send({
  required String chatId,
  String text = '',
  Uint8List? image,
  bool watermark = false,
}) {
  return _guard(() async {
        final uid = _requireUid();
    final isImage = image != null;
        final Uint8List? clean = image != null ? await compressImage(image) : null;
    // What the other person receives: the watermarked preview when the
    // Seeker sends; the clean original stays in `originals`.
    final String? imageBase64 = clean == null
        ? null
        : base64Encode(
            watermark ? await WatermarkService.makePreview(clean) : clean,
          );
    final String? originalBase64 =
        (clean != null && watermark) ? base64Encode(clean) : null;
      final caption = text.trim();
      final trimmed = isImage
          ? (caption.isEmpty ? ChatMessage.imageText : caption)
          : caption;
      // What the chats list shows as the last message.
      final preview = isImage && caption.isNotEmpty
          ? '📷 $caption'
          : trimmed;
      if (trimmed.isEmpty) {
      throw const ChatException(ChatMessages.emptyMessage);
    }
    if (trimmed.length > ChatMessage.maxLength) {
      throw const ChatException(ChatMessages.messageTooLong);
    }

      final chatRef = _chats.doc(chatId);
      // Who to notify about this message (set inside the transaction,
      // written after it).
      String? notifyUserId;
      var notifyName = 'الطرف الآخر';
      // True when the work turned out to be approved: the chat is closed
      // in this same transaction instead of sending (thrown after it).
      final closedNow = await _firestore
          .runTransaction<String>((transaction) async {
            // The transaction may run again: start clean.
            notifyUserId = null;
            final snapshot = await transaction.get(chatRef);
            if (!snapshot.exists) {
              throw const ChatException(ChatMessages.chatGone);
            }
            final chat = ChatModel.fromDoc(snapshot);
            if (!chat.isParticipant(uid)) {
              throw const ChatException(ChatMessages.notParticipant);
            }
            if (chat.isClosed) {
              throw ChatException(
                chat.isWaitingReview
                    ? ChatMessages.chatWaitingReview
                    : chat.isWaitingDispute
                    ? ChatMessages.chatWaitingDispute
                    : ChatMessages.chatClosed,
              );
            }
            if (chat.isOpportunityChat) {
              final application = await transaction.get(
                _firestore.collection('applications').doc(chat.applicationId),
              );
              final reason = closedReasonFor(application.data());
              if (reason.isNotEmpty) {
                // The work moved on meanwhile: the chat follows it here.
                transaction.update(chatRef, {
                  'isClosed': true,
                  'closedReason': reason,
                  'updatedAt': FieldValue.serverTimestamp(),
                });
                return reason;
              }
            }

            final otherId = chat.otherParticipantId(uid);
            final messageRef = _messages(chatId).doc();
if (imageBase64 != null) {
  transaction.set(_images(chatId).doc(messageRef.id), {
    'senderId': uid,
    'data': imageBase64,
    'createdAt': FieldValue.serverTimestamp(),
  });
  if (originalBase64 != null) {
  transaction.set(_originals(chatId).doc(messageRef.id), {
    'senderId': uid,
    'data': originalBase64,
    'createdAt': FieldValue.serverTimestamp(),
  });
}
}
transaction.set(messageRef, {
  'senderId': uid,
  'text': trimmed,
  'type': imageBase64 != null ? ChatMessage.typeImage : ChatMessage.typeText,
  if (imageBase64 != null) 'imageId': messageRef.id,
  'createdAt': FieldValue.serverTimestamp(),
});
            transaction.update(chatRef, {
              'lastMessageText': preview,              'lastMessageSenderId': uid,
              'lastMessageAt': FieldValue.serverTimestamp(),
              'updatedAt': FieldValue.serverTimestamp(),
              'unreadCounts.$otherId': FieldValue.increment(1),
              'unreadCounts.$uid': 0,
            });
            // First unread message only: remember whom to notify; the
            // rest are counted in unreadCounts.
            if ((chat.unreadCounts[otherId] ?? 0) == 0) {
              notifyUserId = otherId;
              final senderName = chat.seekerId == uid
                  ? chat.seekerName
                  : chat.providerName;
              if (senderName.isNotEmpty) notifyName = senderName;
            }
            return '';
          })
          .timeout(_timeout);

      // The message is already sent: a notification that fails to save
      // must not break the chat.
      final toNotify = notifyUserId;
      if (toNotify != null) {
        try {
          await _firestore
              .collection(NotificationService.collection)
              .add(
                NotificationService.chatEvent(
                  userId: toNotify,
                  chatId: chatId,
                  senderName: notifyName,
                ),
              );
        } catch (_) {}
      }

      if (closedNow == ChatModel.closedSubmitted) {
        throw const ChatException(ChatMessages.chatWaitingReview);
      }
      if (closedNow == ChatModel.closedDisputed) {
        throw const ChatException(ChatMessages.chatWaitingDispute);
      }
      if (closedNow.isNotEmpty) {
        throw const ChatException(ChatMessages.chatClosed);
      }
    });
  }

  /// Why the chat of [application] must be read-only now: '' (open),
  /// [ChatModel.closedSubmitted] while a version waits for review,
  /// [ChatModel.closedDisputed] while an Admin reviews a dispute, or
  /// [ChatModel.closedFinished] once the work is approved or failed.
  /// From the STORED stage, the same one the Firestore rules check.
  static String closedReasonFor(Map<String, dynamic>? application) {
    if (application == null) return '';
    final model = SeekerApplicationModel.fromMap(application, '');
    switch (model.storedStage) {
      case WorkStage.submitted:
        return ChatModel.closedSubmitted;
      case WorkStage.approved:
      case WorkStage.failed:
        return ChatModel.closedFinished;
      case WorkStage.revision when model.isDisputeOpen:
        return ChatModel.closedDisputed;
      default:
        return '';
    }
  }

  /// Makes [chat] follow its work: closed while a version waits for
  /// review, closed for good once the work is approved or failed, and
  /// open again if the Provider asked for a revision (normally done by
  /// the revision itself; this repairs a chat created meanwhile).
  /// Returns the chat as it is now. Best effort: if the check fails,
  /// the chat is returned as it was.
  Future<ChatModel> syncClosedState(ChatModel chat) async {
    if (chat.isFinished || !chat.isOpportunityChat) return chat;
    try {
      final application = await _firestore
          .collection('applications')
          .doc(chat.applicationId)
          .get()
          .timeout(_timeout);
      final reason = closedReasonFor(application.data());
      final shouldBeClosed = reason.isNotEmpty;
      if (shouldBeClosed == chat.isClosed && reason == chat.closedReason) {
        return chat;
      }
      if (!shouldBeClosed) {
        final stage = SeekerApplicationModel.fromMap(
          application.data() ?? const {},
          '',
        ).storedStage;
        // Only a revision reopens a chat.
        if (stage != WorkStage.revision) return chat;
      }
      await _chats
          .doc(chat.id)
          .update({
            'isClosed': shouldBeClosed,
            'closedReason': reason,
            'updatedAt': FieldValue.serverTimestamp(),
          })
          .timeout(_timeout);
      final saved = await _chats.doc(chat.id).get().timeout(_timeout);
      return saved.exists ? ChatModel.fromDoc(saved) : chat;
    } catch (_) {
      return chat;
    }
  }

  /// Clears the signed-in user's unread count for [chatId] (call it when
  /// the conversation screen is open). Does nothing if it is already 0.
  Future<void> markAsRead(String chatId) {
    return _guard(() async {
      final uid = _requireUid();
      final chatRef = _chats.doc(chatId);
      final snapshot = await chatRef.get().timeout(_timeout);
      if (!snapshot.exists) return;
      final chat = ChatModel.fromDoc(snapshot);
      if (!chat.isParticipant(uid)) {
        throw const ChatException(ChatMessages.notParticipant);
      }
      if (chat.unreadFor(uid) == 0) return;
      await chatRef.update({'unreadCounts.$uid': 0}).timeout(_timeout);
    });
  }

  // ---------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------

  String _requireUid() {
    final uid = currentUserId;
    if (uid == null) throw const ChatException(ChatMessages.notSignedIn);
    return uid;
  }

  static String _readString(Map<String, dynamic> map, String key) {
    final value = map[key];
    return value is String ? value.trim() : '';
  }

  /// Profile pictures already looked up this session, by user id.
  static final Map<String, String> _avatarCache = {};

  /// The profile picture [userId] chose (an asset path), or ''. Seekers
  /// keep it in `seekers/{id}`, Providers in their public profile
  /// (`provider_public_profiles/{id}`). Read once per session, so the
  /// chats list always shows the current picture, also for chats
  /// created before it was chosen.
  Future<String> avatarOf(String userId, {required bool isProvider}) async {
    final cached = _avatarCache[userId];
    if (cached != null) return cached;
    try {
      final doc = await _firestore
          .collection(isProvider ? 'provider_public_profiles' : 'seekers')
          .doc(userId)
          .get()
          .timeout(_timeout);
      final value = _readString(doc.data() ?? const {}, 'avatarAsset');
      _avatarCache[userId] = value;
      return value;
    } catch (_) {
      return '';
    }
  }

  /// Seeker name/avatar from `seekers/{id}` and the Provider's display
  /// name from `provider_public_profiles/{id}` (the same sources the
  /// applicant and opportunity screens use). Any failure leaves the name
  /// empty instead of blocking the conversation.
  Future<_ParticipantNames> _readParticipantNames({
    required String seekerId,
    required String providerId,
  }) async {
    var seekerName = '';
    var seekerAvatar = '';
    var providerName = '';
    var providerAvatar = '';
    try {
      final seeker = await _firestore
          .collection('seekers')
          .doc(seekerId)
          .get()
          .timeout(_timeout);
      final data = seeker.data();
      if (data != null) {
        seekerName =
            '${_readString(data, 'firstName')} ${_readString(data, 'lastName')}'
                .trim();
        seekerAvatar = _readString(data, 'avatarAsset');
      }
    } catch (_) {}
    try {
      final provider = await _firestore
          .collection('provider_public_profiles')
          .doc(providerId)
          .get()
          .timeout(_timeout);
      providerName = _readString(provider.data() ?? const {}, 'name');
      providerAvatar = _readString(provider.data() ?? const {}, 'avatarAsset');
    } catch (_) {}
    return _ParticipantNames(
      seekerName: seekerName,
      seekerAvatar: seekerAvatar,
      providerName: providerName,
      providerAvatar: providerAvatar,
    );
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (error) {
      throw _toChatException(error);
    }
  }

  Stream<T> _mapErrors<T>(Stream<T> stream) {
    return stream.handleError((Object error) => throw _toChatException(error));
  }

  static ChatException _toChatException(Object error) {
    if (error is ChatException) return error;
    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          return const ChatException(ChatMessages.noPermission);
        case 'unavailable':
        case 'network-request-failed':
          return const ChatException(ChatMessages.offline);
        case 'deadline-exceeded':
          return const ChatException(ChatMessages.slowConnection);
        case 'not-found':
          return const ChatException(ChatMessages.chatGone);
        case 'unauthenticated':
          return const ChatException(ChatMessages.notSignedIn);
      }
    }
    if (error is TimeoutException) {
      return const ChatException(ChatMessages.slowConnection);
    }
    return const ChatException(ChatMessages.unexpected);
  }
}

class _ParticipantNames {
  const _ParticipantNames({
    required this.seekerName,
    required this.seekerAvatar,
    required this.providerName,
    this.providerAvatar = '',
  });

  final String seekerName;
  final String seekerAvatar;
  final String providerName;
  final String providerAvatar;
}
Uint8List? _compressInBackground(Uint8List original) {
  final decoded = img.decodeImage(original);
  if (decoded == null) return null;
  var current = img.bakeOrientation(decoded);
  final longest = math.max(current.width, current.height);
  if (longest > ChatService.maxImageSide) {
    current = current.width >= current.height
        ? img.copyResize(current, width: ChatService.maxImageSide)
        : img.copyResize(current, height: ChatService.maxImageSide);
  }
  var quality = 80;
  var jpeg = img.encodeJpg(current, quality: quality);
  while (jpeg.length > ChatService.maxImageBytes) {
    if (quality > 40) {
      quality -= 10;
    } else {
      final nextWidth = (current.width * 0.8).round();
      if (nextWidth < 200) break;
      current = img.copyResize(current, width: nextWidth);
    }
    jpeg = img.encodeJpg(current, quality: quality);
  }
  return Uint8List.fromList(jpeg);
}